defmodule ExecutionPlane.Process.ActiveAdapter do
  @moduledoc false

  alias ExecutionPlane.ExecutionResult
  alias ExecutionPlane.Process.Attempt
  alias ExecutionPlane.Process.RuntimeClientGateway
  alias ExecutionPlane.Process.Transport
  alias ExecutionPlane.ProcessExit

  @event_tag :execution_plane_process_active
  @cleanup_timeout_ms 5_000
  @grace_ms 1_000

  def start(request, owner, opts) do
    with {:ok, family_request} <- decode_family_request(request.payload),
         {:ok, cwd} <-
           materialize(
             Keyword.get(opts, :working_directories, %{}),
             family_request.working_directory_ref,
             :working_directory
           ),
         {:ok, env} <-
           materialize(
             Keyword.get(opts, :environment_materializations, %{}),
             family_request.environment_materialization_ref,
             :environment
           ),
         true <- is_nil(cwd) or is_binary(cwd),
         true <- is_map(env) do
      token = make_ref()

      transport_opts = [
        command: family_request.executable,
        args: family_request.arguments,
        cwd: cwd,
        env: env,
        clear_env?: Keyword.get(opts, :clear_env?, true),
        pty?: family_request.stdin_mode == "pty",
        subscriber: {owner, token},
        event_tag: @event_tag,
        buffer_events_until_subscribe?: true,
        headless_timeout_ms: deadline_timeout(family_request.deadline_at)
      ]

      attempt = Keyword.get(opts, :attempt)

      with :ok <- reserve(attempt), {:ok, transport} <- launch(transport_opts, attempt) do
        {:ok,
         %{
           transport: transport,
           monitor_pid: transport,
           attempt: attempt,
           token: token,
           request: request,
           input?: family_request.stdin_mode != "none"
         }}
      end
    else
      false -> {:error, :invalid_process_materialization}
      {:error, _reason} = error -> error
    end
  end

  defp reserve(nil), do: :ok
  defp reserve(h), do: Attempt.reserve(h)
  defp launch(opts, nil), do: Transport.start(opts)

  defp launch(opts, h) do
    case Transport.start(opts) do
      {:ok, pid} = ok ->
        case Attempt.bind(h, pid) do
          :ok ->
            ok

          error ->
            Transport.force_close(pid, 1000)
            error
        end

      error ->
        Attempt.finish(h, :failed)
        error
    end
  end

  def send_input(%{input?: true, transport: transport}, input),
    do: Transport.send(transport, input)

  def send_input(%{input?: false}, _input), do: {:error, :process_input_not_supported}

  def end_input(%{input?: true, transport: transport}), do: Transport.end_input(transport)
  def end_input(%{input?: false}), do: {:error, :process_input_not_supported}

  def cancel(%{attempt: %Attempt{} = h}, reason) do
    case Attempt.close(h, reason) do
      {:ok, %{cleanup: %{status: :clean}}} -> :ok
      {:ok, _} -> {:error, :cleanup_unconfirmed}
      error -> error
    end
  end

  def cancel(%{transport: transport}, _reason) do
    monitor = Process.monitor(transport)
    started_at = System.monotonic_time(:millisecond)
    grace_deadline = started_at + @grace_ms
    cleanup_deadline = started_at + @cleanup_timeout_ms

    try do
      _result = Transport.interrupt(transport, remaining_ms(grace_deadline))

      receive do
        {:DOWN, ^monitor, :process, ^transport, _reason} -> :ok
      after
        remaining_ms(grace_deadline) ->
          force_close(transport, monitor, cleanup_deadline)
      end
    after
      Process.demonitor(monitor, [:flush])
    end
  end

  def event(
        %{token: token},
        {@event_tag, token, {:message, data}}
      ),
      do: {:ok, {:output, %{"family" => "process", "stream" => "stdout", "data" => data}}}

  def event(
        %{token: token},
        {@event_tag, token, {:data, data}}
      ),
      do: {:ok, {:output, %{"family" => "process", "stream" => "stdout", "data" => data}}}

  def event(
        %{token: token},
        {@event_tag, token, {:stderr, data}}
      ),
      do: {:ok, {:output, %{"family" => "process", "stream" => "stderr", "data" => data}}}

  def event(%{token: token}, {@event_tag, token, {:error, error}}),
    do: {:ok, {:status, %{"family" => "process", "transport_error" => inspect(error.reason)}}}

  def event(
        %{token: token, request: request} = handle,
        {@event_tag, token, {:exit, %ProcessExit{} = process_exit}}
      ) do
    status = if ProcessExit.successful?(process_exit), do: "succeeded", else: "failed"

    if handle[:attempt],
      do: Attempt.finish(handle.attempt, if(status == "succeeded", do: :completed, else: :failed))

    terminal_state = if status == "succeeded", do: "completed", else: "failed"

    result =
      ExecutionResult.new!(
        execution_ref: request.execution_ref,
        status: status,
        output: %{
          "process_exit" => %{
            "status" => to_string(process_exit.status),
            "code" => process_exit.code,
            "signal" => normalize_signal(process_exit.signal)
          }
        },
        error: if(status == "failed", do: %{"reason" => inspect(process_exit.reason)}, else: nil),
        provenance: request.provenance
      )

    {:ok, {:terminal, terminal_state, result}}
  end

  def event(_handle, _message), do: :ignore

  defp force_close(transport, monitor, deadline) do
    case Transport.force_close(transport, remaining_ms(deadline)) do
      :ok ->
        :ok

      {:error, _reason} = error ->
        receive do
          {:DOWN, ^monitor, :process, ^transport, _reason} -> :ok
        after
          0 -> error
        end
    end
  end

  defp remaining_ms(deadline), do: max(0, deadline - System.monotonic_time(:millisecond))

  defp decode_family_request(%{"family" => "process", "request" => request}),
    do: RuntimeClientGateway.decode_request(request)

  defp decode_family_request(%{family: "process", request: request}),
    do: RuntimeClientGateway.decode_request(request)

  defp decode_family_request(_payload), do: {:error, :invalid_process_family_payload}

  defp materialize(materializations, ref, kind) when is_map(materializations) do
    case Map.fetch(materializations, ref) do
      {:ok, value} -> {:ok, value}
      :error -> {:error, {:unknown_process_materialization, kind, ref}}
    end
  end

  defp materialize(_materializations, ref, kind),
    do: {:error, {:invalid_process_materializations, kind, ref}}

  defp deadline_timeout(deadline) do
    max(DateTime.diff(deadline, DateTime.utc_now(), :millisecond), 1)
  end

  defp normalize_signal(nil), do: nil
  defp normalize_signal(signal), do: to_string(signal)
end
