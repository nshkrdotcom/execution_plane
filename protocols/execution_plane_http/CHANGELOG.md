# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.2.3] - 2026-12-25

- Require Execution Plane 0.3.5 and refresh the lockfile, including `earmark_parser` 1.4.49.
- Use a sibling Execution Plane checkout for local Mix when that checkout is
  present. Hex packaging still declares the Hex requirement.

## [0.2.2] - 2026-12-18

- Add opt-in attempt settlement for owned local HTTP sessions when paired with a V1-capable Core. Report unverified transport stop as unresolved.

- Preserve lower cancellation failures alongside the original failure when the runtime gateway unwinds a failed operation.

- Bound unary cancellation acknowledgment and worker join under one cleanup budget.
- Monitor active HTTP owners and cancel their request on owner exit.
- Update ExDoc to 0.40.5 in the package requirement and lockfile.

## [0.2.1] - 2026-11-11

- Refresh dependency requirements and the Hex lockfile.

## [0.2.0] - 2026-09-17

- Add cancelable unary HTTP sessions with `ExecutionPlane.HTTP.start_unary/2`,
  `await_unary/2`, and `cancel_unary/2` while preserving the existing kernel
  dispatch/result lifecycle.
- Expose the lower `ExecutionPlane.Protocols.HTTP.start_request/6` and
  `cancel_request/1` primitives backed by asynchronous `:httpc` requests and
  physical `:httpc.cancel_request/1` cancellation.
- Normalize cancelled unary sessions through the existing shared
  `:cancellation` failure class and keep ordinary `unary/2` behavior unchanged.
- Add a real `:gen_tcp` holding-server acceptance test that observes the client
  socket closing after cancellation and rejects late successful completion.
- Document owner-bound await semantics, cross-process cancellation, timeout
  cleanup, completion/cancellation race semantics, cancellation-reason
  redaction, and the fact that local cancellation cannot roll back a remote
  side effect that may already have begun.

## [0.1.0] - 2026-09-16

- Refresh all direct dependency requirements to current stable releases and update
  the complete resolved dependency graph (2026-09-16).

- Initial standalone unary HTTP lane, including direct and runtime-client execution.
- Default to the published `execution_plane ~> 0.3.0` dependency for all Mix tasks.
  Local source substitution uses the standard workspace bootstrap hook.
- Pin chunk sizes in bitstring matches for warning-free compilation.

[0.2.3]: https://github.com/nshkrdotcom/execution_plane/compare/execution_plane_http-v0.2.2...execution_plane_http-v0.2.3
[0.2.2]: https://github.com/nshkrdotcom/execution_plane/compare/execution_plane_http-v0.2.1...execution_plane_http-v0.2.2
[0.2.1]: https://github.com/nshkrdotcom/execution_plane/compare/execution_plane_http-v0.2.0...execution_plane_http-v0.2.1
[0.2.0]: https://github.com/nshkrdotcom/execution_plane/compare/execution_plane_http-v0.1.0...execution_plane_http-v0.2.0
[0.1.0]: https://github.com/nshkrdotcom/execution_plane/releases/tag/execution_plane_http-v0.1.0
