# Story 03.0 - Sanitizer-enabled Debug configuration

**Parent milestone:** [plan.md](../plan.md)
**Status:** ✅ Complete
**Depends on:** Story 01.0 (the sanitizer flags are layered on top of the same per-target `CMakeLists.txt` edits that raised the C++20 standard and warning level)

## Scope

This story adds an opt-in CMake option, `MHOOK_ENABLE_ASAN`, that when set turns on MSVC's `/fsanitize=address` for the Debug configuration of all three targets (this is a Windows-only project per `CLAUDE.md`, so MSVC's AddressSanitizer support is the relevant mechanism — MSVC does not ship a separate UndefinedBehaviorSanitizer, so "ASan/UBSan" in the milestone's framing is realized here as MSVC ASan only, documented as such). It documents how to configure and build with the option enabled, and how to interpret its output, in preparation for milestone 0005's mock tests of the hooking engine's thread-suspension retry logic, which is exactly the kind of memory-safety-sensitive code ASan is meant to catch regressions in.

## Tasks

| #  | Document | Status | Blocks |
|----|----------|--------|--------|
| 01 | [Add ASan/UBSan Debug preset](01-add-asan-ubsan-debug-preset.md) | ✅ Complete | 02 |
| 02 | [Document sanitizer usage](02-document-sanitizer-usage.md) | ✅ Complete | 03 |
| 03 | [Tests](03-tests.md) | ✅ Complete | - |

## Key constraints

- `MHOOK_ENABLE_ASAN` defaults to `OFF` — reason: ASan builds are slower and change binary layout slightly, and not every contributor's inner-loop iteration needs it on by default.
- Since this is a Windows/MSVC-only project (per `CLAUDE.md`), "UBSan" is documented as not separately available under MSVC; the option and its documentation are honest about covering ASan only, rather than claiming UBSan parity that MSVC's toolchain doesn't provide.
- The option must apply to the Debug configuration specifically (not Release), since ASan instrumentation is a debugging aid, not a shipping-binary characteristic.
- No source-level change is required by this story — enabling a sanitizer is purely a compile/link flag change; if ASan surfaces a genuine memory-safety finding in the as-is (pre-rewrite) `mhook.cpp`/`disasm` code, that finding is recorded as a note for milestone 0005 (the mhook core engine rewrite) to address, not silently fixed inside this toolchain-only milestone.

## Files or directories created or modified by this story

- `CMakeLists.txt` (root, modified — adds the `option(MHOOK_ENABLE_ASAN ...)` declaration)
- `disasm/CMakeLists.txt`, `mhook/CMakeLists.txt`, `mhook-test-app/CMakeLists.txt` (modified — each conditionally applies `/fsanitize=address` when the option is set)
- `docs/dev/clang_tooling.md` or a new `docs/dev/sanitizers.md` (new or modified — documents the option and how to interpret ASan output)
