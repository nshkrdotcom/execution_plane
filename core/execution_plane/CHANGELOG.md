# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.3.5] - 2026-12-25

- Refresh the lockfile, including `earmark_parser` 1.4.49.
- Resolve published Ground Plane packages from Hex without a workspace
  bootstrap environment variable.

## [0.3.4] - 2026-12-18

- Refresh package dependencies and documentation builds for the December CLI releases.

## [0.3.3] - 2026-12-11

- Add the native settlement receipt V1 type with a bounded wire codec and attempt-scoped evidence validation.
- Update ExDoc to 0.40.5 in the package requirement and lockfile.

## [0.3.2] - 2026-11-11

- Refresh dependency requirements and the Hex lockfile.

## [0.3.1] - 2026-10-26

### Changed

- Update all dependency requirements and the complete Hex lockfile to current stable releases.
- Require GroundPlane Contracts 0.1.1 and use a package-specific source tag for documentation.

## [0.3.0] - 2026-08-10

- Make dependency selection independent of whichever repository first loaded
  the shared `DependencySources` module. Source-workspace builds pass the
  Execution Plane repository root explicitly; published-package builds use the
  call-site Hex requirements without reading a consumer's workspace registry.

## [0.2.3] - 2026-08-10

- Make the published package loadable by any consumer. 0.2.1 and 0.2.2 required
  `build_support/dependency_sources.exs` from a path outside the tarball, so
  `mix compile` in a consuming project died while Mix loaded this dependency's
  project. Both are retired.
- `mix.exs` now detects whether it is running inside the workspace checkout.
  In the workspace it resolves siblings through the dependency-source registry
  as before; anywhere else it declares plain Hex requirements and never touches
  `build_support`.

## [0.2.2] - 2026-08-10

- Make the published package self-describing. `mix.exs` resolved its
  dependencies through the workspace dependency-source registry, reading a
  config file two directories above itself — a path that exists in this
  checkout and not inside a published tarball, which does not ship
  `build_support/`. Any consumer resolving `execution_plane` from Hex failed
  while Mix loaded the dependency's project. 0.2.1 shipped with this defect.
- Dependency source resolution now treats an absent registry as the ordinary
  state of a published package rather than a missing file, and falls back to
  the `hex:` requirement stated at the call site. Local development still
  resolves siblings by path, unchanged.

## [0.2.1] - 2026-08-10

- Remove two unreachable `normalize_atomish/1` heads in
  `ExecutionPlane.Placements.Capabilities`. The function is only ever reached
  from the `is_binary` branch of `fetch_member/4`, so its atom and catch-all
  clauses were dead code the compiler had already proved unreachable. No
  behavioural change.

## [0.2.0] - 2026-07-27

- Publish `execution_plane` as the common core-only substrate; JSON-RPC and
  process runtime ownership now lives exclusively in their component packages.
- Add the admitted interactive runtime lifecycle contracts, bounded runtime
  errors and status/events, attach and input envelopes, and their boundary
  codecs.
- Replace the former execute/stream runtime-client callbacks with the
  start/subscribe/input/status/cancel lifecycle.

## [0.1.0] - 2026-07-14

Initial release.

[0.3.5]: https://github.com/nshkrdotcom/execution_plane/compare/execution_plane-v0.3.4...execution_plane-v0.3.5
[0.3.4]: https://github.com/nshkrdotcom/execution_plane/compare/execution_plane-v0.3.3...execution_plane-v0.3.4
[0.3.3]: https://github.com/nshkrdotcom/execution_plane/compare/execution_plane-v0.3.2...execution_plane-v0.3.3
[0.3.2]: https://github.com/nshkrdotcom/execution_plane/compare/execution_plane-v0.3.1...execution_plane-v0.3.2
[0.3.1]: https://github.com/nshkrdotcom/execution_plane/compare/v0.3.0...execution_plane-v0.3.1
[0.3.0]: https://github.com/nshkrdotcom/execution_plane/compare/v0.2.3...v0.3.0
[0.2.3]: https://github.com/nshkrdotcom/execution_plane/compare/v0.2.2...v0.2.3
[0.2.2]: https://github.com/nshkrdotcom/execution_plane/compare/v0.2.1...v0.2.2
[0.2.1]: https://github.com/nshkrdotcom/execution_plane/compare/v0.2.0...v0.2.1
[0.2.0]: https://github.com/nshkrdotcom/execution_plane/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/nshkrdotcom/execution_plane/releases/tag/v0.1.0
