# Installation

Add the package as a dependency:

```elixir
def deps do
  [
    {:execution_plane_process, "~> 0.3.4"}
  ]
end
```

Use a sibling path dependency while developing in the workspace. Use the Hex
version when publishing.

## Native helper

Install a C++17 compiler and Make before running `mix deps.get` and `mix compile`.
Process 0.3.4 pins erlexec 2.6.0 so its native helper builds from the same
source as the Erlang client. Later 2.6 releases can download a 2.7 helper
that uses a different wire format. Remove any override forcing that combination.
