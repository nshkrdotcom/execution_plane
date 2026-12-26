defmodule ExecutionPlane.Process.Attempt do
  @moduledoc """
  One exclusively owned transport. Cancellation records a decision immediately.
  Await observes transport closure only, never provider or process-tree termination.
  Settled handles expire after 30 seconds.
  """
  use GenServer, restart: :temporary
  alias ExecutionPlane.Process.Transport
  alias ExecutionPlane.Runtime.SettlementReceipt.V1

  @derive {Inspect, only: [:execution_id, :attempt_id]}
  defstruct [:execution_id, :attempt_id, :pid, :key]
  @type t :: %__MODULE__{}
  @max 4_294_967_295

  @doc false
  def start_link(args), do: GenServer.start_link(__MODULE__, args)

  @doc """
  Allocate one handle before launch. The caller owns it unless `:owner` is supplied.
  The execution deadline starts here and defaults to `:infinity`. Cleanup has its
  own budget of 5,000 ms. Use `:execution_timeout_ms`, `:cleanup_timeout_ms` and
  `required_stop_evidence: [:transport_closed]` to set these controls.
  """
  def open(opts \\ []) do
    owner = Keyword.get(opts, :owner, self())
    budget = Keyword.get(opts, :cleanup_timeout_ms, 5000)
    timeout = Keyword.get(opts, :execution_timeout_ms, :infinity)
    required = Keyword.get(opts, :required_stop_evidence, [])

    cond do
      not is_pid(owner) or not valid?(budget) or not (timeout == :infinity or valid?(timeout)) ->
        {:error, :invalid_control}

      required not in [[], [:transport_closed]] ->
        {:error, :unsupported_evidence}

      true ->
        start_owner(owner, budget, timeout)
    end
  end

  defp start_owner(owner, budget, timeout) do
    h = %__MODULE__{execution_id: id(), attempt_id: id(), key: make_ref()}

    if Process.whereis(__MODULE__.Supervisor) do
      case DynamicSupervisor.start_child(
             __MODULE__.Supervisor,
             {__MODULE__, {h, owner, budget, timeout}}
           ) do
        {:ok, pid} -> {:ok, %{h | pid: pid}}
        other -> other
      end
    else
      {:error, :runtime_unavailable}
    end
  end

  defp valid?(x), do: is_integer(x) and x in 1..@max

  defp id,
    do:
      "cli-" <>
        Integer.to_string(System.unique_integer([:positive, :monotonic])) <>
        "-" <> Integer.to_string(System.system_time(:nanosecond))

  defp now, do: System.monotonic_time(:millisecond)
  defp left(deadline), do: max(deadline - now(), 0)

  @doc false
  def claim(h), do: call(h, :claim, 5000)
  @doc false
  def reserve(h), do: call(h, :reserve, 5000)
  @doc false
  def bind(h, pid) when is_pid(pid), do: call(h, {:bind, pid}, 5000)
  @doc false
  def finish(h, decision)
      when decision in [:completed, :failed, :cancelled, :timed_out, :revoked] do
    call(h, {:decide, decision, reason(decision)}, 5000)
  end

  @doc "Request a decision. Only the first accepted decision controls cleanup."
  def cancel(h, why \\ :user_requested, timeout \\ 5000) do
    decision =
      case why do
        :execution_deadline -> :timed_out
        :revoked -> :revoked
        _ -> :cancelled
      end

    call(
      h,
      {:decide, decision,
       if(why == :consumer_closed, do: "consumer_closed", else: reason(decision))},
      timeout
    )
  end

  @doc "Wait for a V1 receipt. A wait timeout leaves the attempt running."
  def await(h, timeout \\ 5000) when is_integer(timeout) and timeout >= 0,
    do: wait_for_receipt(h, now() + timeout)

  @doc "Cancel and await the receipt using one caller timeout."
  def close(h, why \\ :user_requested, timeout \\ 5000) do
    deadline = now() + timeout
    with {:ok, _} <- cancel(h, why, timeout), do: wait_for_receipt(h, deadline)
  end

  defp reason(:cancelled), do: "user_requested"
  defp reason(:timed_out), do: "execution_deadline"
  defp reason(:revoked), do: "revoked"
  defp reason(_), do: nil

  defp wait_for_receipt(h, deadline) do
    call(h, {:receipt, deadline}, left(deadline))
  end

  defp call(_, _, 0), do: {:error, :wait_timeout}

  defp call(%__MODULE__{pid: pid, key: key, execution_id: e, attempt_id: a}, op, timeout) do
    GenServer.call(pid, {key, e, a, op}, timeout)
  catch
    :exit, {:timeout, _} -> {:error, :wait_timeout}
    :exit, _ -> {:error, :expired_handle}
  end

  @impl true
  def init({h, owner, budget, timeout}) do
    if timeout != :infinity, do: Process.send_after(self(), {:deadline, h.key}, timeout)

    {:ok,
     %{
       h: h,
       owner: Process.monitor(owner),
       budget: budget,
       worker: nil,
       consumer: nil,
       transport: nil,
       down: nil,
       decision: nil,
       receipt: nil,
       waiters: %{},
       ack: :not_requested,
       reason: nil,
       at: nil,
       deadline: nil
     }}
  end

  @impl true
  def handle_call({key, e, a, op}, from, %{h: %{key: key, execution_id: e, attempt_id: a}} = s),
    do: request(op, from, s)

  def handle_call(_, _, s), do: {:reply, {:error, :unknown_handle}, s}

  defp request({:receipt, deadline}, from, %{receipt: nil} = s) do
    token = make_ref()
    timer = Process.send_after(self(), {:wait_timeout, token}, min(left(deadline), @max))
    {:noreply, %{s | waiters: Map.put(s.waiters, token, {from, timer})}}
  end

  defp request({:receipt, _}, _, s), do: {:reply, s.receipt, s}

  defp request(:claim, {pid, _}, %{consumer: nil, decision: nil, worker: nil} = s),
    do: {:reply, :ok, %{s | consumer: {pid, Process.monitor(pid)}}}

  defp request(:claim, _, s), do: {:reply, {:error, :closed}, s}

  defp request(:reserve, {pid, _}, %{worker: nil, decision: nil} = s),
    do: {:reply, :ok, %{s | worker: {pid, Process.monitor(pid)}}}

  defp request(:reserve, _, s), do: {:reply, {:error, :closed}, s}

  defp request({:bind, t}, {pid, _}, %{worker: {pid, _}, transport: nil, receipt: nil} = s) do
    next = %{s | transport: {t, Process.monitor(t)}}

    if s.decision do
      stop_transport(next)
      {:reply, {:error, :closed}, next}
    else
      {:reply, :ok, next}
    end
  end

  defp request({:bind, _}, _, s), do: {:reply, {:error, :closed}, s}

  defp request({:decide, d, r}, _, %{decision: nil} = s),
    do: {:reply, {:ok, :accepted}, decide(s, d, r)}

  defp request({:decide, _, _}, _, s), do: {:reply, {:ok, {:already_decided, s.decision}}, s}

  @impl true
  def handle_info({:expire, key}, %{h: %{key: key}} = s), do: {:stop, :normal, s}
  def handle_info(_, %{receipt: receipt} = s) when not is_nil(receipt), do: {:noreply, s}

  def handle_info({:wait_timeout, token}, s) do
    {waiter, waiters} = Map.pop(s.waiters, token)
    if waiter, do: GenServer.reply(elem(waiter, 0), {:error, :wait_timeout})
    {:noreply, %{s | waiters: waiters}}
  end

  def handle_info({:deadline, key}, %{h: %{key: key}} = s),
    do: {:noreply, decide(s, :timed_out, "execution_deadline")}

  def handle_info({:DOWN, ref, :process, _, _}, %{owner: ref} = s),
    do: {:noreply, decide(s, :owner_died, "owner_died")}

  def handle_info({:DOWN, ref, :process, _, _}, %{consumer: {_, ref}} = s),
    do: {:noreply, decide(s, :cancelled, "consumer_closed")}

  def handle_info({:DOWN, ref, :process, _, _}, %{worker: {_, ref}} = s) do
    next = decide(s, :failed, "coordinator_lost")
    {:noreply, if(next.transport, do: next, else: settle(next, :partial))}
  end

  def handle_info({:DOWN, ref, :process, _, _}, %{transport: {_, ref}} = s) do
    s = %{s | down: System.system_time(:millisecond)}
    {:noreply, if(s.decision, do: settle(s, :clean), else: s)}
  end

  def handle_info({:limit, key}, %{h: %{key: key}} = s), do: {:noreply, settle(s, :timed_out)}

  def handle_info({:ack, ref, value}, %{transport: {_, ref}} = s),
    do: {:noreply, %{s | ack: value}}

  def handle_info(_, s), do: {:noreply, s}

  defp decide(%{decision: nil} = s, d, r) do
    if s.consumer && d in [:owner_died, :timed_out, :cancelled, :revoked] do
      send(elem(s.consumer, 0), {:cli_attempt_stopped, s.h.attempt_id})
    end

    s = %{
      s
      | decision: d,
        reason: r,
        at: System.system_time(:millisecond),
        deadline: now() + s.budget
    }

    cond do
      s.down ->
        settle(s, :clean)

      is_nil(s.worker) ->
        settle(s, :partial)

      true ->
        Process.send_after(self(), {:limit, s.h.key}, s.budget)
        if s.transport, do: stop_transport(s)
        %{s | ack: if(d == :completed, do: :not_requested, else: :unknown)}
    end
  end

  defp decide(s, _, _), do: s

  defp stop_transport(%{transport: {pid, ref}, deadline: deadline, decision: decision}) do
    parent = self()

    Task.Supervisor.start_child(ExecutionPlane.TaskSupervisor, fn ->
      monitor = Process.monitor(pid)
      grace = min(deadline, now() + min(1000, div(left(deadline), 2)))

      if decision != :completed do
        send(parent, {:ack, ref, interrupt(pid, grace)})
      end

      receive do
        {:DOWN, ^monitor, :process, _, _} -> :ok
      after
        left(grace) -> Transport.force_close(pid, left(deadline))
      end
    end)
  end

  defp interrupt(pid, grace) do
    case Transport.interrupt(pid, left(grace)) do
      :ok -> :accepted
      _ -> :unknown
    end
  end

  defp settle(s, status) do
    h = s.h

    evidence =
      if s.down,
        do: [
          %{
            kind: :transport_closed,
            attempt_id: h.attempt_id,
            resource_id: h.attempt_id,
            observer: "transport_monitor",
            observed_at_ms: s.down
          }
        ],
        else: []

    receipt =
      V1.new(%{
        execution_id: h.execution_id,
        attempt_id: h.attempt_id,
        decision: s.decision,
        reason: s.reason,
        decided_at_ms: s.at,
        settled_at_ms: System.system_time(:millisecond),
        interrupt_ack: s.ack,
        cleanup: %{
          status: status,
          required: [:transport_closed],
          achieved: evidence,
          unresolved: if(s.down, do: [], else: ["transport"]),
          error_codes: []
        },
        usage: %{confidence: :unknown, input_tokens: nil, output_tokens: nil}
      })

    Process.send_after(self(), {:expire, h.key}, 30_000)

    Enum.each(s.waiters, fn {_, {from, timer}} ->
      Process.cancel_timer(timer)
      GenServer.reply(from, receipt)
    end)

    %{s | receipt: receipt, waiters: %{}}
  end
end
