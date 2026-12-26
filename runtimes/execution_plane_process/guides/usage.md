# Usage

Pass an idempotency key for the logical operation in the lineage options.
Reuse the key only when retrying that operation.

```elixir
{:ok, result} =
  ExecutionPlane.Process.run(
    %{command: "/usr/bin/printf", argv: ["hello"]},
    lineage: %{idempotency_key: "example-greeting-1"}
  )

%{exit: %{code: 0}, stdout: "hello"} = result.outcome.raw_payload
```

The package also exposes the lower process lane adapter and transport helpers
for more explicit runtime composition.

Active cancellation allows up to one second for a cooperative interrupt.
If the transport stays open, force-close uses the remaining time in the
five-second cleanup budget. A cooperative exit preserves the child exit code.

## Stopping a dedicated run

Use `ExecutionPlane.Process.Attempt.await(handle, 6_000)` to observe a dedicated transport after interruption. `close/3` requests cancellation and waits within one caller timeout.

A cancellation acknowledgment records the decision. Check the receipt for
`:transport_closed` before reusing resources. A wait timeout leaves cleanup
running. Local transport closure cannot prove descendant exit, remote
termination or the end of billing.
