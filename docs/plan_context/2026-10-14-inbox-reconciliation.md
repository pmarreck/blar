# Inbox reconciliation, 2026-10-14

Eight historical or coordination notes were reviewed against the current tree
and the decisions in INTENT.md. Handled envelopes are retained outside the
repository in recoverable Trash storage.

| Request | Current evidence and disposition |
|---|---|
| April 22 duplicate Git trees | The note includes an April 24 completion log: the objects were unreachable from published branches, and cleanup required no history rewrite or force-push. Do not repeat the original proposed rewrite. |
| April 24 SEGMENT proposal | Generic segmentation belongs to BLIP. The pinned dependency supplies `segmentation_mod`, exported through `src/lib.zig`; `tests/segmentation_test.sh` exercises the consumer. The archive spec delegates primitive wire semantics upstream. The old proposal does not authorize a second implementation here. |
| May 4 project split | INTENT.md and TERMINOLOGY.md now separate BLIP, BLAR, mini_blar, and printable-binary. The historical checklist still needs an evidence-based review; an unchecked historical box is not proof that code is missing. |
| June 1 organization review | Current lengths are 3,682 lines in `src/lib.zig`, 2,136 in `src/pdf.zig`, and 1,738 in `src/archive.zig`. Preserve the cohesion concern for a focused review; line count alone does not justify a refactor. |
| June 1 incomplete-functionality review | `src/deflate_emit.zig` still has fingerprint integration TODOs. Exact DEFLATE reconstruction is an open goal, with disclosure required by INTENT.md. The `unreachable` branches at `src/poke.zig:685` and `src/json_serde.zig:634` were conditional risks, not reproduced defects. Preserve them for focused invariant review. |
| June 2 BLIP fast dictionary access | The project still pins BLIP v3.1.0. The v3.2.0 upgrade was optional and introduced no wire change according to the release note. Evaluate dependency and lookup improvements when indexed access is measured; do not claim the announced speedups are present here. |
| September 23 restoration | The old readiness-only hold was superseded by later project work and the October 14 instruction to resume an approved bounded milestone. |
| October 14 continuation | Resume the first fidelity-measurement task. Measure a small deterministic PNG/ZIP/PDF set, keep byte comparisons separate from content checks, and make the bounded checks reachable from `./test`. No unresolved owner decision is needed for this scope. |

The existing audit report labels every byte mismatch as content-only
preservation even though it only compares hashes. Correct that claim under a
failing regression before relying on the report. Broader corpus collection,
fingerprint reconstruction, CLI warning design, GUI work, and dependency
upgrades remain separate tasks.

The complete runner omitted the existing directory/metadata and
explode/implode suites. They are now included. Their fixture work also updates
obsolete CLI syntax, keeps scratch below the supplied temporary root, replaces
unseeded random input, and verifies that intentional corruption changes bytes.
Platform-specific skips remain visible in the complete runner's output.
