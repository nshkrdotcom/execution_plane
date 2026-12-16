# ADR-008: Provider SDKs Keep Provider Semantics And Drop Runtime Ownership

## Decision

These repos keep provider semantics and drop lower runtime ownership:

- `../codex_sdk`
- `../claude_agent_sdk`
- `../gemini_cli_sdk`
- `../amp_sdk`
- `../notion_sdk`
- `../github_ex`
- `../linear_sdk`

## Rationale

The provider repos are valuable as semantic surfaces.

They are not the right home for the unified Execution Plane substrate, and they must not leak that lower substrate as their new public API.
