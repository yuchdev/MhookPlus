# Format gate: check (never modify) tracked C/C++ product sources against
# .clang-format with `clang-format --dry-run --Werror`.
#
# Usage:   powershell -NoProfile -ExecutionPolicy Bypass -File scripts\check_format.ps1
# Exit:    0  every gated file is clean, or there is nothing to check
#          1  at least one file has a formatting violation
#          2  clang-format could not be found, or $env:CLANG_FORMAT does not run
#
# Tool lookup: $env:CLANG_FORMAT, then clang-format on PATH, then the LLVM
# bundled with the latest Visual Studio (found via vswhere).
#
# Mirrors scripts/check_format.sh; keep the two in sync. See
# docs/dev/clang_tooling.md, "Running the gate scripts".
# Compatible with Windows PowerShell 5.1 and PowerShell 7.
$ErrorActionPreference = 'Stop'

Set-Location (git rev-parse --show-toplevel)

# --- Gated product directories ----------------------------------------------
# Later milestones append theirs here (disasm-pp/ in 0004, test dirs, ...).
$productDirs = @('mhook', 'mhook-test-app')

# --- Exclusions (the only place they live in this script) -------------------
# disasm/: vendored and frozen in its entirety ("wrap, don't rewrite"), never
#   style-checked. Not a product dir today; excluded explicitly so adding it
#   to $productDirs by mistake still cannot gate it.
# Legacy files: predate .clang-format and are not reformatted (format-gate
#   ruling, milestone 0002 status.md). Each is removed from this list by the
#   rewrite milestone that replaces it:
#     mhook/src/mhook.cpp                           -> 0005 (core engine rewrite)
#     mhook/include/mhook/mhook.h                   -> 0006 (public API)
#     mhook-test-app/src/mhook-test-application.cpp -> 0007 (test app)
$excludes = @(
    ':(exclude)disasm/**',
    ':(exclude)mhook/src/mhook.cpp',
    ':(exclude)mhook/include/mhook/mhook.h',
    ':(exclude)mhook-test-app/src/mhook-test-application.cpp'
)

function Find-ClangFormat {
    if ($env:CLANG_FORMAT) { return $env:CLANG_FORMAT }
    $onPath = Get-Command clang-format -ErrorAction SilentlyContinue
    if ($onPath) { return $onPath.Source }
    $vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
    if (Test-Path $vswhere) {
        $vs = & $vswhere -latest -products '*' `
            -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 `
            -property installationPath
        if ($vs) {
            $candidate = Join-Path $vs 'VC\Tools\Llvm\x64\bin\clang-format.exe'
            if (Test-Path $candidate) { return $candidate }
        }
    }
    return $null
}

$clangFormat = Find-ClangFormat
if (-not $clangFormat) {
    [Console]::Error.WriteLine("check_format: clang-format not found (set CLANG_FORMAT, put it on PATH, " +
        "or install the VS 'C++ Clang tools for Windows' component)")
    exit 2
}
# An explicit CLANG_FORMAT (or any lookup result) must actually run.
$clangFormatVersion = $null
try {
    $clangFormatVersion = (& $clangFormat --version 2>$null) -join ' '
    if ($LASTEXITCODE -ne 0) { $clangFormatVersion = $null }
}
catch {
    $clangFormatVersion = $null
}
if (-not $clangFormatVersion) {
    [Console]::Error.WriteLine("check_format: '$clangFormat' is not a working clang-format (check CLANG_FORMAT)")
    exit 2
}

$extensions = @('.c', '.cc', '.cpp', '.cxx', '.h', '.hh', '.hpp', '.hxx', '.inl')
$files = @(git -c core.quotePath=false ls-files -- @productDirs @excludes |
    Where-Object { $extensions -contains [IO.Path]::GetExtension($_).ToLowerInvariant() })

if ($files.Count -eq 0) {
    Write-Output ("check_format: no gated files (product dirs: $($productDirs -join ' '); all current " +
        "sources are legacy-excluded) - nothing to check.")
    exit 0
}

Write-Output "check_format: $clangFormatVersion"
$failed = $false
foreach ($f in $files) {
    # clang-format writes violations to stderr; let them go straight to the
    # console (redirecting native stderr under 'Stop' would throw in PS 5.1).
    & $clangFormat --style=file --dry-run --Werror $f
    if ($LASTEXITCODE -ne 0) {
        [Console]::Error.WriteLine("check_format: FAIL $f")
        $failed = $true
    }
}

if ($failed) {
    [Console]::Error.WriteLine('check_format: formatting violations found (fix with: clang-format --style=file -i <file>).')
    exit 1
}
Write-Output "check_format: $($files.Count) file(s) clean."
exit 0
