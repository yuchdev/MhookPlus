# Story 02.0 - Static analysis and formatting gate alignment

**Parent milestone:** [plan.md](../plan.md)
**Status:** ✅ Complete
**Depends on:** Story 01.0 (needs C++20 already set so `clang-tidy`'s C++20-aware checks run against a tree that actually compiles at that standard)

## Scope

The repo already has `.clang-format` and `.clang-tidy` at root (confirmed present). This story updates `.clang-tidy`'s enabled check set to turn on C++20-aware rules relevant to the upcoming rewrite (`modernize-*` rules that assume C++20 availability, `cppcoreguidelines-*` rules already broadly enabled via the existing `Checks: "*,..."` wildcard), verifies both configs apply cleanly against the restructured-but-not-yet-rewritten tree from milestone 0001, and adds `scripts/check_format.sh` (and a `.ps1` equivalent, since this is a Windows-only project) plus documentation of the `clang-tidy` invocation. The entire `disasm/` library — every file under `disasm/src/` and `disasm/include/disasm/`, not just the `disasm_x86_tables.h` data tables — is excluded from both the `clang-format` and `clang-tidy` gates: `disasm` is vendored and frozen in its entirety (per the project's "wrap, don't rewrite" architecture — see milestone 0004), so none of its logic files are ever subject to a style or tidy pass. The new `disasm-pp` target (milestone 0004), being genuinely new C++20 code written for this project, is NOT excluded — it gets full formatting/tidy treatment like `mhook` and `mhook-test-app`.

## Tasks

| #  | Document | Status | Blocks |
|----|----------|--------|--------|
| 01 | [Update clang-format and clang-tidy for C++20](01-update-clang-format-clang-tidy-for-cxx20.md) | ✅ Complete | 02 |
| 02 | [Add format and tidy check scripts](02-add-format-and-tidy-check-scripts.md) | ✅ Complete | 03 |
| 03 | [Tests](03-tests.md) | ✅ Complete | - |

## Key constraints

- `.clang-tidy`'s existing `Checks: "*,..."` wildcard already enables most `cppcoreguidelines-*` and `modernize-*` checks; this story's job is to confirm the C++20-specific ones (e.g. checks that recognize concepts, ranges, or `<=>`) are not among the currently-excluded entries, and to add any missing C++20-aware check explicitly if the wildcard doesn't already cover it — not to rewrite the check list from scratch.
- All of `disasm/` (every file under `disasm/src/` and `disasm/include/disasm/`, including but not limited to `disasm_x86_tables.h`) must be excluded from both the format and tidy gates — the whole library is vendored/frozen per the project's "wrap, don't rewrite" architecture, and reformatting or "fixing" any of it would make future diffs against the upstream disassembler unreviewable. This is a path-level exclusion (e.g. a `disasm/**` glob), not a single-file exception.
- `scripts/check_format.sh` and its `.ps1` equivalent must exit non-zero on any formatting violation (so they are usable as a gate, including by milestone 0008's future CI), matching the pattern already established by the repo's existing `scripts/check_doc_links.py`.
- This story only applies the configs against the milestone-0001 tree (moved, not yet C++20-idiomatic) — it does not and cannot yet validate against code that uses C++20 features, since none exists until milestone 0004 onward.

## Files or directories created or modified by this story

- `.clang-tidy` (modified — C++20-aware check confirmation/additions)
- `.clang-format` (modified only if a C++20-specific formatting option needs enabling; otherwise confirmed as-is)
- `scripts/check_format.sh` (new)
- `scripts/check_format.ps1` (new)
- `docs/dev/clang_tooling.md` (new — `.clang-tidy`'s own header comment already references this path as where every check/option/setting is explained, but the file does not exist in the repo today; this story creates it, alongside the existing `docs/dev/cpp_coding_standard.md`)
