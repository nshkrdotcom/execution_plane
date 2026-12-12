# Usage

The main helper is `ExecutionPlane.Process.run/2`.

```elixir
{:ok, result} =
  ExecutionPlane.Process.run(%{
    command: "echo",
    argv: ["hello"]
  })
```

The package also exposes the lower process lane adapter and transport helpers
for more explicit runtime composition.

Active cancellation allows up to one second for a cooperative interrupt.
If the transport stays open, force-close uses the remaining time in the
five-second cleanup budget. A cooperative exit preserves the child exit code.
