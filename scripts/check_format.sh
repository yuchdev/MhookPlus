#!/usr/bin/env bash
# Format gate: check (never modify) tracked C/C++ product sources against
# .clang-format with `clang-format --dry-run --Werror`.
#
# Usage:   scripts/check_format.sh            (from anywhere inside the repo)
# Exit:    0  every gated file is clean, or there is nothing to check
#          1  at least one file has a formatting violation
#          2  clang-format could not be found, or $CLANG_FORMAT does not run
#
# Tool lookup: $CLANG_FORMAT, then clang-format on PATH, then the LLVM bundled
# with the latest Visual Studio (found via vswhere).
#
# Mirrors scripts/check_format.ps1; keep the two in sync. See
# docs/dev/clang_tooling.md, "Running the gate scripts".
set -euo pipefail

cd "$(git rev-parse --show-toplevel)"

# --- Gated product directories ----------------------------------------------
# Later milestones append theirs here (disasm-pp/ in 0004, test dirs, ...).
product_dirs=(mhook mhook-test-app)

# --- Exclusions (the only place they live in this script) -------------------
# disasm/: vendored and frozen in its entirety ("wrap, don't rewrite"), never
#   style-checked. Not a product dir today; excluded explicitly so adding it
#   to product_dirs by mistake still cannot gate it.
# Legacy files: predate .clang-format and are not reformatted (format-gate
#   ruling, milestone 0002 status.md). Each is removed from this list by the
#   rewrite milestone that replaces it:
#     mhook/src/mhook.cpp                           -> 0005 (core engine rewrite)
#     mhook/include/mhook/mhook.h                   -> 0006 (public API)
#     mhook-test-app/src/mhook-test-application.cpp -> 0007 (test app)
excludes=(
    ':(exclude)disasm/**'
    ':(exclude)mhook/src/mhook.cpp'
    ':(exclude)mhook/include/mhook/mhook.h'
    ':(exclude)mhook-test-app/src/mhook-test-application.cpp'
)

find_clang_format() {
    if [[ -n "${CLANG_FORMAT:-}" ]]; then
        echo "$CLANG_FORMAT"
        return 0
    fi
    if command -v clang-format >/dev/null 2>&1; then
        command -v clang-format
        return 0
    fi
    local vswhere="/c/Program Files (x86)/Microsoft Visual Studio/Installer/vswhere.exe"
    if [[ -x "$vswhere" ]]; then
        local vs candidate
        vs=$("$vswhere" -latest -products '*' \
            -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 \
            -property installationPath | tr -d '\r')
        candidate="$(cygpath -u "$vs" 2>/dev/null || echo "$vs")/VC/Tools/Llvm/x64/bin/clang-format.exe"
        if [[ -n "$vs" && -x "$candidate" ]]; then
            echo "$candidate"
            return 0
        fi
    fi
    return 1
}

if ! clang_format=$(find_clang_format); then
    echo "check_format: clang-format not found (set CLANG_FORMAT, put it on PATH," \
        "or install the VS 'C++ Clang tools for Windows' component)" >&2
    exit 2
fi
# An explicit CLANG_FORMAT (or any lookup result) must actually run.
if ! clang_format_version=$("$clang_format" --version 2>/dev/null | tr -d '\r'); then
    echo "check_format: '$clang_format' is not a working clang-format (check CLANG_FORMAT)" >&2
    exit 2
fi

files=()
while IFS= read -r f; do
    case "$f" in
        *.c | *.cc | *.cpp | *.cxx | *.h | *.hh | *.hpp | *.hxx | *.inl) files+=("$f") ;;
    esac
done < <(git -c core.quotePath=false ls-files -- "${product_dirs[@]}" "${excludes[@]}")

if [[ ${#files[@]} -eq 0 ]]; then
    echo "check_format: no gated files (product dirs: ${product_dirs[*]}; all current" \
        "sources are legacy-excluded) - nothing to check."
    exit 0
fi

echo "check_format: $clang_format_version"
status=0
for f in "${files[@]}"; do
    if ! "$clang_format" --style=file --dry-run --Werror "$f"; then
        echo "check_format: FAIL $f" >&2
        status=1
    fi
done

if [[ $status -eq 0 ]]; then
    echo "check_format: ${#files[@]} file(s) clean."
else
    echo "check_format: formatting violations found (fix with: clang-format --style=file -i <file>)." >&2
fi
exit $status
