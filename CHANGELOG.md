# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

The workspace groups independently versioned packages. See their changelogs
for the full release history.

- [Execution Plane](https://github.com/nshkrdotcom/execution_plane/blob/main/core/execution_plane/CHANGELOG.md)
- [Process](https://github.com/nshkrdotcom/execution_plane/blob/main/runtimes/execution_plane_process/CHANGELOG.md)
- [JSON-RPC](https://github.com/nshkrdotcom/execution_plane/blob/main/protocols/execution_plane_jsonrpc/CHANGELOG.md)
- [HTTP](https://github.com/nshkrdotcom/execution_plane/blob/main/protocols/execution_plane_http/CHANGELOG.md)

## CLI dependencies - 2026-12-18

- Refresh core, process, JSON-RPC and HTTP packages. Retain erlexec and use its 2.7.0 helper. Update Blitz and Weld workspace tooling.

## CLI dependencies - 2026-12-11

- Release Core 0.3.3, Process 0.3.4 and JSON-RPC 0.2.3 for attempt-scoped receipts and bounded process cleanup.

## Dependency refresh - 2026-11-11

- Refresh dependencies across the workspace.

## Dependency refresh - 2026-10-26

- Release Execution Plane 0.3.1, Process 0.3.2, and JSON-RPC 0.2.1 with current stable dependencies and Hex-only published requirements.

## Process and HTTP changes - 2026-09-07

- Prepare Process 0.3.1 with erlexec 2.4 and GroundPlane Contracts 0.1.1.
- Resolve the HTTP lane's Elixir 1.20 bitstring warning and revalidate all eight components.
- Make the node peer test start loopback distribution explicitly instead of depending on a pre-existing epmd daemon or external hostname resolution.

## [0.2.0] - 2026-07-27

- Correct the public package topology: `execution_plane` is now the core-only
  common substrate, while process and JSON-RPC are independently published
  components.
- Add interactive runtime lifecycle contracts and boundary codecs to the
  common package.
- Correct the node package's contract claim: its current admission and
  one-shot dispatch surface implements `ExecutionPlane.Node.Client`, while
  `ExecutionPlane.Runtime.Client` remains the distinct interactive lifecycle
  contract.

## [0.1.0] - 2026-07-13

- Prepare the first public `execution_plane` distribution as a released Weld
  0.8.4 monolith of the common substrate, JSON-RPC framing, and process runtime.
- Keep HTTP, SSE, WebSocket, node, and operator-terminal components outside the
  frozen foundation package.
- Replace component-application self-start assumptions with bounded supervisor
  readiness while preserving real `:erlexec` startup.
- Add generated-package topology, dependency, module-ownership, and clean
  local-override consumer proofs.

[0.2.0]: https://github.com/nshkrdotcom/execution_plane/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/nshkrdotcom/execution_plane/releases/tag/v0.1.0
