defmodule ExecutionPlane.Node.TargetClientAdapterTest do
  use ExUnit.Case, async: true

  alias ExecutionPlane.Node.TargetClient.Adapter

  defmodule UncancellableLane do
    def validate(_request), do: :ok
    def active_start(handle, _owner, _opts), do: {:ok, handle}
  end

  defmodule LegacyCancelTarget do
    def active_start(_request, _owner, opts), do: {:ok, Keyword.fetch!(opts, :target_pid)}
    def cancel(_ref, _opts), do: {:error, :remote_stop_unsupported}
  end

  defmodule LegacyLane do
    def validate(_request), do: :ok

    def execute(_request, opts) do
      send(Keyword.fetch!(opts, :test_pid), :legacy_started)
      Process.sleep(:infinity)
    end
  end

  test "a lane-owned PID is not a fallback cancellation mechanism" do
    pid = spawn(fn -> Process.sleep(:infinity) end)
    on_exit(fn -> Process.exit(pid, :kill) end)
    opts = [lane_adapter: UncancellableLane]

    assert {:ok, ^pid} = Adapter.active_start(pid, self(), opts)
    assert {:error, :lane_cancel_not_supported} = Adapter.active_cancel(pid, :requested, opts)
    assert Process.alive?(pid)
  end

  test "cancellation still stops the legacy wrapper owned by the target client" do
    opts = [lane_adapter: LegacyLane, test_pid: self()]
    assert {:ok, %{monitor_pid: pid} = handle} = Adapter.active_start(:request, self(), opts)
    on_exit(fn -> Process.exit(pid, :kill) end)
    assert_receive :legacy_started
    monitor = Process.monitor(pid)
    assert :ok = Adapter.active_cancel(handle, :requested, opts)
    assert_receive {:DOWN, ^monitor, :process, ^pid, :killed}
  end

  test "the execution worker preserves a target-owned PID after a rejected cancel" do
    alias ExecutionPlane.Node.ExecutionWorker

    pid = spawn(fn -> Process.sleep(:infinity) end)
    on_exit(fn -> Process.exit(pid, :kill) end)

    worker =
      start_supervised!(
        {ExecutionWorker,
         execution_ref: "execution://test",
         owner: self(),
         request: %{lane_id: "process", payload: %{}},
         decision: %{target_id: "test-target"},
         node_id: "test-node",
         generation: 1,
         target_client: LegacyCancelTarget,
         client_opts: [target_pid: pid],
         lane_adapter: LegacyCancelTarget}
      )

    monitor = Process.monitor(pid)
    assert {:error, :remote_stop_unsupported} = ExecutionWorker.cancel(worker, :requested, 1)
    refute_receive {:DOWN, ^monitor, :process, ^pid, _reason}, 50
    assert Process.alive?(pid)
  end
end
