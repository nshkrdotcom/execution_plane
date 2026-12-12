defmodule ExecutionPlane.Runtime.SettlementReceiptTest do
  use ExUnit.Case, async: true

  alias ExecutionPlane.Runtime.SettlementReceipt.V1

  test "accepts native evidence for the matching attempt" do
    attrs = receipt()
    assert {:ok, %V1{decision: :cancelled, attempt_id: "attempt-1"} = receipt} = V1.new(attrs)
    assert {:ok, ^receipt} = V1.new(receipt)
  end

  test "an acknowledgment cannot satisfy a cleanup guarantee" do
    attrs = receipt()
    assert {:error, :invalid_reply} = V1.new(put_in(attrs.cleanup.achieved, []))

    partial = put_in(attrs.cleanup.status, :partial)
    assert {:ok, %V1{cleanup: %{status: :partial}}} = V1.new(put_in(partial.cleanup.achieved, []))
  end

  test "a clean receipt cannot retain unresolved child executions" do
    attrs = Map.put(receipt(), :unresolved_children, ["child-1"])
    assert {:error, :invalid_reply} = V1.new(attrs)

    assert {:ok, %V1{unresolved_children: ["child-1"]}} =
             V1.new(put_in(attrs.cleanup.status, :partial))
  end

  test "rejects stale evidence, unknown enums and oversized lists" do
    attrs = receipt()
    [evidence] = attrs.cleanup.achieved

    assert {:error, :invalid_reply} =
             V1.new(put_in(attrs.cleanup.achieved, [%{evidence | attempt_id: "attempt-2"}]))

    assert {:error, :invalid_reply} = V1.new(%{attrs | decision: :unknown})

    assert {:error, :invalid_reply} =
             V1.new(Map.put(attrs, :unresolved_children, List.duplicate("child", 129)))
  end

  test "wire keys and enum spellings are stable" do
    assert {:ok, original} = V1.new(receipt())
    assert {:ok, object} = V1.to_wire(original)
    assert object["schema_version"] == 1
    assert object["decision"] == "cancelled"
    assert object["cleanup"]["required"] == ["local_worker_exit"]
    assert [evidence] = object["cleanup"]["achieved"]
    assert evidence["attempt_id"] == "attempt-1"
    assert evidence["kind"] == "local_worker_exit"
    assert object["result_ref"] == nil
    assert {:ok, ^original} = V1.from_wire(object)
    assert {:error, :invalid_reply} = V1.from_wire(%{object | "schema_version" => 2})
    assert {:error, :invalid_reply} = V1.from_wire(%{object | "decision" => "new_untrusted_enum"})
    assert {:error, :invalid_reply} = V1.from_wire(Map.delete(object, "attempt_id"))
    assert {:error, :invalid_reply} = V1.from_wire(Map.put(object, "unexpected", true))
  end

  defp receipt do
    %{
      execution_id: "exec-1",
      attempt_id: "attempt-1",
      decision: :cancelled,
      reason: "user_requested",
      decided_at_ms: 1_000,
      settled_at_ms: 1_001,
      interrupt_ack: :accepted,
      usage: %{confidence: :unknown, input_tokens: nil, output_tokens: nil},
      cleanup: %{
        status: :clean,
        required: [:local_worker_exit],
        achieved: [
          %{
            kind: :local_worker_exit,
            attempt_id: "attempt-1",
            resource_id: "worker-1",
            observer: "http-owner",
            observed_at_ms: 1_001
          }
        ],
        unresolved: [],
        error_codes: []
      }
    }
  end
end
