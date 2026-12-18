Tracks progress against [plan.md](plan.md). Updated as each story lands.

## Current status

| Story | Name | Status | Tests |
|-------|------|--------|-------|
| 01.0 | Raise language standard and compiler flags | ✅ Complete | ✅ clean x64+Win32 build, 0 warnings at `/W4 /WX`; output parity 30 runs/arch |
| 02.0 | Static analysis and formatting gate alignment | ✅ Complete | ✅ format gate exit 0; tidy gate runs (informational, 0 disasm findings) |
| 03.0 | Sanitizer-enabled Debug configuration | ✅ Complete | ✅ ASan Debug x64+Win32 build and clean run; default build unaffected |

**Gate status (2026-12-18):** milestone exit gates passed.
- **Default build:** clean VS 2022 Debug builds (`-DCMAKE_POLICY_VERSION_MINIMUM=3.5`) **built and ran on x64 and Win32**. All 3 targets compile at `/W4 /WX` with 0 warnings and 0 errors, `mhook` and `mhook-test-app` at C++20, `disasm` as C.
- **Output parity:** 20 runs per architecture on the final tree match the 0001 baseline outside the `HeapAlloc`/`NtClose` lines, whose counts are within the old binary's variance.
- **ASan:** `MHOOK_ENABLE_ASAN=ON` Debug builds and runs clean on x64 and Win32, with no AddressSanitizer reports.
- **Scripts:** `check_format` exits 0 (`.sh` and `.ps1`), and `check_tidy` runs informationally with 868 legacy findings, 0 from disasm.
- **Reviews:** `/pr-review` APPROVE for all 3 stories.
- **Not exercised:** Release configurations, and the non-MSVC `-Wall -Wextra -Werror` branch.

## Notes & decisions

- **2026-12-18, roadmap authored:** Milestone scoped and task-decomposed by Claude at the user's request as part of the full MhookPlus C++20 rewrite roadmap. No implementation has started.
- **2026-12-18, Phase R - prerequisite:** milestone 0001 is merged (PR #1). Its Win32 output-parity gate was re-verified over 200 runs and closed ✅ (`de5c429`, on this branch).
- **2026-12-18, disasm `/W4 /WX` ruling (user):** the plan's exit gate ("all 3 targets at zero warnings under `/W4 /WX`") conflicts with its non-goal ("no change to any file under `disasm/`"). At `/W4`, disasm has ~30 distinct vendored warnings (C4245, C4702, C4477/C4474, C4100, C4324, C4201, …). Ruling: disasm compiles at `/W4 /WX`, and `disasm/CMakeLists.txt` carries a commented, target-scoped `/wd` list for exactly the warning IDs the vendored code triggers today. There are no source edits, and any new warning class still fails the build. This supersedes 01.0/02's "suppression scoped to the tables file only" constraint for disasm.
- **2026-12-18, Phase R - C++20 implies `/permissive-`:** with `cxx_std_20`, MSVC rejects `char* ip = "localhost"` (C2440) in `mhook-test-application.cpp`, so 01.0/01 ("no source file modified") cannot build alone. Disposition: a minimal `const char*` fix lands with 01.0/01 as its precursor, with no behaviour change.
- **2026-12-18, Phase R - measured `/W4` fixups:** `mhook.cpp` is clean on x64. On Win32 it has C4310 (constant truncation at lines 409-410, in the x64 range arithmetic of `TrampolineAlloc`) and C4100 (unused `FixupIPRelativeAddressing` parameters). The test app has C4477 printf-format mismatches at lines 83 and 113. All are fixable without behaviour change, and the C4310 truncation is pre-existing Win32 behaviour, which is kept and flagged for milestone 0005.
- **2026-12-18, Phase R - gaps:** no 0002 task raises the root `cmake_minimum_required(VERSION 3.4)`, despite 0001's note. It is left as is (not added to scope), and builds keep `-DCMAKE_POLICY_VERSION_MINIMUM=3.5`. `clang-format`/`clang-tidy` come from the VS 2022 bundled LLVM (`VC/Tools/Llvm/x64/bin`), as neither is on `PATH`.
- **2026-12-18, for milestone 0005 (from 01.0 security review):** (1) make `TrampolineAlloc`'s range code architecture-specific. On x86, rel32 reaches any address, so the truncated x64 window only restricts placement for no reason; it is harmless, but the C4310 pragma should be removed with it. (2) `BlockAlloc`'s alternating search stops when one side leaves the window even if the other side has room, and its pointer arithmetic can go below 0 (UB). Test Win32 large-address-aware with a hook target above 2 GB. (3) Review the disasm C4245 sites on the displacement path feeding `FixupIPRelativeAddressing` once. (4) Consider `DISASM_SUPPRESSERRORS` in `DisassembleAndSkip`, so disasm's ANOMALY/ERROR `printf`s stop writing to the host's stdout, and drop `DISASM_DISASSEMBLE` outside `_DEBUG`. (5) Decide the MinGW `-Werror` policy for disasm (non-MSVC branch never built; no `-Wno-*` counterpart to the `/wd` list). Minimum toolset: the `/wd` list uses IDs from MSVC 14.44 (VS 2022 17.14); older compilers ignore unknown IDs.
- **2026-12-18, format-gate ruling (user):** `mhook/src/mhook.cpp` (1111 `clang-format` violations), `mhook-test-app/src/mhook-test-application.cpp` (178) and `mhook/include/mhook/mhook.h` (61) predate `.clang-format`. They are not reformatted. Instead the gate scripts carry a commented exclusion list for these 3 legacy files (plus `disasm/**`), and each rewrite milestone (0005-0007) removes its file as it lands. The scripts are also scoped to product directories, so the `.claude/`/`.junie/` skill example files are not gated.
- **2026-12-18, 02.0/02 spec erratum:** the task's script templates exclude only `disasm_x86_tables.h`, but the plan, the story README key constraint and 02.0/01's doc text all require excluding all of `disasm/**`. The README wins, so the scripts exclude `disasm/**`.

## Task details

### Story 01.0 - Raise language standard and compiler flags (✅ 2026-12-18)

**Delivered:**
- `target_compile_features(PUBLIC cxx_std_20)` on `mhook` and `mhook-test-app`, never on `disasm`, plus the C2440 `const char*` precursor fix; commit `08503a1`.
- `/W4 /WX` (else `-Wall -Wextra -Werror`) PRIVATE on all three targets, and disasm's commented 12-entry `/wd` list. Behaviour-preserving fixes, each tagged with its warning: in `mhook.cpp`, `_MSC_VER`-guarded push/pop for C4324 at the `disasm.h` include and C4310 in `TrampolineAlloc`, and `UNREFERENCED_PARAMETER` in the x86 branch of `FixupIPRelativeAddressing`. In the test app, `(int)`/`(void*)` printf casts (C4477) and unused `argc`/`argv` (C4100). Commit `ac4edba`.

**Tests / gate:** Clean VS 2022 Debug builds on x64 and Win32: 0 warnings, 0 errors, stable across a fresh build directory. Both C++ targets compile with `LanguageStandard=stdcpp20`. Output parity is 30 runs per architecture: non-`HeapAlloc`/`NtClose` lines are identical to the 0001 baseline in 60/60 runs, and the counts are within the old binary's variance. `/verify-task` PASS (task 02). `/pr-review` APPROVE: feature LGTM, with all edits confirmed bit-identical on x86 and x64. Security PASS, with no code-generation change; follow-ups are recorded above for 0005.

**Reconciliation note:** 01.0/01 *consumed*, with the C2440 precursor fix added (Phase R). 01.0/02's "suppression scoped to the tables file only" is *superseded* for disasm by the user's `/wd` ruling. 01.0/03's "byte-identical output" is read as normalized parity, per 0001's Notes & decisions. The non-MSVC `-Wall -Wextra -Werror` branch is documented but was never built, as the plan expects.

### Story 02.0 - Static analysis and formatting gate alignment (✅ 2026-12-18)

**Delivered:**
- Commit `d2356f2`:
  - `.clang-tidy`: `Checks:` is unchanged, and 533 checks are enabled, including every C++20-relevant `modernize-*` check. Adds `ExcludeHeaderFilterRegex` for disasm headers.
  - `.clang-format-ignore`: `disasm/**` plus explicit depth patterns, because clang-format 19.1's `**` does not cross directory levels (verified).
  - `docs/dev/clang_tooling.md`: new.
- Commit `07b6f12`: `scripts/check_format.{sh,ps1}`, `scripts/check_tidy.{sh,ps1}`, and `.gitattributes` (`*.sh text eol=lf` for future non-Windows CI).
- Commit `7e2eac1`: review hardening of the scripts:
  - no executables resolved from the current directory in the generated `.bat`;
  - vswhere `-requires` the VC tools;
  - an x64 check for the dev-shell shortcut;
  - clang-tidy ≥ 19 and tool-validity checks (exit 2);
  - unquoted git paths.

**Tests / gate:** `check_format.sh`/`.ps1` exit 0 on the tree, because no gated files exist yet; they exit 1 on a misformatted scratch file and 2 on a missing tool. `check_tidy.sh`/`.ps1` exit 0, informational: 868 findings, 651 in `mhook.cpp`, 210 in the test app, 7 in `mhook.h`, 0 from disasm. A control run without the exclusion shows ~955 disasm-header findings. `/verify-task` PASS (task 02). `/pr-review` APPROVE: feature LGTM, security PASS with LOW items, all closed by `7e2eac1`.

**Reconciliation note:**
- 02.0/01 is *consumed*. The tidy invocation uses a Ninja compile DB inside a VS dev environment (`build-tidy/`), because the VS generator emits no `compile_commands.json`.
- 02.0/02's script templates are *superseded*: they exclude `disasm/**` (erratum) and the 3 legacy files (format-gate ruling), select files from product dirs only, and add exit code 2 for a missing or invalid tool.
- 02.0/03's "exit 0 against the current tree" holds because nothing is gated yet. The format gate first checks real code when `disasm-pp` (0004) lands.
- The tidy gate is Windows-only and must run only on trusted refs, as documented for milestone 0008.

### Story 03.0 - Sanitizer-enabled Debug configuration (✅ 2026-12-18)

**Delivered:**
- Commit `f511545`:
  - root `option(MHOOK_ENABLE_ASAN ... OFF)`;
  - per-target `$<$<CONFIG:Debug>:/fsanitize=address>`, guarded by `MHOOK_ENABLE_ASAN AND MSVC`;
  - the test app's Debug link uses `/INCREMENTAL:NO` under ASan, which silences LNK4300;
  - `docs/dev/sanitizers.md`.
- Commit `5903710`: doc fixes from review, covering the CMake ≥ 3.13 note when ON, `CMAKE_BUILD_TYPE=Debug` for Ninja, the edition/host path variance, and safe `PATH` guidance.

**Tests / gate:**
- ASan Debug builds on x64 and Win32 have 0 diagnostics, and the flag is present only in Debug (Release, RelWithDebInfo and MinSizeRel are clean).
- ASan runs exit 0 with no AddressSanitizer reports. With ASan on, the hook sees 13 fewer `HeapAlloc` calls because ASan replaces the CRT allocator; every other line matches the baseline. So there is no memory-safety finding to hand to 0005.
- The default build has no `/fsanitize` and is unaffected.
- The doc's commands were run verbatim.
- `/pr-review` APPROVE: feature LGTM; security PASS, confirming ASan cannot reach non-Debug configurations.

**Reconciliation note:**
- 03.0/01 is *consumed*, plus the test app's `/INCREMENTAL:NO`.
- 03.0/02's draft doc text ("a clean run produces the same console output as the non-ASan build") is *superseded*. It is false for this demo because of the `HeapAlloc` interception, so the doc says what really happens. The doc also adds the ASan runtime-DLL `PATH` requirement the draft omitted.

## Milestone 2 - closing summary

✅ Complete 2026-12-18 on branch `milestone/0002-cxx20-toolchain-baseline` (not merged).
- **What the milestone delivers:**
  - `mhook` and `mhook-test-app` build at C++20; `disasm` stays C permanently.
  - All three targets build at `/W4 /WX` with zero warnings on x64 and Win32.
  - Format and tidy gate scripts are available for milestone 0008's CI.
  - An opt-in ASan Debug configuration is documented.
- **No behaviour change:** output parity with the 0001 baseline holds.
- **Ratified during the run:**
  - disasm `/W4 /WX` plus a `/wd` list (user);
  - format-gate legacy exclusions (user);
  - the C2440 precursor fix;
  - the disasm/** erratum.
- **Also on this branch:** 0001's Win32 parity gate was closed post-merge (`de5c429`).
- **Deferred:** none. Five follow-ups for milestone 0005 are recorded in Notes & decisions.
