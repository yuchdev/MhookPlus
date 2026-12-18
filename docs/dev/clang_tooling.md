# Clang tooling

This project enforces style with `.clang-format` and static analysis with
`.clang-tidy`. Both files live at the repo root. A third file,
`.clang-format-ignore`, keeps clang-format away from vendored code.

## Where the tools are

`clang-format` and `clang-tidy` are **not on `PATH`** on the reference
Windows machine. Use the LLVM 19.1.5 copy bundled with Visual Studio 2022
(the "C++ Clang tools for Windows" component):

```
C:\Program Files\Microsoft Visual Studio\2022\Community\VC\Tools\Llvm\x64\bin\clang-format.exe
C:\Program Files\Microsoft Visual Studio\2022\Community\VC\Tools\Llvm\x64\bin\clang-tidy.exe
```

Other editions (Professional, Enterprise, BuildTools) use the same relative
path under their install root. `vswhere.exe -latest -products '*' -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath`
(in `C:\Program Files (x86)\Microsoft Visual Studio\Installer\`) prints that
root. Running `vcvars64.bat` does **not** put this `Llvm\x64\bin` directory on
`PATH`, so call the tools by full path or add the directory yourself.

## clang-tidy

### Generating a compile database

clang-tidy needs a `compile_commands.json`. The Visual Studio generator does
not write one, so configure a separate build directory with **Ninja** from a
**VS developer environment**. Ninja ships with VS, and `vcvars64.bat` puts both
`cl.exe` and `ninja.exe` on `PATH`. Run this from `cmd.exe` at the repo root:

```bat
call "C:\Program Files\Microsoft Visual Studio\2022\Community\VC\Auxiliary\Build\vcvars64.bat"
cmake -S . -B build-tidy -G Ninja -DCMAKE_BUILD_TYPE=Debug -DCMAKE_EXPORT_COMPILE_COMMANDS=ON -DCMAKE_POLICY_VERSION_MINIMUM=3.5
"C:\Program Files\Microsoft Visual Studio\2022\Community\VC\Tools\Llvm\x64\bin\clang-tidy.exe" -p build-tidy mhook/src/mhook.cpp
```

Notes:

- `-DCMAKE_POLICY_VERSION_MINIMUM=3.5` is required with CMake 4.x, because the
  root `CMakeLists.txt` still declares `cmake_minimum_required(VERSION 3.4)`.
- Only the configure step is needed: clang-tidy reads the database and does
  not need built objects.
- `build-tidy/` matches the gitignored `/build-*/` pattern.
- From Git Bash, put the three lines in a `.bat` file and run it with
  `cmd //c script.bat`. Passing them inline exposes MSVC-style `/flags` to
  MSYS path conversion.
- In `cmd.exe`, `^` is the escape character. Quote any regex argument that
  contains it, for example `"--exclude-header-filter=^$"`.

### Header diagnostics

`.clang-tidy` does not set `HeaderFilterRegex`, so by default clang-tidy
reports only the main file. To also see diagnostics from project headers
(for example `mhook/include/mhook/mhook.h`), add `--header-filter=.*`:

```bat
clang-tidy.exe -p build-tidy --header-filter=.* mhook/src/mhook.cpp
```

Even with that filter, `ExcludeHeaderFilterRegex: '.*disasm[/\\].*'` keeps
diagnostics from vendored `disasm/` headers out of the output. `mhook.cpp`
includes `<disasm/disasm.h>`. Without the exclusion, a `--header-filter=.*`
run reports about 950 findings from `disasm.h`, `disasm_x86.h` and `misc.h`.
With it, there are none. The regex accepts both `/` and `\`, because clang-tidy
sees mixed separators on Windows. It does not match `disasm-pp/`.

`ExcludeHeaderFilterRegex` needs clang-tidy 19 or newer.

### What the `Checks:` line enables

`Checks:` starts from `*`, which enables every check, then removes a short
list. With clang-tidy 19.1.5, the result is **533 enabled checks**:

```
clang-tidy.exe --list-checks --config-file=.clang-tidy
```

That count includes 39 of the 41 `modernize-*` checks and all 40
`cppcoreguidelines-*` checks. The C++20-relevant modernizations the rewrite
milestones (0004-0007) rely on are all enabled. These include
`modernize-use-nullptr`, `modernize-use-override`,
`modernize-concat-nested-namespaces`, `modernize-use-constraints`,
`modernize-use-designated-initializers`, `modernize-use-starts-ends-with`,
`modernize-use-std-numbers`, `modernize-use-ranges`, `modernize-use-std-format`,
`modernize-use-std-print`, `modernize-avoid-c-arrays`, `modernize-use-using`
and `modernize-use-nodiscard`. None of the exclusions below is a C++-standard
limitation, so the move to C++20 does not justify re-enabling any of them.

### Exclusions

Some exclusions have an inline rationale comment at the top of `.clang-tidy`.
This section restates those comments. Exclusions marked *(no inline comment)*
have no rationale in the config file. For them, the reason given here is the
conventional one.

| Exclusion | Why |
|---|---|
| `-google-readability-todo` | *(no inline comment)* Requires `TODO(username)` attribution. The project does not use that convention. |
| `-altera-*` | *(no inline comment)* Intel FPGA / OpenCL performance checks. They do not apply to a Windows hooking library. |
| `-fuchsia-*` | *(no inline comment)* Fuchsia OS house rules, such as no default arguments and no overloaded operators. They conflict with ordinary C++ style. |
| `fuchsia-multiple-inheritance` (re-enabled) | *(no inline comment)* The one Fuchsia rule kept on purpose: it flags multiple inheritance from non-pure-interface bases. |
| `-llvm-header-guard` | *(no inline comment)* Enforces LLVM's path-derived guard macro names. They do not match this repo's layout. |
| `-llvm-include-order` | *(no inline comment)* Include order is set by `.clang-format`'s `IncludeCategories` (coding standard, "Header Files"), not by LLVM's order. |
| `-llvmlibc-*` | *(no inline comment)* LLVM-libc implementation rules (for example, everything in `__llvm_libc`). They do not apply here. |
| `-misc-non-private-member-variables-in-classes` | Its options do not do anything useful. Plain public data members in structs are allowed. |
| `-modernize-use-trailing-return-type` | The coding standard prefers leading return types. It allows trailing ones only where the leading form is hard to read. |
| `-google-build-using-namespace` | Using-directives are allowed in `.cpp` files and at function scope. Namespace-scope `using` in headers is still caught by `google-global-names-in-headers`. |
| `-llvm-prefer-static-over-anonymous-namespace` | The coding standard allows an unnamed namespace, or `static`, for internal linkage. |
| `-modernize-pass-by-value` | `const&` constructor parameters copied into members are kept. Switching them to by-value plus `std::move` is not required. |
| `-bugprone-easily-swappable-parameters` | Adjacent parameters of similar type, such as two `std::string` or two `int` values, are common and legitimate in this API. |
| `-readability-trailing-comma` | Only recent clang-tidy builds, such as CLion's bundled one, have this check. A trailing comma after the last enumerator or initializer is optional. |

### Other settings

- `WarningsAsErrors: ''`: tidy findings are warnings, not errors. Whether a
  gate fails on tidy findings is decided by the gate scripts (story 02.0, task
  02), not by this config.
- `ExtraArgs: -Wmissing-prototypes`: catches an unqualified free-function
  definition in a `.cpp` file that has `using namespace X;`. That definition
  silently creates a new global function instead of defining `X::f`.
- `CheckOptions`: strictness options for individual checks. They include the
  naming scheme from `docs/dev/cpp_coding_standard.md` ("Naming") and the
  literal-suffix style. Each option has an inline comment in `.clang-tidy`.

### Inherited references that do not exist here

`.clang-tidy`'s header comment was inherited from another project and
mentions infrastructure that **does not exist in this repo**:

- a CTest named `docs__07_clang_tooling_doc_matches_configs` (there is no
  CTest suite);
- a `urlshortener-*` check plugin in `tools/clang_tidy_plugin/`, loaded by
  `tools/clang_tidy.sh` (neither `tools/` nor the plugin exists, so those
  checks are simply absent).

The comments are left unchanged. Keeping this document and the configs in sync
is a manual review duty until such a check exists. Trim these stale references
the next time `.clang-tidy` is touched.

## clang-format

```bat
clang-format.exe --style=file -i <file>
clang-format.exe --style=file --dry-run <file>
```

`--dry-run` (or `-n`) reports violations without changing the file.
`Standard: Auto` lets clang-format detect C++20 syntax from the code itself,
so no C++20-specific option is set. The style is derived from Chromium. See
`.clang-format` for the full option list.

### Legacy files excluded from the format gate

Three files were written before `.clang-format` existed and are **not
reformatted**. The counts below are clang-format 19.1.5 violations:

| File | Violations | Removed from the exclusion list by |
|---|---|---|
| `mhook/src/mhook.cpp` | 1111 | 0005 (mhook core engine rewrite) |
| `mhook/include/mhook/mhook.h` | 61 | 0006 (mhook public API) |
| `mhook-test-app/src/mhook-test-application.cpp` | 178 | 0007 (test app modernization) |

This exclusion lives **only** in the format gate scripts (story 02.0, task 02).
It is deliberately not in `.clang-format-ignore`, so `clang-format -i` in an
editor still works on these files. As each rewrite milestone lands, it removes
its file from the scripts' list. Today these three files are the only
non-vendored C++ product sources, so the format gate currently has no files
to check.

## Vendored `disasm/` exclusion

All of `disasm/` is vendored and frozen in its entirety. This covers every file
under `disasm/src/` and `disasm/include/disasm/`, not just the
`disasm_x86_tables.h` data tables. Under the project's "wrap, don't rewrite"
architecture (milestone 0004), no style or tidy pass may change or flag it. It
is excluded from both tools:

- **clang-format**: `.clang-format-ignore` at the repo root (clang-format 18
  or newer) lists `disasm/**`, plus explicit depth patterns `disasm/*` through
  `disasm/*/*/*/*`. clang-format 19.1's `**` does not cross directory levels,
  so `disasm/**` alone does not match `disasm/src/cpu.c`. The depth patterns
  cover the tree. With them, `clang-format --dry-run` on any `disasm/` file
  prints nothing, whether you pass a relative or an absolute path.
- **clang-tidy**: `ExcludeHeaderFilterRegex` (see "Header diagnostics" above)
  hides diagnostics from disasm headers that are pulled in by our code. The gate
  scripts never pass `disasm/` files to clang-tidy as main files: they only
  analyse the product directories and also carry a `:(exclude)disasm/**`
  pathspec.

`disasm-pp` (new, genuinely our own C++20 code, introduced in milestone 0004)
is **not** excluded. It gets full formatting and tidy treatment, like `mhook`
and `mhook-test-app`. None of the patterns above match `disasm-pp/`.

## Running the gate scripts

Four check-only scripts in `scripts/` wrap the commands above. Each `.sh` has
a `.ps1` twin with the same file selection, exclusions and exit codes. Run them
from anywhere inside the repo, because they `cd` to the repo root first.

```bash
scripts/check_format.sh
scripts/check_tidy.sh
```

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\check_format.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\check_tidy.ps1
```

Neither script ever modifies a source file. The format gate uses `--dry-run`,
and the tidy gate never passes `--fix`.

### File selection

Both gates take files from `git ls-files`, limited to the product directories.
That list is one variable at the top of each script (`product_dirs` /
`$productDirs`, currently `mhook` and `mhook-test-app`). Later milestones
append their directories there, such as `disasm-pp` in 0004. Each script keeps
all of its exclusions in one `excludes` / `$excludes` list of git
`:(exclude)` pathspecs:

| Exclusion | Format gate | Tidy gate |
|---|---|---|
| `disasm/**` (vendored, frozen) | yes | yes |
| The 3 legacy files (see above) | yes | **no** |

Untracked files are not checked. A new file is gated once it is added, or
marked with `git add -N`.

### Tool lookup

Each script finds its tool in this order:

1. the `CLANG_FORMAT` / `CLANG_TIDY` environment variable;
2. `clang-format` / `clang-tidy` on `PATH`;
3. the LLVM bundled with the latest Visual Studio that has the x64 C++ tools,
   located via `vswhere -latest -products '*' -requires
   Microsoft.VisualStudio.Component.VC.Tools.x86.x64`.

On the reference machine, step 3 applies, so no `PATH` change is needed.
Whatever is found must actually run (`--version`). An invalid
`CLANG_FORMAT` / `CLANG_TIDY` exits 2, the same as a missing tool. The tidy
gate also requires clang-tidy 19 or newer, because `.clang-tidy` uses
`ExcludeHeaderFilterRegex`. An older version exits 2.

### `check_format.sh` / `check_format.ps1` (failing gate)

These scripts run `clang-format --style=file --dry-run --Werror` on every
selected `.c`/`.cc`/`.cpp`/`.cxx`/`.h`/`.hh`/`.hpp`/`.hxx`/`.inl` file.

| Exit | Meaning |
|---|---|
| 0 | All selected files are clean, or there is nothing to check. |
| 1 | At least one file has a formatting violation. Each failing file is printed as `FAIL`. |
| 2 | clang-format was not found, or `CLANG_FORMAT` does not run. |

The selection is currently **empty**, because the only product sources are the
three legacy files. The scripts then print `no gated files ... nothing to check`
and exit 0. This is expected until the first post-rewrite file lands.

### `check_tidy.sh` / `check_tidy.ps1` (informational gate)

The tidy gate is **Windows-only**, because it needs MSVC (`cl.exe`) and Ninja.
CI (milestone 0008) therefore needs a Windows runner for it. CMake configure
executes code from the repository, so CI must run this gate only on trusted
refs, not on untrusted pull-request code.

These scripts do the following:

1. Configure `build-tidy/` with Ninja to get `compile_commands.json`, using the
   command from "Generating a compile database".
   - If the current shell is already an x64 developer shell, configure runs
     there directly. That means `VSCMD_ARG_TGT_ARCH` or `Platform` is `x64`,
     and `cl.exe` and `ninja` are on `PATH`.
   - Otherwise it runs in a temporary `.bat` that calls `vcvars64.bat`, found
     via `vswhere`. The script exits 2 if that file is missing. The `.bat` sets
     `NoDefaultCurrentDirectoryInExePath=1` and calls CMake by its absolute
     path, so nothing is resolved from the repo-root working directory.
   - If `build-tidy/` was already configured with a different generator, the
     script prints a hint to delete `build-tidy/` and exits 1. It never
     deletes the directory itself.
   - Only configure runs; nothing is built.
2. Run clang-tidy on every selected `.c`/`.cc`/`.cpp`/`.cxx` file. A
   `--header-filter` also covers headers in the product directories, such as
   `mhook.h`, while `.clang-tidy`'s `ExcludeHeaderFilterRegex` still drops
   `disasm/` headers.
3. Write the full output to `build-tidy/clang-tidy-report.txt` and print the
   total finding count plus a count per file.

| Exit | Meaning |
|---|---|
| 0 | clang-tidy ran. Findings are reported but **do not fail** the run. |
| 1 | Tooling failure: configure failed, `build-tidy/` uses a non-Ninja generator, no compile database was generated, clang-tidy crashed, or there were compile errors. |
| 2 | A required tool is missing: clang-tidy 19 or newer, CMake, Visual Studio with the x64 C++ tools, or `vcvars64.bat`. Also returned when `CLANG_TIDY` does not run. |

**Why informational, and why the legacy files are included.** Story 02.0 only
requires the tidy gate to run without a tooling error. The three legacy files
are today's only C++ sources. Excluding them, as the format gate does, would
leave nothing to analyse and the gate would prove nothing. So the tidy gate
analyses them, and the findings are expected pre-rewrite noise, not a blocker.
On the milestone-0001 tree, with clang-tidy 19.1.5, there are 868 findings:

- 651 in `mhook.cpp`;
- 210 in `mhook-test-application.cpp`;
- 7 in `mhook.h`;
- 0 from `disasm/`.

The rewrite milestones (0005-0007) reduce them as each file converts.
Milestone 0008 (CI) decides when tidy findings start failing the gate.
