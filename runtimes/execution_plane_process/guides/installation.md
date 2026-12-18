# Installation

Add the package as a dependency:

```elixir
def deps do
  [
    {:execution_plane_process, "~> 0.3.5"}
  ]
end
```

Use a sibling path dependency while developing in the workspace. Use the Hex
version when publishing.

## Native helper

Install a C++17 compiler and Make before running `mix deps.get` and `mix compile`.
Process 0.3.5 pins erlexec 2.7.0. Use the matching native helper shipped for your platform or build from source.
