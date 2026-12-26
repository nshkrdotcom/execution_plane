defmodule ExecutionPlane.Process.AttemptTest do
  use ExUnit.Case, async: true
  alias ExecutionPlane.Process.{Attempt, Transport}

  test "preflight, replay and capability isolation" do
    assert {:error, :unsupported_evidence} =
             Attempt.open(required_stop_evidence: [:process_tree_reaped])

    {:ok, h} = Attempt.open()
    assert {:error, :wait_timeout} = Attempt.await(h, 5)
    assert {:error, :unknown_handle} = Attempt.cancel(%{h | key: make_ref()})
    assert {:ok, :accepted} = Attempt.cancel(h)
    assert {:error, :closed} = Attempt.reserve(h)
    assert {:ok, {:already_decided, :cancelled}} = Attempt.finish(h, :completed)

    assert {:ok, %{decision: :cancelled, cleanup: %{status: :partial}} = receipt} =
             Attempt.await(h)

    assert {:ok, ^receipt} = Attempt.await(h)
  end

  test "one consumer wins, concurrent cancellation has one acknowledgment and expiry is final" do
    {:ok, h} = Attempt.open()
    assert :ok = Attempt.claim(h)
    assert {:error, :closed} = Attempt.claim(h)
    replies = 1..12 |> Task.async_stream(fn _ -> Attempt.cancel(h) end) |> Enum.to_list()
    assert Enum.count(replies, &(&1 == {:ok, {:ok, :accepted}})) == 1
    assert {:ok, %{decision: :cancelled}} = Attempt.await(h)
    send(h.pid, {:expire, h.key})
    assert {:error, :expired_handle} = Attempt.await(h)
  end

  test "unobserved acquisition times out without blocking another attempt" do
    {:ok, h} = Attempt.open(cleanup_timeout_ms: 100)
    assert :ok = Attempt.reserve(h)
    assert {:error, :wait_timeout} = Attempt.close(h, :user_requested, 10)
    {:ok, other} = Attempt.open()
    assert {:ok, %{decision: :revoked}} = Attempt.close(other, :revoked)
    assert {:ok, %{cleanup: %{status: :timed_out, achieved: []}}} = Attempt.await(h)
  end

  test "late acquisition after owner death is stopped" do
    owner = spawn(fn -> Process.sleep(:infinity) end)
    {:ok, h} = Attempt.open(owner: owner)
    :ok = Attempt.reserve(h)
    Process.exit(owner, :kill)
    assert {:error, :wait_timeout} = Attempt.await(h, 50)

    {:ok, pid} =
      Transport.start(command: "/bin/sleep", args: ["30"], subscriber: {self(), make_ref()})

    assert {:error, :closed} = Attempt.bind(h, pid)
    assert {:ok, %{decision: :owner_died, cleanup: %{status: :clean}}} = Attempt.await(h)
    refute Process.alive?(pid)
  end

  test "deadline and a real transport ignoring interrupt" do
    {:ok, h} = Attempt.open(execution_timeout_ms: 400, cleanup_timeout_ms: 2500)
    :ok = Attempt.reserve(h)

    {:ok, pid} =
      Transport.start(
        command: "/bin/sh",
        args: ["-c", "trap '' INT; echo ready; exec sleep 20"],
        subscriber: {self(), make_ref()}
      )

    :ok = Attempt.bind(h, pid)

    assert {:ok,
            %{
              decision: :timed_out,
              cleanup: %{status: :clean, achieved: [%{kind: :transport_closed}]}
            }} = Attempt.await(h, 4000)

    refute Process.alive?(pid)
  end
end
