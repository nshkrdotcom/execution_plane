# Execution Plane Node

<p align="center">
  <img src="assets/execution_plane_node.svg" width="200" height="200" alt="Execution Plane Node logo">
</p>

<p align="center">
  <a href="https://github.com/nshkrdotcom/execution_plane"><img alt="GitHub" src="https://img.shields.io/badge/github-nshkrdotcom%2Fexecution_plane-24292f?logo=github"></a>
  <a href="LICENSE"><img alt="License: MIT" src="https://img.shields.io/badge/license-MIT-blue.svg"></a>
</p>

`execution_plane_node` is the lane-neutral control-plane runtime for governed
admission and active effect dispatch. `ExecutionPlane.Node.DistributedClient`
implements the interactive `ExecutionPlane.Runtime.Client` lifecycle against
a trusted local or `{registered_name, node}` server target. Supervised
temporary workers keep execution, input, output, cancellation, receipts, and
cleanup outside the Node Server callback.

## Installation

```elixir
def deps do
  [
    {:execution_plane_node, "~> 0.1.0"}
  ]
end
```

## Guides

See [installation](https://github.com/nshkrdotcom/execution_plane/blob/main/runtimes/execution_plane_node/guides/installation.md) and [usage](https://github.com/nshkrdotcom/execution_plane/blob/main/runtimes/execution_plane_node/guides/usage.md).
