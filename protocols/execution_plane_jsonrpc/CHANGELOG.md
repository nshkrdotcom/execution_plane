# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.2.5] - 2026-12-25

- Require Execution Plane 0.3.5 and refresh the lockfile, including `earmark_parser` 1.4.49.
- Use a sibling Execution Plane checkout for local Mix when that checkout is
  present. Hex packaging still declares the Hex requirement.

## [0.2.4] - 2026-12-18

- Refresh the shared Execution Plane dependency and documentation build.

## [0.2.3] - 2026-12-11

- Require Execution Plane 0.3.3 and update ExDoc to 0.40.5. The JSON-RPC wire format is unchanged.

## [0.2.2] - 2026-11-11

- Refresh dependency requirements and the Hex lockfile.

## [0.2.1] - 2026-10-26

### Changed

- Update all dependency requirements and the complete Hex lockfile to current stable releases.
- Require Execution Plane 0.3.1 through the standard optional MWO bootstrap with ordinary Hex defaults.

## [0.2.0] - 2026-08-10

### Fixed

- Require the core-only `execution_plane ~> 0.3.0` release so JSON-RPC can
  resolve in the same graph as current Execution Plane consumers.

## [0.1.0] - 2026-07-27

### Added

- Initial release.

[0.2.5]: https://github.com/nshkrdotcom/execution_plane/compare/execution_plane_jsonrpc-v0.2.4...execution_plane_jsonrpc-v0.2.5
[0.2.4]: https://github.com/nshkrdotcom/execution_plane/compare/execution_plane_jsonrpc-v0.2.3...execution_plane_jsonrpc-v0.2.4
[0.2.3]: https://github.com/nshkrdotcom/execution_plane/compare/execution_plane_jsonrpc-v0.2.2...execution_plane_jsonrpc-v0.2.3
[0.2.2]: https://github.com/nshkrdotcom/execution_plane/compare/execution_plane_jsonrpc-v0.2.1...execution_plane_jsonrpc-v0.2.2
[0.2.1]: https://github.com/nshkrdotcom/execution_plane/compare/execution_plane_jsonrpc-v0.2.0...execution_plane_jsonrpc-v0.2.1
[0.2.0]: https://github.com/nshkrdotcom/execution_plane/compare/execution_plane_jsonrpc-v0.1.0...execution_plane_jsonrpc-v0.2.0
[0.1.0]: https://github.com/nshkrdotcom/execution_plane/releases/tag/execution_plane_jsonrpc-v0.1.0
