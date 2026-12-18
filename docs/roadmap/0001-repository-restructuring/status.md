Tracks progress against [plan.md](plan.md). Updated as each story lands.

## Current status

| Story | Name | Status | Tests |
|-------|------|--------|-------|
| 01.0 | Scaffold the `disasm` library layout | ✅ Complete | ✅ standalone `disasm` build x64+Win32; blob diff vs `ed8cf95` |
| 02.0 | Scaffold the `mhook` library layout | ✅ Complete | ✅ scratch-root `disasm`+`mhook` build x64+Win32; blob diff vs `ed8cf95` |
| 03.0 | Scaffold `mhook-test-app` and rewrite root CMake | ✅ Complete | ✅ clean root build x64+Win32; output parity x64+Win32 (Win32 re-verified over 200 runs) |

**Gate status (2026-12-18, Win32 parity re-verified after merge):** milestone exit gates passed. A clean repo-root build (VS 2022 17, Debug, `-DCMAKE_POLICY_VERSION_MINIMUM=3.5`) **built and ran on x64 and Win32**. It produced `disasm.lib`, `mhook.lib` and `mhook-test-app.exe` with 0 errors and a warning set identical to the baseline (11 on x64, 8 on Win32). No files remain under the old paths. `mhook-test-app` output parity vs the baseline passes on x64 and Win32 (see the 03.0 exit-gate interpretation and the Win32 re-verification below). `/pr-review` APPROVE for all three stories. Release builds were not exercised.

## Notes & decisions

- **2026-12-18, roadmap authored:** Milestone scoped and task-decomposed by Claude at the user's request as part of the full MhookPlus C++20 rewrite roadmap. No implementation has started.
- **2026-12-18, pre-fix ratified (user ruling):** the pre-restructuring tree did not build against Windows SDK 10.0.26100 (`cpu.h` opened `#pragma pack(push,1)` before `#include <windows.h>`, tripping winnt.h's packing static-asserts). Fixed as a separate commit `ed8cf95` before any move: `<windows.h>` now precedes the pragma; disasm's own structs remain pack(1). Baseline and every later byte-diff reference `ed8cf95`, not the original tree. Doc impact: none (ARCHITECTURE.md does not describe this include order).
- **2026-12-18, CMake 4.x policy floor:** the root `cmake_minimum_required(VERSION 3.4)` (plan text says 3.0; actual is 3.4) is rejected by CMake ≥ 4.0. Per the plan it stays untouched; every build in this milestone configures with `-DCMAKE_POLICY_VERSION_MINIMUM=3.5`. Raising the floor belongs to milestone 0002.
- **2026-12-18, baseline comparison is normalized, not byte-identical:** `mhook_example` prints PIDs, handles and pointers that vary run to run (two consecutive baseline runs differ byte-wise). "Byte-identical console output" (03.0/02, 03.0/04) is therefore checked after masking hex values and the PID (`.claude/state/0001-baseline/normalize.sh`); two normalized baseline runs are identical. Baseline captured from `ed8cf95`, Debug, both x64 and Win32 (40 lines each, exit 0).
- **2026-12-18, 01.0/04 test 2 interpretation:** migrated files must match their `ed8cf95` originals except for the `#include` lines rewritten by 01.0/03 (and 02.0/03 for `mhook.cpp`); the spec's "byte-identical" is read as "identical modulo the specified include rewrites".
- **2026-12-18, interim builds:** the root `CMakeLists.txt` changes only in 03.0, so after 01.0 the old `mhook/CMakeLists.txt` can no longer find `disasm-lib/`. Stories 01.0 and 02.0 verify their targets through a throwaway root `CMakeLists.txt` outside the repo (scratch directory); the repo-root build is expected to be broken between 01.0/02 and 03.0/03.
- **2026-12-18, 03.0 exit-gate interpretation (output parity):** the test app's hooked `HeapAlloc`/`NtClose` trace-line counts are nondeterministic in the *pre-restructuring* binary too, because hooked calls race with background (getaddrinfo) threads. In 15 runs per architecture, old Win32 gave 25/6 and 26/6, old x64 gave 21/5 and 25/6, and the new binaries showed the same spread plus one Win32 22/5. Parity is defined as: every other normalized line is identical across all old and new runs (verified, 60 runs), and the `HeapAlloc`/`NtClose` counts fall within the old binary's observed run-to-run variation. Both conditions hold on x64, but Win32 22/5 falls outside the observed old Win32 variation; its parity gate remains unresolved pending further evidence or a revised acceptance criterion.
- **2026-12-18, Win32 parity re-verified (resolves the item above):** a larger sample was run with the same binaries (`ed8cf95` `mhook_example.exe` vs `92cab46` `mhook-test-app.exe`, Win32 Debug), 100 runs each. Old `HeapAlloc`/`NtClose` counts: 21/5 ×4, **22/5 ×2**, 25/6 ×88, 26/6 ×6. New: 22/5 ×4, 25/6 ×90, 26/6 ×6. The new binary's variants are a subset of the old binary's observed variation, and every other normalized line is identical across all 200 runs. The criterion above is now met on Win32, and story 03.0 and the milestone are ✅. The binaries are unchanged by the post-merge commits on `master`, which are docs-only.
- **2026-12-18, out-of-scope doc drift (resolved in `427342e` at the user's request):** the moves leave ~60 stale references to `mhook/mhook-lib`, `mhook/disasm-lib`, `test-application` or `mhook_example` in prose and agent config: `README.md`, `ARCHITECTURE.md` (layout paragraphs), `CLAUDE.md` (Build, Architecture), `docs/agent/tutorial.md`, `docs/security/README.md`, `.claude/agents/*`, `.claude/commands/implement-*.md`, `.junie/*`. No code or build file is affected. Updated by `docs-updater` in `427342e`, which also documents the CMake ≥ 4.0 policy flag in `CLAUDE.md`/`README.md`.

## Task details

### Story 01.0 - Scaffold the `disasm` library layout (✅ 2026-12-18)

**Delivered:**
- 9 vendored files moved with `git mv` (all R100) from `mhook/disasm-lib/` to `disasm/src/` (4 `.c`) and `disasm/include/disasm/` (5 `.h`); commit `bb52f9c`.
- 9 same-directory includes rewritten to `<disasm/x.h>`; `disasm/CMakeLists.txt` defines static target `disasm` with a PUBLIC `include/` path; commit `2a3680b`.
- `mhook/disasm-lib/` removed (no tracked or on-disk files left).

**Tests / gate:** Standalone `disasm` build via a scratch root, VS 2022 Debug, x64 and Win32: 0 errors, unique warning set identical to the `ed8cf95` baseline (9 on x64, 7 on Win32). All 9 files have zero non-include line differences vs `ed8cf95`; zero quoted disasm-header includes remain. `/verify-task` PASS (task 03); `/pr-review` APPROVE (feature LGTM, security PASS with no HIGH/CRITICAL).

**Reconciliation note:** 01.0/03's success criterion says "exactly 7" rewritten include lines, but its Files section enumerates 9 (the actual count); this is a spec erratum, and the task's spec is otherwise *consumed* as written. 01.0/04 test 1 (repo-root build) was run through a scratch root, per the interim-builds decision above.

### Story 02.0 - Scaffold the `mhook` library layout (✅ 2026-12-18)

**Delivered:**
- `mhook.cpp` → `mhook/src/`, `mhook.h` → `mhook/include/mhook/` via `git mv` (both R100); `mhook/mhook-lib/` removed; commit `dc752ae`.
- `mhook.cpp` includes rewritten to `<disasm/disasm.h>` and `<mhook/mhook.h>`; `mhook/CMakeLists.txt` replaced by target `mhook` with PUBLIC `include/` and `target_link_libraries(mhook PUBLIC disasm)`; commit `69cebec`.

**Tests / gate:** Scratch-root build of `disasm`+`mhook`, VS 2022 Debug, x64 and Win32: 0 errors, warning set identical to the `ed8cf95` baseline. `mhook.cpp` differs from `ed8cf95` only in the 2 include lines, and `mhook.h` is identical. No old include forms or `mhook-lib` files remain. `/verify-task` PASS (task 03). `/pr-review` APPROVE: feature LGTM, and security CONCERNS with one MEDIUM finding. That finding is that the root `CMakeLists.txt` doesn't add `disasm` yet, so the `disasm` link name could fall back to a library search. It is the recorded interim state, and story 03.0 task 03 resolves it. Reviewers' non-blocking suggestions (drop the redundant `include_directories`, add `STATIC`, use an alias target) contradict the spec's verbatim CMake blocks, so they are left for milestone 0002.

### Story 03.0 - Scaffold `mhook-test-app` and rewrite root CMake (✅ 2026-12-18)

**Delivered:**
- `mhook-test-application.cpp` → `mhook-test-app/src/` via `git mv` (R100), plus an empty `mhook-test-app/include/mhook-test-app/.gitkeep`; commit `1add195`.
- `<mhook.h>` → `<mhook/mhook.h>`; `mhook-test-app/CMakeLists.txt` (target `mhook-test-app`, links `mhook ws2_32`, keeps `add_dependencies`) replaces `test-application/CMakeLists.txt`; root `CMakeLists.txt` adds `disasm`, `mhook`, `mhook-test-app` with the `cmake_minimum_required`/`project` lines untouched; `test-application/` retired; commit `92cab46`.

**Tests / gate:** see the gate-status line under `## Current status`. `/verify-task` PASS (task 03); `/pr-review` APPROVE (feature LGTM, no stale references in code or build files; security PASS, which confirms the 02.0 MEDIUM is resolved).

**Reconciliation note:** 03.0/03's diff shows `cmake_minimum_required(VERSION 3.0)`, but the actual line is `VERSION 3.4`, left untouched as the spec intends. The 03.0/02 instruction to capture a baseline was *consumed* earlier, in Phase R (from `ed8cf95`). The 03.0/04 criterion "byte-identical output" is *superseded* by the normalized-parity definition in Notes & decisions.

## Milestone 1 - closing summary

✅ Complete 2026-12-18; merged to `master` via PR #1 (`a42f6ec`), with Win32 output parity re-verified after the merge over 200 runs. The three targets now live at the repo root as `disasm/`, `mhook/` and `mhook-test-app/`, each with a `src/` + `include/<name>/` layout. A clean root build and run pass on x64 and Win32. No logic, signature or struct layout changed. The one source edit outside the move is the ratified `cpu.h` include-order pre-fix (`ed8cf95`). Ratified during the run: the cpu.h pre-fix (user ruling), the CMake policy-floor flag, normalized output parity, and scratch-root interim builds. Deferred: none. The prose and agent-config doc drift was fixed in `427342e`.
