# PLAN

Current work is ordered below. Historical split context is in docs/plan_context/2026-05-04-split-plan.md; inbox dispositions are in docs/plan_context/2026-10-14-inbox-reconciliation.md.

## Reconstruction fidelity

- [x] Correct audit reporting so a byte mismatch never claims decoded-content preservation without a separate content check (done 2026-10-14 15:06 EDT).
- [x] Measure 20 deterministic PNG/ZIP/PDF roundtrips, distinguish byte identity from decoded-content checks, and include them in ./test (done 2026-10-14 15:06 EDT; context: docs/plan_context/2026-10-14-reconstruction-baseline.md).
- [x] Include the omitted directory/metadata and explode/implode suites; pass all 744 Linux checks with the macOS-only xattr case explicitly skipped (done 2026-10-14 15:06 EDT).
- [ ] Expand per-format reconstruction measurements to representative public corpora after the bounded baseline; disclose unverified content preservation (context: INTENT.md).
- [ ] Warn before recompressing formats whose original DEFLATE bytes cannot be guaranteed; distinguish content preservation from forensic byte identity.

## Follow-up work

- [ ] Add focused regression coverage for enable_image=false and verify downstream consumers can omit libjxl.
- [ ] Audit the historical split checklist against shipped code before treating unchecked entries as remaining work (context: docs/plan_context/2026-05-04-split-plan.md).
- [ ] Review cohesion and the two conditional unreachable-branch risks preserved from the June review; reproduce any defect before changing code (context: docs/plan_context/2026-10-14-inbox-reconciliation.md).
- [ ] Evaluate a BLIP dependency upgrade when measuring dictionary access; current pin is v3.1.0 (context: docs/plan_context/2026-10-14-inbox-reconciliation.md).
- [ ] Add independent macOS GUI windows for concurrent archive operations (context: docs/plan_context/2026-05-04-split-plan.md).
- [ ] Add cancellation to GUI archive operations with resource and partial-output cleanup (context: docs/plan_context/2026-05-04-split-plan.md).

## Recent completion

- [x] Reconcile published branches, establish INTENT.md, and migrate file-purpose notes (done 2026-09-27, commits eef68d5 and a07d64c).
- [x] Port fixtures and optional helpers to LuaJIT; pass 681 master-suite checks and 97 sandboxed helper checks without Python (done 2026-09-27 15:07 EDT, commit 61d6998).
