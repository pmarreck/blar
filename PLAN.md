# PLAN

Current work is ordered below. Historical split context is in docs/plan_context/2026-05-04-split-plan.md; inbox dispositions are in docs/plan_context/2026-10-14-inbox-reconciliation.md. IDs for undated work were assigned on 2026-12-20.

## Interactive guide

- [x] Publish the interactive BLAR length inspector. Verified 749 Linux checks, exact public HTML and preview, desktop and narrow browser input, reset and fallback. (impact: 5, exposure: 10, upfront: 5, carrying: 2, id: 01a293ca49e77ecbb00b440bc4198453, commit: 809c2b4, done: 2026-12-20T09:57:29.750561284-05:00)
- [x] Verify the three CI targets for b5629c1 and review the README, archive JSON v1 and macOS settings for compatibility. Keep native defaults and Keychain storage. (impact: 5, exposure: 5, upfront: 2, carrying: 1, id: 01a293e476997542a48eddf99895135f, done: 2026-12-20T09:39:14.480533500-05:00)
- During the BLIP dependency review, select a pin containing upstream fix 2001805. The current v3.1.0 decoder still needs the wasm32 shift guard. Verify browser round trips against the new pin before dropping the guard. (impact: 1, exposure: 5, upfront: 1, carrying: 1, id: 01a293e6bf737a8eb8d64948bdf24b3e)
- [x] Hide the native caret inside Ghostty and blink its painted block only while the prompt and document have focus. Verify typing and focus transitions on Pages. (impact: 5, exposure: 10, upfront: 2, carrying: 1, id: 01a294847b1c79d6a446a6709a1f6a32, done: 2026-12-20T13:33:38.524471064-05:00)
- [x] Anchor Ghostty’s keyboard input to the terminal so dragging to copy bytes keeps the page in place. Check the scroll position and copied text with real mouse events. (impact: 5, exposure: 10, upfront: 1, carrying: 1, id: 01a294ce00f47ea4835f6611102fa82c, done: 2026-12-20T14:25:50.007921809-05:00)
- [ ] Migrate the shared README.html and index.html guide to Elm with the qualified terminal components. Preserve anchors, accessible fallback and offline length checks. Verify the real peek parser against native blar, ultrawide and phone layouts, and optimized Elm with review. (impact: 10, exposure: 10, upfront: 7, carrying: 3, id: 01a294efcb9a7182b0cf7dee22be8155)
- [ ] Await the qualified LineEditor and Ghostty v1 releases from xattr_stream. Pin the published revisions, hashes and licenses in Nix after checking the tested API. Test middle edits, wrapping, paste, history, submitted bytes, selection and the focused cursor pulse in Chromium. (impact: 5, exposure: 10, upfront: 4, carrying: 2, id: 01a294efcecc7d469045d70fdc746624)

## Reconstruction fidelity

- [x] Correct audit reporting so a byte mismatch never claims decoded-content preservation without a separate content check. (impact: 5, exposure: 5, upfront: 1, carrying: 1, done: 2026-10-14T15:06:00-04:00, commit: b5629c1, id: 01a13bcea1c0700080038d0d5c350140)
- [x] Measure 20 deterministic PNG/ZIP/PDF roundtrips, distinguish byte identity from decoded-content checks, and include them in ./test. (impact: 10, exposure: 5, upfront: 4, carrying: 2, done: 2026-10-14T15:06:00-04:00, commit: b5629c1, context: docs/plan_context/2026-10-14-reconstruction-baseline.md, id: 01a13bcea1c0700080038d0d5c350141)
- [x] Include the omitted directory/metadata and explode/implode suites; pass all 744 Linux checks with the macOS-only xattr case explicitly skipped. (impact: 5, exposure: 10, upfront: 2, carrying: 2, done: 2026-10-14T15:06:00-04:00, commit: b5629c1, id: 01a13bcea1c0700080038d0d5c350142)
- [ ] Expand per-format reconstruction measurements to representative public corpora after the bounded baseline; disclose unverified content preservation. (context: INTENT.md, impact: 5, exposure: 5, upfront: 7, carrying: 4, id: 01a293cc4ba873b986c2737a8fe89b21)
- [ ] Warn before recompressing formats whose original DEFLATE bytes cannot be guaranteed; distinguish content preservation from forensic byte identity. (impact: 10, exposure: 5, upfront: 4, carrying: 2, id: 01a293cc4bbf7ea0ab0ebeb42b787d2c)

## Follow-up work

- [ ] Add focused regression coverage for enable_image=false and verify downstream consumers can omit libjxl. (impact: 5, exposure: 5, upfront: 3, carrying: 2, id: 01a293cc4be7740bb2830545011cddd1)
- [ ] Audit the historical split checklist against shipped code before treating unchecked entries as remaining work. (context: docs/plan_context/2026-05-04-split-plan.md, impact: 1, exposure: 5, upfront: 3, carrying: 1, id: 01a293cc4bfb7cf8b303a14584b402f5)
- [ ] Review cohesion and the two conditional unreachable-branch risks preserved from the June review; reproduce any defect before changing code. (context: docs/plan_context/2026-10-14-inbox-reconciliation.md, impact: 5, exposure: 1, upfront: 4, carrying: 2, id: 01a293cc4c157bfd85d8e691102a6ed5)
- [ ] Evaluate a BLIP dependency upgrade when measuring dictionary access; current pin is v3.1.0. (context: docs/plan_context/2026-10-14-inbox-reconciliation.md, impact: 1, exposure: 1, upfront: 6, carrying: 4, id: 01a293cc4c377baaaa501eba270ab218)
- [ ] Add independent macOS GUI windows for concurrent archive operations. (context: docs/plan_context/2026-05-04-split-plan.md, impact: 5, exposure: 5, upfront: 6, carrying: 4, id: 01a293cc4c5b7f29b85062571838edca)
- [ ] Add cancellation to GUI archive operations with resource and partial-output cleanup. (context: docs/plan_context/2026-05-04-split-plan.md, impact: 5, exposure: 5, upfront: 7, carrying: 4, id: 01a293cc4c757b229709d1c3e206d214)

## Recent completion

- [x] Reconcile published branches, establish INTENT.md, and migrate file-purpose notes. (impact: 5, exposure: 10, upfront: 5, carrying: 1, done: 2026-09-27T14:44:33-04:00, commit: a07d64c, id: 01a0e1050e00700080177c3f88a0d8fc)
- [x] Port fixtures and optional helpers to LuaJIT; pass 681 master-suite checks and 97 sandboxed helper checks without Python. (impact: 5, exposure: 10, upfront: 6, carrying: 3, done: 2026-09-27T15:07:00-04:00, commit: 61d6998, id: 01a0e44370207000800b41114607540e)
