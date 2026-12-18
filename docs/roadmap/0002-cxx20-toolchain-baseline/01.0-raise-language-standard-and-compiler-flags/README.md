# Story 01.0 - Raise language standard and compiler flags

**Parent milestone:** [plan.md](../plan.md)
**Status:** ✅ Complete
**Depends on:** [docs/roadmap/0001-repository-restructuring/plan.md](/docs/roadmap/0001-repository-restructuring/plan.md) (needs the root-level `disasm/`, `mhook/`, `mhook-test-app/` `CMakeLists.txt` files already in place to edit)

## Scope

This story sets `target_compile_features(<target> PUBLIC cxx_std_20)` (preferred over a blanket root-level `CMAKE_CXX_STANDARD 20`) per target in `mhook/CMakeLists.txt` and `mhook-test-app/CMakeLists.txt` — the two C++ targets — and configures `/W4 /WX` on MSVC (documented equivalent `-Wall -Wextra -Werror` for clang/MinGW) for all three targets (`disasm`, `mhook`, `mhook-test-app`). The per-target approach is deliberate: `disasm`'s `.c` files are permanently excluded from the C++20 standard requirement — `disasm` is a pure-C vendored library and stays that way forever; it never converts to `.cpp`. Any C++20 needs around disassembly are met entirely by the new `disasm-pp` target (added in milestone 0004), which gets `cxx_std_20` directly in its own `CMakeLists.txt` when it is created. `cxx_std_20` only affects how CMake compiles C++ translation units, leaving plain C compilation untouched, so applying it to `mhook`/`mhook-test-app` alone and never to `disasm` is both correct and permanent.

## Tasks

| #  | Document | Status | Blocks |
|----|----------|--------|--------|
| 01 | [Raise C++ standard in CMake](01-raise-cxx-standard-in-cmake.md) | ✅ Complete | 02 |
| 02 | [Configure warning level and /WX](02-configure-warning-level-and-werror.md) | ✅ Complete | 03 |
| 03 | [Tests](03-tests.md) | ✅ Complete | - |

## Key constraints

- Prefer per-target `target_compile_features(... cxx_std_20)` over root-level `CMAKE_CXX_STANDARD` / `CMAKE_CXX_STANDARD_REQUIRED` — reason: keeps `disasm`'s `.c` files unaffected, since `cxx_std_20` is a C++-only compile feature and has no effect on files compiled as C. `disasm` is permanently excluded from this requirement, not deferred: it is a pure-C vendored library and will never need the C++20 feature flag, since all C++20 disassembly idioms live in the new `disasm-pp` target instead (milestone 0004).
- `/WX` (MSVC) or `-Werror` (clang/MinGW) must not be enabled until the prior task (raising the standard) is confirmed to introduce zero new warnings on its own — sequencing `01` before `02` isolates which change caused which warning, if any appear.
- Any warning surfaced by `/W4` that requires a source change to silence must be the minimal fix that preserves existing behavior exactly — no opportunistic refactor during this milestone.

## Files or directories created or modified by this story

- `disasm/CMakeLists.txt` (modified — adds warning flags only; never gets `target_compile_features(... cxx_std_20)`)
- `mhook/CMakeLists.txt` (modified — adds `target_compile_features(... cxx_std_20)` and warning flags)
- `mhook-test-app/CMakeLists.txt` (modified — same as `mhook/CMakeLists.txt`)
- Any individual `.c`/`.cpp` file that needs a minimal fix to compile warning-free at `/W4 /WX` (expected to be zero or very few; enumerated concretely once task 02's build surfaces them)
