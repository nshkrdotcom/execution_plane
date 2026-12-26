# `core/execution_plane_contracts`

Owns the shared Execution Plane contract packet, failure taxonomy, validators,
and conformance fixtures for lineage continuity.

Contract structs use opaque credential handles. Attach grants, revocation
events and worker budgets constrain access to streams. Execution evidence
uses bounded fields, references and hashes. The original outcome retains
the raw payload.

Durable workflow activities use `ExecutionPlane.ActivitySideEffectIdempotency.v1`
to scope retries by `intent_id + idempotency_key`.
