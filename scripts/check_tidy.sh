#!/usr/bin/env bash
# Tidy gate (INFORMATIONAL): run clang-tidy over tracked C/C++ product sources
# using a Ninja compile database in build-tidy/. Never modifies sources (no
# --fix). Windows-only: needs MSVC (cl.exe) and Ninja.
#
# Usage:   scripts/check_tidy.sh            (from anywhere inside the repo)
# Exit:    0  clang-tidy ran; findings are reported but do NOT fail the gate
#          1  tooling failure (configure failed, build-tidy/ made by another
#             generator, compile errors, clang-tidy crash)
#          2  a required tool (clang-tidy >= 19, CMake, Visual Studio with the
#             x64 C++ tools) could not be found, or $CLANG_TIDY does not run
#
# Why informational: story 02.0 task 03 only requires the tidy gate to run
# without a tooling error. The pre-rewrite sources produce hundreds of findings
# (about 650 in mhook.cpp alone), which the rewrite milestones (0005-0007)
# resolve as each file converts. Milestone 0008 decides when findings start
# failing the gate.
#
# Legacy files: unlike the format gate, the tidy gate does NOT exclude the
# three legacy files. They are today's only C++ sources, so excluding them
# would leave nothing to analyse, and an informational run cannot block on
# them. disasm/ is excluded here (never passed as a main file) and in
# .clang-tidy (ExcludeHeaderFilterRegex, for its headers).
#
# Compile database: the Visual Studio generator does not emit one, so this
# configures build-tidy/ with Ninja inside an x64 VS developer environment
# (vcvars64.bat) unless the current shell already is one (VSCMD_ARG_TGT_ARCH
# or Platform is x64, and cl.exe and ninja are on PATH). CMake configure
# executes repo code, so run this only on trusted checkouts.
#
# Tool lookup: $CLANG_TIDY, then clang-tidy on PATH, then the LLVM bundled with
# the latest Visual Studio (found via vswhere). clang-tidy must be >= 19
# (.clang-tidy uses ExcludeHeaderFilterRegex).
#
# Mirrors scripts/check_tidy.ps1; keep the two in sync. See
# docs/dev/clang_tooling.md, "Running the gate scripts".
set -euo pipefail

cd "$(git rev-parse --show-toplevel)"

# --- Analysed product directories -------------------------------------------
# Later milestones append theirs here (disasm-pp/ in 0004, test dirs, ...).
product_dirs=(mhook mhook-test-app)

# --- Exclusions (the only place they live in this script) -------------------
# disasm/: vendored and frozen in its entirety; never analysed.
excludes=(
    ':(exclude)disasm/**'
)

build_dir=build-tidy
report="$build_dir/clang-tidy-report.txt"
vswhere="/c/Program Files (x86)/Microsoft Visual Studio/Installer/vswhere.exe"
min_tidy_major=19

# Latest VS install that has the x64 C++ toolset, as a POSIX path.
vs_install_dir() {
    [[ -x "$vswhere" ]] || return 1
    local vs
    vs=$("$vswhere" -latest -products '*' \
        -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 \
        -property installationPath | tr -d '\r')
    [[ -n "$vs" ]] || return 1
    cygpath -u "$vs" 2>/dev/null || echo "$vs"
}

find_clang_tidy() {
    if [[ -n "${CLANG_TIDY:-}" ]]; then
        echo "$CLANG_TIDY"
        return 0
    fi
    if command -v clang-tidy >/dev/null 2>&1; then
        command -v clang-tidy
        return 0
    fi
    local vs candidate
    vs=$(vs_install_dir) || return 1
    candidate="$vs/VC/Tools/Llvm/x64/bin/clang-tidy.exe"
    [[ -x "$candidate" ]] || return 1
    echo "$candidate"
}

# CMake on PATH, else the copy bundled with Visual Studio. Always an absolute
# path, so the generated .bat never resolves it from the current directory.
find_cmake() {
    if command -v cmake >/dev/null 2>&1; then
        command -v cmake
        return 0
    fi
    local vs candidate
    vs=$(vs_install_dir) || return 1
    candidate="$vs/Common7/IDE/CommonExtensions/Microsoft/CMake/CMake/bin/cmake.exe"
    [[ -x "$candidate" ]] || return 1
    echo "$candidate"
}

if ! clang_tidy=$(find_clang_tidy); then
    echo "check_tidy: clang-tidy not found (set CLANG_TIDY, put it on PATH," \
        "or install the VS 'C++ Clang tools for Windows' component)" >&2
    exit 2
fi
if ! tidy_version=$("$clang_tidy" --version 2>/dev/null | tr -d '\r'); then
    echo "check_tidy: '$clang_tidy' is not a working clang-tidy (check CLANG_TIDY)" >&2
    exit 2
fi
tidy_major=$(sed -nE 's/.*version ([0-9]+)\..*/\1/p' <<<"$tidy_version" | head -n 1)
if [[ -z "$tidy_major" || "$tidy_major" -lt $min_tidy_major ]]; then
    echo "check_tidy: clang-tidy ${tidy_major:-of unknown version} found at '$clang_tidy';" \
        ">= $min_tidy_major is required (.clang-tidy uses ExcludeHeaderFilterRegex)" >&2
    exit 2
fi

files=()
while IFS= read -r f; do
    case "$f" in
        *.c | *.cc | *.cpp | *.cxx) files+=("$f") ;;
    esac
done < <(git -c core.quotePath=false ls-files -- "${product_dirs[@]}" "${excludes[@]}")

if [[ ${#files[@]} -eq 0 ]]; then
    echo "check_tidy: no source files in product dirs (${product_dirs[*]}) - nothing to analyse."
    exit 0
fi

# --- Configure the compile database ------------------------------------------
# A build-tidy/ left over from another generator cannot be switched to Ninja;
# tell the user instead of deleting it.
cache="$build_dir/CMakeCache.txt"
if [[ -f "$cache" ]]; then
    generator=$(sed -n 's/^CMAKE_GENERATOR:INTERNAL=//p' "$cache" | tr -d '\r')
    if [[ "$generator" != "Ninja" ]]; then
        echo "check_tidy: $build_dir/ was configured with generator '${generator:-unknown}', not Ninja;" \
            "delete $build_dir/ and re-run" >&2
        exit 1
    fi
fi

if ! cmake_exe=$(find_cmake); then
    echo "check_tidy: cmake not found on PATH or in Visual Studio" >&2
    exit 2
fi

# -Wno-deprecated hides CMake's "Compatibility with CMake < 3.10" notice about
# the root cmake_minimum_required(3.4); it only affects configure output.
cmake_args=(-S . -B "$build_dir" -G Ninja -DCMAKE_BUILD_TYPE=Debug
    -DCMAKE_EXPORT_COMPILE_COMMANDS=ON -DCMAKE_POLICY_VERSION_MINIMUM=3.5 -Wno-deprecated)

echo "check_tidy: configuring $build_dir (Ninja compile database)..."
if [[ "${VSCMD_ARG_TGT_ARCH:-}" == "x64" || "${Platform:-}" == "x64" ]] \
    && command -v cl.exe >/dev/null 2>&1 && command -v ninja >/dev/null 2>&1; then
    # Already inside an x64 developer environment.
    MSYS2_ARG_CONV_EXCL='*' "$cmake_exe" "${cmake_args[@]}" >/dev/null || {
        echo "check_tidy: CMake configure failed" >&2
        exit 1
    }
else
    if ! vs=$(vs_install_dir); then
        echo "check_tidy: no x64 developer shell, and no Visual Studio with the x64 C++ tools" \
            "found via vswhere" >&2
        exit 2
    fi
    if [[ ! -f "$vs/VC/Auxiliary/Build/vcvars64.bat" ]]; then
        echo "check_tidy: vcvars64.bat not found under '$vs/VC/Auxiliary/Build';" \
            "install the VS 'MSVC x64/x86 build tools' component" >&2
        exit 2
    fi
    vcvars="$(cygpath -w "$vs/VC/Auxiliary/Build/vcvars64.bat")"
    # A throwaway .bat avoids cmd.exe quoting and MSYS path conversion.
    # NoDefaultCurrentDirectoryInExePath stops cmd.exe from resolving bare
    # command names from the current directory (the repo root), and cmake is
    # called by its absolute path.
    tmp_dir=$(mktemp -d)
    trap 'rm -rf "$tmp_dir"' EXIT
    {
        echo '@echo off'
        echo 'set NoDefaultCurrentDirectoryInExePath=1'
        echo "call \"$vcvars\" >nul 2>&1 || exit /b 1"
        echo "cd /d \"$(cygpath -w "$PWD")\" || exit /b 1"
        echo "\"$(cygpath -w "$cmake_exe")\" ${cmake_args[*]} >nul"
    } >"$tmp_dir/configure.bat"
    if ! cmd.exe //c "$(cygpath -w "$tmp_dir/configure.bat")"; then
        echo "check_tidy: CMake configure in the VS developer environment failed" >&2
        exit 1
    fi
fi
if [[ ! -f "$build_dir/compile_commands.json" ]]; then
    echo "check_tidy: $build_dir/compile_commands.json was not generated" >&2
    exit 1
fi

# --- Run clang-tidy ------------------------------------------------------------
# Header filter: our product dirs only; .clang-tidy's ExcludeHeaderFilterRegex
# additionally drops disasm/ headers.
header_filter="(^|[/\\\\])($(IFS='|'; echo "${product_dirs[*]}"))[/\\\\]"

echo "check_tidy: $(grep -m1 -i version <<<"$tidy_version" | sed 's/^ *//')"
echo "check_tidy: analysing ${#files[@]} file(s): ${files[*]}"
tidy_status=0
"$clang_tidy" -p "$build_dir" --header-filter="$header_filter" "${files[@]}" >"$report" 2>&1 || tidy_status=$?

findings=$(grep -cE ': (warning|error): ' "$report" || true)
echo "check_tidy: $findings finding(s); full output in $report"
grep -E ': (warning|error): ' "$report" | sed -E 's/:[0-9]+:[0-9]+: .*//' | sort | uniq -c || true

if [[ $tidy_status -ne 0 ]]; then
    echo "check_tidy: clang-tidy exited with $tidy_status (tooling failure or compile errors; see $report)" >&2
    exit 1
fi
echo "check_tidy: done (informational gate: findings do not fail the run)."
exit 0
