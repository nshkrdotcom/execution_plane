<p align="center">
  <img src="assets/execution_plane.svg" alt="Execution Plane Workspace" width="200" height="200">
</p>

<p align="center">
  <a href="https://github.com/nshkrdotcom/execution_plane"><img src="https://img.shields.io/badge/GitHub-nshkrdotcom%2Fexecution__plane-24292e?logo=github" alt="GitHub"></a>
  <a href="https://github.com/nshkrdotcom/execution_plane/blob/main/LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue.svg" alt="MIT License"></a>
</p>

# Execution Plane Workspace

Execution Plane provides shared contracts for process execution, JSON-RPC framing,
and HTTP requests in Elixir. Start with the [package guide](guides/index.md)
and install the packages your application uses.

| Package | Purpose |
| --- | --- |
| [execution_plane](core/execution_plane/README.md) | Shared contracts and codecs |
| [execution_plane_process](runtimes/execution_plane_process/README.md) | Local processes, PTYs and stdio |
| [execution_plane_jsonrpc](protocols/execution_plane_jsonrpc/README.md) | JSON-RPC framing |
| [execution_plane_http](protocols/execution_plane_http/README.md) | HTTP requests and cancellation |

## Runtime Diagrams

```mermaid
flowchart TD
  Client["Runtime<br/>client"] --> Request["Execution<br/>request"]
  Request --> Authority["Authority<br/>verifier"]
  Request --> Target["Target<br/>verifier"]
  Authority --> Decision["Admission<br/>decision"]
  Target --> Decision
  Decision --> Node["Runtime<br/>node"]
  Node --> Process["Process<br/>lane"]
  Node --> HTTP["HTTP<br/>lane"]
  Node --> JSONRPC["JSON-RPC<br/>lane"]
  Node --> Streams["Stream<br/>lanes"]
  Process --> Evidence["Evidence<br/>packet"]
  HTTP --> Evidence
  JSONRPC --> Evidence
  Streams --> Evidence
```

```mermaid
flowchart LR
  Policy["Higher<br/>policy"] --> Calls["Runtime<br/>calls"]
  Calls --> Strong["Strong<br/>rung"]
  Calls --> Weak["Weak<br/>rung"]
  Strong --> Rejected["Rejected<br/>evidence"]
  Weak --> Accepted["Accepted<br/>evidence"]
  Rejected --> Owner["Fallback<br/>owner"]
  Accepted --> Owner
```

## Installing Packages

Add the common substrate package when you need contracts, codecs, placement
descriptors, runtime-client behaviours, evidence envelopes, and pure helpers:

```elixir
def deps do
  [
    {:execution_plane, "~> 0.3.0"}
  ]
end
```

Add only the lane and host packages the runtime uses:

```elixir
def deps do
  [
    {:execution_plane, "~> 0.3.0"},
    {:execution_plane_process, "~> 0.3.0"},
    {:execution_plane_jsonrpc, "~> 0.2.0"}
  ]
end
```

Downstream SDK users normally should not add Execution Plane deps manually.
For example, CLI provider SDKs get local subprocess execution transitively
through `cli_subprocess_core`, and REST/GraphQL-only SDKs should stay above
their HTTP or GraphQL family kit.

## Sandbox And Target Honesty

The common contracts carry `ExecutionPlane.Sandbox.Profile` and
`ExecutionPlane.Sandbox.AcceptableAttestation` values as opaque policy and
target-selection data. They do not enforce a sandbox by themselves.

`local-erlexec-weak` means local process execution with weak local
attestation. It is not a container, microVM, or cryptographic isolation claim.
Stronger target classes must be backed by a host-owned verifier and target
protocol evidence before they enter the node routing table.

## License

Licensed under the [MIT License](LICENSE).
