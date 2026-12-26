<p align="center">
  <img src="assets/execution_plane_process.svg" alt="Execution Plane Process" width="200" height="200">
</p>

<p align="center">
  <a href="https://github.com/nshkrdotcom/execution_plane"><img src="https://img.shields.io/badge/GitHub-nshkrdotcom%2Fexecution__plane-24292e?logo=github" alt="GitHub"></a>
  <a href="https://github.com/nshkrdotcom/execution_plane/blob/main/LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue.svg" alt="MIT License"></a>
</p>

# Execution Plane Process

`execution_plane_process` owns process launch, stdio, PTY, and long-lived
process-session mechanics below family kits.

## Governed Env Boundary

Standalone callers may pass explicit `env` and `clear_env` options as before.
Governed process intents, identified by authority, lease, credential, route
template, attach grant, or target descriptor refs, default `clear_env` to
`true` and never populate `env_projection` from ambient process env. Lease or
authority materializers must pass any required process env as explicit
`env_projection` input for that one effect.

## Runtime Supervision

The standalone `:execution_plane_process` application starts the named task
and process-transport supervisors. The core-only `:execution_plane`
application does not own or start process-lane supervisors.
Runtime library calls check those supervisors directly and return
`{:error, {:runtime_not_started, :execution_plane_process}}` when they are
absent; they never try to start a component application.

The subprocess launcher still calls `Application.ensure_all_started(:erlexec)`.
That is intentional: `:erlexec` is a real external OTP dependency whose worker
must be available before operating-system process launch.

## Installation

```elixir
def deps do
  [
    {:execution_plane_process, "~> 0.4.0"}
  ]
end
```

## Strict process-tree containment

`ExecutionPlane.Process.Containment.SystemdUser` launches long-running operator
work as a transient user service with `KillMode=control-group`. Arguments stay
as argv, environment values never appear in the launcher argv, and `stop/2`
returns only after the service is inactive and its cgroup is unpopulated. This
contains descendants that call `setsid(2)` or are reparented; PID matching and
process-group cleanup are not used as substitutes.

## Guides

See [installation](https://github.com/nshkrdotcom/execution_plane/blob/main/runtimes/execution_plane_process/guides/installation.md) and [usage](https://github.com/nshkrdotcom/execution_plane/blob/main/runtimes/execution_plane_process/guides/usage.md).

## Native helper

Install a C++17 compiler and Make before running `mix deps.get` and `mix compile`.
Process 0.4.0 pins erlexec 2.7.0. Use the matching native helper shipped for your platform or build from source.

## Observing cleanup

Track dedicated process transports with `ExecutionPlane.Process.Attempt`. A cancellation acknowledgment records a decision. A clean receipt confirms closure of the dedicated transport only. It cannot certify descendant or remote provider termination. Await the handle within 30 seconds of settlement.

## License

Licensed under the [MIT License](LICENSE).
