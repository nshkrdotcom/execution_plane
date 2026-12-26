# Execution Plane Guide

Execution Plane provides the shared lower-runtime layer used by higher-level
Elixir SDKs and family kits. It keeps execution contracts, placement
descriptors, target/admission values, evidence envelopes, codecs, and runtime
behaviours in one common substrate so product libraries can keep their own
semantic APIs.

## Published Surfaces

- `ExecutionPlane.Runtime.SettlementReceipt.V1` records cleanup evidence for one
  attempt. A stop acknowledgment alone cannot prove cleanup. Use `new/1` to
  validate the receipt before accepting its evidence.

- `ExecutionPlane.Contracts`: versioned carried contract structs and
  normalizers
- `ExecutionPlane.Kernel`: route validation and pure dispatch planning
- `ExecutionPlane.Admission.Request`, `.Decision`, and `.Rejection`: node
  admission boundary values
- `ExecutionPlane.Authority.Ref` and `.Verifier`: opaque authority references
  and host-registered verification behaviour
- `ExecutionPlane.Sandbox.Profile` and `.AcceptableAttestation`: opaque
  policy carriage and target-selection inputs
- `ExecutionPlane.Target.Descriptor`, `.Attestation`, `.Verifier`, and
  `.Client`: verified target model and target protocol seam
- `ExecutionPlane.Runtime.Client` and `.NodeDescriptor`: governed runtime
  client boundary
- `ExecutionPlane.ExecutionRequest`, `.ExecutionResult`,
  `.ExecutionEvent`, `.Evidence`, and `.ExecutionRef`: serializable execution
  and evidence values
- `ExecutionPlane.Lane.Adapter` and `.Capabilities`: lane adapter contracts
- `ExecutionPlane.Placements`: local, SSH, and guest placement descriptors
- `ExecutionPlane.LowerSimulation`: lower-boundary simulation evidence helpers

## Choosing The Right Layer

Use `execution_plane` directly when you are building a family kit or runtime
adapter that needs common lower contracts.

Use a lane package when your repo directly owns that lane:

- use `execution_plane_process` for local process/PTY/stdio execution
- use `execution_plane_http` for unary HTTP execution
- use `execution_plane_jsonrpc` for JSON-RPC framing and correlation
- use `execution_plane_sse` or `execution_plane_websocket` for lower realtime
  streams
- use `execution_plane_node` when you are hosting governed runtime admission
  over explicitly registered lanes and targets
- use `execution_plane_operator_terminal` for operator-facing terminal
  surfaces

Use a higher-level package when you need provider or product semantics:

- CLI SDKs normally consume `cli_subprocess_core`; downstream SDK users do not
  manually declare Execution Plane deps for ordinary CLI subprocess behavior.
- HTTP/provider SDKs keep their provider API above Pristine or another family
  kit.
- GraphQL/provider SDKs keep GraphQL semantics above Prismatic.
- Self-hosted inference SDKs keep model-server semantics above this
  package.

The node validates authority, target descriptors, attestation and lane
availability before dispatch. A local process with `local-erlexec-weak`
attestation has no sandbox guarantee.

## Persistence

Execution state lives in memory by default. Applications that need state to
survive a process restart must provide durable storage and handle recovery.
