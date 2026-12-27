# fetch_paths.cmake

[中文](README_zh.md)

## Introduction

`fetch_paths.cmake` is a lightweight CMake utility for collecting file or directory paths.
It supports recursive searches, regex filtering, and configurable relative paths.

**By default, searches run during CMake configuration.** After adding or removing files or directories, rerun CMake to refresh the results.
Build-time checks are available under [optional settings](#optional-checks-and-build-integration).

## Quick Start

Requires **CMake 3.10 or newer**. Copy `cmake/fetch_paths.cmake` into your project's `cmake/` directory.
For a project with `src/main.cpp` as its entry point:

```text
my_app/
  CMakeLists.txt
  cmake/fetch_paths.cmake
  src/main.cpp
```

Use the following `CMakeLists.txt`:

```cmake
cmake_minimum_required(VERSION 3.10)
project(my_app LANGUAGES CXX)

include("${CMAKE_CURRENT_SOURCE_DIR}/cmake/fetch_paths.cmake")

fetch_paths(sources WORKING_DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}/src")
add_executable(my_app ${sources})
```

The result is `src/main.cpp`, relative to the directory containing this `CMakeLists.txt`.
Keep build and third-party directories outside the search directory, or exclude them explicitly.
A recursive search of the project root can also collect generated sources, such as CMake's compiler identification files.

Alternatively, add the copied directory to the module search path and include the module **without** the `.cmake` suffix:

```cmake
list(APPEND CMAKE_MODULE_PATH "${CMAKE_CURRENT_SOURCE_DIR}/cmake")
include(fetch_paths)
```

## Function Prototype

```cmake
fetch_paths(<output_var>
            [RELATIVE_PATH <relative_path>]
            [WORKING_DIRECTORY <directory>]
            [OUTPUT_FILTER_LIST <regex> ...]
            [EXCLUDE_FILTER_LIST <regex> ...]
            [EXCLUDE_LIST_VAR <var>]
            [EXCLUDE_LIST_FILTER_LIST <regex> ...]
            [APPEND]
            [DISABLE_RECURSION]
            [DIRECTORY])
```

## Parameters

| Parameter | Description |
| :--- | :--- |
| `output_var` | Required. Name of the variable that receives the result list; pass the name, not its value. |
| `RELATIVE_PATH <relative_path>` | Base directory for the returned paths. Relative values are resolved against `CMAKE_CURRENT_SOURCE_DIR`; the default is `CMAKE_CURRENT_SOURCE_DIR`. |
| `WORKING_DIRECTORY <directory>` | Directory to search. Relative values are resolved against `CMAKE_CURRENT_SOURCE_DIR`; the default is `CMAKE_CURRENT_SOURCE_DIR`. |
| `OUTPUT_FILTER_LIST <regex> ...` | Keep paths matching at least one regex. Defaults to `.+\.(c\|cpp\|cc\|cxx\|C)$` for files, or `.*` in `DIRECTORY` mode. |
| `EXCLUDE_FILTER_LIST <regex> ...` | Remove paths matching any of these regexes after applying the output filters. |
| `EXCLUDE_LIST_VAR <var>` | Variable that receives paths accepted by the output filters but removed by the exclusion filters, optionally narrowed by `EXCLUDE_LIST_FILTER_LIST`. It is empty if no exclusion filters are supplied. |
| `EXCLUDE_LIST_FILTER_LIST <regex> ...` | Keep only excluded paths matching at least one regex. Defaults to `.*`. This does not change `output_var`. |
| `APPEND` | Append new results to `output_var` instead of replacing it. Duplicates are not removed. |
| `DISABLE_RECURSION` | Search only the working directory, without searching its subdirectories. |
| `DIRECTORY` | Return directories instead of files. |

## Examples

The examples below run from the project root after including the module, using this directory structure.
Results are shown as CMake lists, with entries separated by semicolons.

```text
my_app/
  src/
    main.cpp
    util.h
    generated/version.cpp
    tests/test_main.cpp
  platform/windows/native.cpp
```

### Search Directory and Output Base

Changing `WORKING_DIRECTORY` does not change the output base:

```cmake
fetch_paths(sources WORKING_DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}/src")
```

```text
sources = src/generated/version.cpp;src/main.cpp;src/tests/test_main.cpp
```

To return paths relative to `src/`, set `RELATIVE_PATH` as well:

```cmake
fetch_paths(sources
    WORKING_DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}/src"
    RELATIVE_PATH "${CMAKE_CURRENT_SOURCE_DIR}/src")
```

```text
sources = generated/version.cpp;main.cpp;tests/test_main.cpp
```

When passing the result directly to `add_executable()` in the current `CMakeLists.txt`, keeping the default base is usually more convenient.

### Exclude Files and Inspect the Exclusion List

Exclude test and generated sources, but keep only test sources in the exclusion list:

```cmake
fetch_paths(sources
    WORKING_DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}/src"
    EXCLUDE_FILTER_LIST "^src/(generated|tests)/"
    EXCLUDE_LIST_VAR excluded_sources
    EXCLUDE_LIST_FILTER_LIST "^src/tests/")
```

```text
sources = src/main.cpp
excluded_sources = src/tests/test_main.cpp
```

`src/generated/version.cpp` is still excluded from `sources`; the secondary filter only removes it from `excluded_sources`.
`src/util.h` never enters either list because it does not match the default output filter.
Regexes match returned paths, which is why the exclusion patterns start with `src/` rather than just `tests/` or `generated/`.

### Append Another Directory

Use `APPEND` to combine results from separate searches:

```cmake
fetch_paths(sources
    WORKING_DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}/src"
    EXCLUDE_FILTER_LIST "^src/(generated|tests)/")
fetch_paths(sources APPEND
    WORKING_DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}/platform/windows")
```

```text
sources = src/main.cpp;platform/windows/native.cpp
```

`APPEND` does not remove duplicates or reorder existing entries.
If you also specify `EXCLUDE_LIST_VAR`, that variable receives only the current call's excluded results; it is not appended to.

### Filter and Group by File Type

Supply multiple regexes to group headers before source files:

```cmake
fetch_paths(files
    WORKING_DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}/src"
    OUTPUT_FILTER_LIST "\\.(h|hpp)$" "\\.(c|cpp|cc|cxx|C)$")
```

```text
files = src/util.h;src/generated/version.cpp;src/main.cpp;src/tests/test_main.cpp
```

Each path belongs to the first matching regex group. Paths within each group are in lexicographical order.

### Directories and Non-Recursive Searches

Collect directory paths:

```cmake
fetch_paths(directories DIRECTORY
    WORKING_DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}/src")
```

```text
directories = src/generated;src/tests
```

Or collect source files directly inside `src/`, without searching subdirectories:

```cmake
fetch_paths(sources DISABLE_RECURSION
    WORKING_DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}/src")
```

```text
sources = src/main.cpp
```

## Optional checks and build integration

The settings below are ordinary CMake variables. Set them in the calling scope before `fetch_paths()`.
They are off or empty by default, so existing calls keep their search scope and refresh behavior.
They add no reserved argument names to the function.

```cmake
set(FETCH_PATHS_STRICT ON)
set(FETCH_PATHS_EXCLUDE_BINARY_DIR ON)
set(FETCH_PATHS_SKIP_DIRECTORIES tests vendor)
if(NOT CMAKE_VERSION VERSION_LESS "3.12")
    set(FETCH_PATHS_CONFIGURE_DEPENDS ON)
endif()
fetch_paths(sources WORKING_DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}/src")
```

| Setting | Effect |
| :--- | :--- |
| `FETCH_PATHS_STRICT` | Reject an explicitly empty, nonexistent, non-directory or symlink working directory. An omitted working directory still uses the current source directory. Treat module warnings as configuration errors. |
| `FETCH_PATHS_EXCLUDE_BINARY_DIR` | Skip the top-level and current CMake build directories when below the search root. When the build and search roots coincide, skip their `CMakeFiles` subtree. |
| `FETCH_PATHS_SKIP_DIRECTORIES` | Do not enter or return these literal subdirectories. Paths are absolute or relative to `WORKING_DIRECTORY`. Skipped entries never reach the regex filters or `EXCLUDE_LIST_VAR`. |
| `FETCH_PATHS_CONFIGURE_DEPENDS` | Request build-time glob checks in CMake 3.12+ project mode. Enabling it with an older CMake or in script mode is an error. |
| `FETCH_PATHS_INCLUDE_BASE_DIRECTORY` | In directory mode return `.` when a discovered directory is the output base itself. By default the empty relative path is omitted. |

In this example, `tests` refers to `src/tests`. Use directory skipping to avoid scanning large trees.
To inspect excluded paths, use `EXCLUDE_FILTER_LIST` instead. An output containing CMake compiler identification
sources produces a warning, so projects that intentionally use generated code can still control their own lists.

Build-time checks add work on each build and depend on generator support.
See [CMake's GLOB documentation](https://cmake.org/cmake/help/latest/command/file.html#filesystem).
With Visual Studio, building the solution lets MSBuild pick up refreshed project files.
When building a single target directly, configure first so MSBuild opens the updated project.
For example, run these commands from an existing `build` directory under the project root.
This sequence also works with CMake 3.10.

```sh
cmake ..
cmake --build . --config Release --target my_app
```

## Behavior and Limitations

- Regexes match paths in their returned form, not just filenames.
  On Windows, if the output base and search directory are on different volumes, absolute paths are returned instead.
- New results are grouped by the first matching output regex, in regex order. Overlapping regexes do not duplicate a path.
  `APPEND` does not re-filter or reorder existing entries.
- When `EXCLUDE_LIST_VAR` is specified, its value is replaced on each call, including in `APPEND` mode.
  Secondary exclusion filters group and retain paths in the same way as output filters, without changing the main output.
- Directory links found during a scan are returned only in `DIRECTORY` mode and are not traversed.
  Explicitly selecting a directory link as the search root follows it unless strict mode is enabled.
  Valid file symlinks remain eligible. Broken file links produce a warning and are skipped.
  On Windows with CMake 3.10–3.12, the module uses the same CMake executable to check that a file link can be opened.
- Explicit empty path arguments and empty regex lists use their defaults. Empty entries in an otherwise nonempty regex list are ignored.
  Passing `EXCLUDE_LIST_VAR ""` disables exclusion output.
- A nonexistent working directory returns an empty list.
  Unknown arguments outside a multi-value list and keywords with no value at all are errors.
  Inside a regex list, a word can be a valid pattern. Likely keyword typos such as `EXCLUDE_FILTER_LSIT`
  produce a warning and keep their regex meaning by default. Use `(EXCLUDE_FILTER_LSIT)` for an intentional match.
- Output and exclusion variable names must differ.
  Names starting with `_fetch_paths_`, plus `ARGC`, `ARGN`, `ARGV`, and `ARGV` followed by one or more digits, are reserved.
- Escape regex backslashes in quoted CMake strings, for example `"\\.cpp$"`, or use bracket arguments such as `[=[\.cpp$]=]`.
  A semicolon or a literal bracket inside a single regex argument is preserved.
- Result paths containing semicolons or unbalanced square brackets cannot be represented reliably in CMake lists
  and are not supported. The module warns and skips unrepresentable entries and missing path fragments.
- Loading the module leaves host cache entries untouched. The module tracks includes only for the current configure run.

## Running Tests

From the repository root:

```sh
mkdir build
cd build
cmake ..
cmake --build . --config Debug
ctest -C Debug --output-on-failure
```

The original assertions also run during configuration. CTest runs those assertions, boundary cases and a configure/build cycle with source additions and removals.
CI exercises the system CMake on Windows, Linux and macOS, plus CMake 3.10.3 on Windows and Linux.
Symlink checks are skipped with a reason if the environment cannot create symlinks.
