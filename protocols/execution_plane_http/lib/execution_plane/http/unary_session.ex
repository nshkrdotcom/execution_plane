defmodule ExecutionPlane.HTTP.UnarySession do
  @moduledoc """
  Opaque handle for one cancelable unary HTTP execution.

  Sessions are created by `ExecutionPlane.HTTP.start_unary/2`. The process that
  starts a session is its result owner and must call
  `ExecutionPlane.HTTP.await_unary/2`.
  Cancellation may be triggered from another BEAM process with
  `ExecutionPlane.HTTP.cancel_unary/2`.

  The request identifier is an implementation detail of the lower `:httpc`
  transport and must not be persisted or treated as a durable execution ref.
  """

  alias ExecutionPlane.Kernel.ExecutionResult, as: KernelExecutionResult

  @enforce_keys [:ref, :owner]
  defstruct [:request_id, :worker, :monitor, :ref, :owner, :completed_result]

  @opaque t :: %__MODULE__{
            request_id: term() | nil,
            worker: pid() | nil,
            monitor: reference() | nil,
            ref: reference(),
            owner: pid(),
            completed_result:
              {:ok, KernelExecutionResult.t()} | {:error, KernelExecutionResult.t()} | nil
          }

  @cancel_ack_timeout_ms 5_000

  @doc false
  @spec start((pid(), reference() ->
                 {:ok, KernelExecutionResult.t()} | {:error, KernelExecutionResult.t()})) ::
          {:ok, t()} | {:error, term()}
  def start(execute) do
    owner = self()
    session_ref = make_ref()

    {worker, monitor} =
      spawn_monitor(fn ->
        result = execute.(owner, session_ref)
        send(owner, {:execution_plane_http_unary_finished, session_ref, self(), result})
      end)

    await_session_start(%__MODULE__{
      ref: session_ref,
      owner: owner,
      worker: worker,
      monitor: monitor
    })
  end

  @doc false
  @spec await(t(), timeout()) :: {:ok, KernelExecutionResult.t()} | {:error, term()}
  def await(session, timeout \\ :infinity)

  def await(%__MODULE__{completed_result: result}, _timeout) when not is_nil(result),
    do: result

  def await(%__MODULE__{owner: owner}, _timeout) when owner != self(),
    do: {:error, :not_session_owner}

  def await(%__MODULE__{} = session, timeout) do
    receive do
      {:execution_plane_http_unary_finished, ref, worker, result}
      when ref == session.ref and worker == session.worker ->
        case await_worker_exit(session, @cancel_ack_timeout_ms) do
          :ok -> result
          {:error, _reason} = error -> error
        end

      {:DOWN, monitor, :process, worker, reason}
      when monitor == session.monitor and worker == session.worker ->
        {:error, {:unary_worker_exit, reason}}
    after
      timeout ->
        deadline = System.monotonic_time(:millisecond) + @cancel_ack_timeout_ms

        with :ok <- cancel_with_timeout(session, :await_timeout, remaining_ms(deadline)),
             :ok <- await_worker_exit(session, remaining_ms(deadline)) do
          discard_finished(session)
          {:error, :timeout}
        end
    end
  end

  @doc false
  @spec cancel(t(), term()) :: :ok | {:error, term()}
  def cancel(session, reason), do: cancel_with_timeout(session, reason, @cancel_ack_timeout_ms)

  defp cancel_with_timeout(%__MODULE__{completed_result: result}, _reason, _timeout)
       when not is_nil(result),
       do: :ok

  defp cancel_with_timeout(%__MODULE__{worker: nil}, _reason, _timeout), do: :ok

  defp cancel_with_timeout(%__MODULE__{worker: worker, ref: session_ref}, reason, timeout)
       when is_pid(worker) do
    if Process.alive?(worker) do
      ack_ref = :erlang.alias()
      monitor = Process.monitor(worker)

      send(
        worker,
        {:execution_plane_http_unary_cancel, session_ref, reason, ack_ref, ack_ref}
      )

      try do
        receive do
          {:execution_plane_http_unary_cancel_ack, ^ack_ref, result} ->
            result

          {:DOWN, ^monitor, :process, ^worker, :normal} ->
            :ok

          {:DOWN, ^monitor, :process, ^worker, exit_reason} ->
            {:error, {:cancellation_worker_exit, exit_reason}}
        after
          timeout -> {:error, :cancellation_ack_timeout}
        end
      after
        :erlang.unalias(ack_ref)
        Process.demonitor(monitor, [:flush])

        receive do
          {:execution_plane_http_unary_cancel_ack, ^ack_ref, _result} -> :ok
        after
          0 -> :ok
        end
      end
    else
      :ok
    end
  end

  defp await_session_start(%__MODULE__{} = session) do
    receive do
      {:execution_plane_http_unary_started, ref, request_id, worker}
      when ref == session.ref and worker == session.worker ->
        {:ok, %{session | request_id: request_id}}

      {:execution_plane_http_unary_finished, ref, worker, {:ok, _result} = result}
      when ref == session.ref and worker == session.worker ->
        demonitor_session(session)
        {:ok, %{session | worker: nil, monitor: nil, completed_result: result}}

      {:execution_plane_http_unary_finished, ref, worker, {:error, result}}
      when ref == session.ref and worker == session.worker ->
        demonitor_session(session)
        {:error, result}

      {:DOWN, monitor, :process, worker, reason}
      when monitor == session.monitor and worker == session.worker ->
        {:error, {:unary_worker_exit, reason}}
    end
  end

  defp await_worker_exit(%__MODULE__{} = session, timeout) do
    receive do
      {:DOWN, monitor, :process, worker, _reason}
      when monitor == session.monitor and worker == session.worker ->
        :ok
    after
      timeout -> {:error, :unary_worker_exit_timeout}
    end
  end

  defp discard_finished(%__MODULE__{} = session) do
    receive do
      {:execution_plane_http_unary_finished, ref, worker, _result}
      when ref == session.ref and worker == session.worker ->
        :ok
    after
      0 -> :ok
    end
  end

  defp remaining_ms(deadline), do: max(0, deadline - System.monotonic_time(:millisecond))

  defp demonitor_session(%__MODULE__{monitor: monitor}) when is_reference(monitor) do
    Process.demonitor(monitor, [:flush])
    :ok
  end
end
