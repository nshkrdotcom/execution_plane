# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.4.0] - 2026-12-25

### Added

- Track dedicated process transports with `ExecutionPlane.Process.Attempt`.

## [0.3.6] - 2026-12-25

- Require Execution Plane 0.3.5 and refresh the lockfile, including `earmark_parser` 1.4.49.
- Use a sibling Execution Plane checkout for local Mix when that checkout is
  present. Hex packaging still declares the Hex requirement.

## [0.3.5] - 2026-12-18

- Use erlexec 2.7.0 and verify the native helper with process lifecycle tests.

## [0.3.4] - 2026-12-11

- Require Execution Plane 0.3.3 and pin erlexec 2.6.0 to build a matching native helper from source.
- This temporary pin excludes later upstream SIGPIPE and process-group cleanup fixes. Revisit it when Hex ships a compatible source and helper pair.
- Include the systemd stop command in the cleanup timeout and check the recorded cgroup.
- Bound graceful interrupt and force close under one process cleanup budget. Update ExDoc to 0.40.5.

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.3.3] - 2026-11-11

- Refresh dependency requirements and the Hex lockfile.

## [0.3.2] - 2026-10-26

### Changed

- Update all dependency requirements and the complete Hex lockfile to current stable releases.
- Require Execution Plane 0.3.1 and erlexec 2.5.0; use a package-specific source tag for documentation.

## [0.3.1] - 2026-09-17

### Changed

- Require `ground_plane_contracts ~> 0.1.1` and refresh locked dependencies for warning-free current-toolchain builds.

- Updated `erlexec` dependency to `~> 2.4` (`2.4.0`) to replace the retired `2.3.4` release and incorporate upstream bugfix for exec-port EOF high-CPU loop.

## [0.3.0] - 2026-08-10

### Added

- Add strict transient `systemd --user` service containment with
  `KillMode=control-group`, structured argv, name-only environment inheritance,
  observable cgroup identity, and prove-empty shutdown.
- Treat commands that complete before the first status poll as successful
  starts, while preserving typed startup failures.
- Cover escaped `setsid` descendants and fast-completing services with real
  systemd-user integration tests.

## [0.2.0] - 2026-08-10

### Fixed

- Make dependency selection collision-proof in parent Mix graphs: source
  checkouts resolve against the Execution Plane registry explicitly, while a
  packaged project uses its declared Hex requirements directly.

## [0.1.2] - 2026-08-10

### Fixed

- Make the published package loadable by any consumer. 0.1.1 required
  `build_support/dependency_sources.exs` from a path outside the tarball, so
  `mix compile` in a consuming project died while Mix loaded this dependency's
  project. 0.1.1 is retired.
- `mix.exs` now detects whether it is running inside the workspace checkout: in
  the workspace it resolves siblings through the dependency-source registry, and
  anywhere else it declares plain Hex requirements.

## [0.1.1] - 2026-08-10

### Fixed

- `ExecutionPlane.Process.Transport.Surface.capabilities/1` guarded its `with`
  clause on `is_atom/1` alone. `nil` is an atom, so a missing `surface_kind`
  satisfied the guard and was forwarded to the adapter registry, which reported
  `{:unsupported_surface_kind, nil}` instead of the
  `{:invalid_execution_surface, opts}` the function defines for that case. The
  same shape made the function's own `nil ->` clause unreachable.
- The guest bridge frame decoder read `length` from outside a bitstring match
  without pinning it. That works on current Elixir, is a hard error on newer
  releases, and reads ambiguously against `Kernel.length/1`.

### Removed

- Dead code the compiler had proved unreachable: two `chunk || ""` fallbacks
  where `decode_bytes/1` always returns a binary on that path, a
  `normalize_env_value/1` boolean clause already covered by the atom clause
  above it, and a `keyword_list?/1` catch-all whose callers all guard on
  `is_list/1`.

## [0.1.0] - 2026-07-27

### Added

- Initial release.

[0.4.0]: https://github.com/nshkrdotcom/execution_plane/compare/execution_plane_process-v0.3.6...execution_plane_process-v0.4.0
[0.3.6]: https://github.com/nshkrdotcom/execution_plane/compare/execution_plane_process-v0.3.5...execution_plane_process-v0.3.6
[0.3.5]: https://github.com/nshkrdotcom/execution_plane/compare/execution_plane_process-v0.3.4...execution_plane_process-v0.3.5
[0.3.4]: https://github.com/nshkrdotcom/execution_plane/compare/execution_plane_process-v0.3.3...execution_plane_process-v0.3.4
[0.3.3]: https://github.com/nshkrdotcom/execution_plane/compare/execution_plane_process-v0.3.2...execution_plane_process-v0.3.3
[0.3.2]: https://github.com/nshkrdotcom/execution_plane/compare/v0.3.1...execution_plane_process-v0.3.2
[0.3.1]: https://github.com/nshkrdotcom/execution_plane/compare/execution_plane_process-v0.3.0...v0.3.1
[0.3.0]: https://github.com/nshkrdotcom/execution_plane/compare/execution_plane_process-v0.2.0...execution_plane_process-v0.3.0
[0.2.0]: https://github.com/nshkrdotcom/execution_plane/compare/execution_plane_process-v0.1.2...execution_plane_process-v0.2.0
[0.1.2]: https://github.com/nshkrdotcom/execution_plane/compare/execution_plane_process-v0.1.1...execution_plane_process-v0.1.2
[0.1.1]: https://github.com/nshkrdotcom/execution_plane/compare/execution_plane_process-v0.1.0...execution_plane_process-v0.1.1
[0.1.0]: https://github.com/nshkrdotcom/execution_plane/releases/tag/execution_plane_process-v0.1.0
