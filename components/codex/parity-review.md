# Upstream Codex parity decisions

Audit-baseline: 3d86e43b075adeba2193ec5c22ac92f55afd82e6

This records decisions for changes in upstream Codex that affect Mavericks. The initial audit baseline is upstream 0.172.0. Runtime coverage is in `docs/compatibility-matrix.md`.

After reviewing an update, record the full new source revision as `Reviewed-upstream: <SHA>` and the previous pin as `Compared-with: <SHA>`, each on its own line. Record the behavior that changed, the Mavericks disposition, and supporting evidence or the remaining check. For a deferral, include an owner and a condition to revisit it. A review with no relevant changes can say so. Decisions can land in a follow-up to the upstream bump.

## 0.180.0 on Mavericks, 2026-12-30

Reviewed-upstream: cc8ab2ea5654c15673ca3095fee461c88429a0c3
Compared-with: def35dcf1e9d26e96d542cbe87d9db15d088cb6b

`sh build/report-upstream-parity.sh` with the previous 0.179.0 and current
feature registries, the ledger and this review reported four changes.

- Incremental exec tools became stable. The six native catalog and resume
  cases passed. See [the compatibility matrix](../../docs/compatibility-matrix.md#command-sessions-and-incremental-tool-updates).
- Upstream dropped `incremental_tools_legacy_gcp`. Its ledger entry is gone.
- Upstream marked `analytics_plan_history` removed. Its old key remains
  registered. There is no new control to expose.
- The registry reports `statsig_gates` as stable. The installed CLI reported
  false by default. The codex-cli maintainers will revisit live evaluation
  when the shipped package enables it or has a configured evaluation service.

The same report against the initial 0.172.0 baseline also covers earlier
changes. The compatibility matrix records the local tests and remaining
limits for memory import, MCP, local and Cloud conversations, model lookup,
command sessions, setup and the tool catalog. Keep upstream behavior for
the status line and the retired skill search control. The codex-cli
maintainers will revisit `pets_creation` when a creation entry point can be
exercised on Mavericks. Loading an existing pet has separate coverage.

`sh build/check-upstream-features.sh` with the pinned registry and ledger
reported 86 reachable features, each with a verdict.
