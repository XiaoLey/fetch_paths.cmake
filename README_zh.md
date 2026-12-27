# fetch_paths.cmake

[English](README.md)

## 介绍

`fetch_paths.cmake` 是一个轻量级 CMake 路径收集工具，
支持递归搜索、正则筛选和自定义输出路径基准。

**默认在 CMake 配置阶段搜索。** 新增或删除文件、目录后，重新运行 CMake 即可更新结果。
如需在构建时自动检查变化，请参阅[可选检查与构建集成](#可选检查与构建集成)。

## 快速开始

需要 **CMake 3.10 或更高版本**。将 `cmake/fetch_paths.cmake` 复制到项目的 `cmake/` 目录。
假设项目使用 `src/main.cpp` 作为程序入口：

```text
my_app/
  CMakeLists.txt
  cmake/fetch_paths.cmake
  src/main.cpp
```

在 `CMakeLists.txt` 中写入：

```cmake
cmake_minimum_required(VERSION 3.10)
project(my_app LANGUAGES CXX)

include("${CMAKE_CURRENT_SOURCE_DIR}/cmake/fetch_paths.cmake")

fetch_paths(sources WORKING_DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}/src")
add_executable(my_app ${sources})
```

得到的路径是 `src/main.cpp`，基准为当前 `CMakeLists.txt` 所在目录。
建议将构建目录和第三方目录放在搜索范围之外，或显式排除。
递归搜索项目根目录时，可能会把 CMake 生成的编译器识别源码等文件也收集进来。

也可以将复制后的目录加入模块搜索路径，再使用**不带** `.cmake` 后缀的模块名引入：

```cmake
list(APPEND CMAKE_MODULE_PATH "${CMAKE_CURRENT_SOURCE_DIR}/cmake")
include(fetch_paths)
```

## 函数原型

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

## 参数说明

| 参数 | 说明 |
| :--- | :--- |
| `output_var` | 必选，接收结果列表的变量名；传入名称，而不是变量的值。 |
| `RELATIVE_PATH <relative_path>` | 输出路径的相对基准。传入相对路径时，以 `CMAKE_CURRENT_SOURCE_DIR` 为基准解析；默认值为 `CMAKE_CURRENT_SOURCE_DIR`。 |
| `WORKING_DIRECTORY <directory>` | 要搜索的目录。传入相对路径时，以 `CMAKE_CURRENT_SOURCE_DIR` 为基准解析；默认值为 `CMAKE_CURRENT_SOURCE_DIR`。 |
| `OUTPUT_FILTER_LIST <regex> ...` | 仅保留至少匹配一个正则的路径。文件模式默认为 `.+\.(c\|cpp\|cc\|cxx\|C)$`，`DIRECTORY` 模式默认为 `.*`。 |
| `EXCLUDE_FILTER_LIST <regex> ...` | 在输出筛选后，移除匹配任意一个排除正则的路径。 |
| `EXCLUDE_LIST_VAR <var>` | 接收通过输出筛选、但被排除规则移除的路径；还可由 `EXCLUDE_LIST_FILTER_LIST` 进一步筛选。未提供排除规则时，此列表为空。 |
| `EXCLUDE_LIST_FILTER_LIST <regex> ...` | 在排除列表中，仅保留至少匹配一个正则的路径，默认为 `.*`。不会改变 `output_var`。 |
| `APPEND` | 将新结果追加到 `output_var`，而不是覆盖原有内容；不会去重。 |
| `DISABLE_RECURSION` | 只搜索工作目录，不搜索其子目录。 |
| `DIRECTORY` | 收集目录路径，而不是文件路径。 |

## 示例

以下示例均在项目根目录引入模块后执行，使用下面的目录结构。
结果采用 CMake 列表格式，各项之间以分号分隔。

```text
my_app/
  src/
    main.cpp
    util.h
    generated/version.cpp
    tests/test_main.cpp
  platform/windows/native.cpp
```

### 搜索目录与输出基准

改变 `WORKING_DIRECTORY` 不会改变输出路径的相对基准：

```cmake
fetch_paths(sources WORKING_DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}/src")
```

```text
sources = src/generated/version.cpp;src/main.cpp;src/tests/test_main.cpp
```

如果希望结果相对于 `src/`，还需要指定 `RELATIVE_PATH`：

```cmake
fetch_paths(sources
    WORKING_DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}/src"
    RELATIVE_PATH "${CMAKE_CURRENT_SOURCE_DIR}/src")
```

```text
sources = generated/version.cpp;main.cpp;tests/test_main.cpp
```

如果要在当前 `CMakeLists.txt` 中直接把结果传给 `add_executable()`，通常保留默认基准更方便。

### 排除文件并查看排除列表

排除测试源码和生成的源码，但在排除列表中只保留测试源码：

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

`src/generated/version.cpp` 仍然不在 `sources` 中；次级筛选只是将它从 `excluded_sources` 中移除。
`src/util.h` 不匹配默认输出规则，因此不会进入这两个列表。
正则匹配的是返回路径，所以排除规则需要以 `src/` 开头，而不只是 `tests/` 或 `generated/`。

### 追加其他目录

使用 `APPEND` 合并不同搜索目录的结果：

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

`APPEND` 不会去重，也不会重新排列已有项。
如果同时指定 `EXCLUDE_LIST_VAR`，该变量只接收本次调用的排除结果，不会追加到原有排除列表。

### 按文件类型筛选和分组

提供多条正则，让头文件排在源文件之前：

```cmake
fetch_paths(files
    WORKING_DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}/src"
    OUTPUT_FILTER_LIST "\\.(h|hpp)$" "\\.(c|cpp|cc|cxx|C)$")
```

```text
files = src/util.h;src/generated/version.cpp;src/main.cpp;src/tests/test_main.cpp
```

每条路径只归入首个匹配的正则分组，组内按路径字典序排列。

### 收集目录与禁用递归

收集目录路径：

```cmake
fetch_paths(directories DIRECTORY
    WORKING_DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}/src")
```

```text
directories = src/generated;src/tests
```

也可以只收集 `src/` 中的源文件，不搜索子目录：

```cmake
fetch_paths(sources DISABLE_RECURSION
    WORKING_DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}/src")
```

```text
sources = src/main.cpp
```

## 可选检查与构建集成

以下设置都是普通 CMake 变量，在调用 `fetch_paths()` 前设置，在当前作用域内生效。
默认全部关闭或为空，保留现有调用的搜索范围与刷新方式，也不会占用新的函数参数名。

```cmake
set(FETCH_PATHS_STRICT ON)
set(FETCH_PATHS_EXCLUDE_BINARY_DIR ON)
set(FETCH_PATHS_SKIP_DIRECTORIES tests vendor)
if(NOT CMAKE_VERSION VERSION_LESS "3.12")
    set(FETCH_PATHS_CONFIGURE_DEPENDS ON)
endif()
fetch_paths(sources WORKING_DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}/src")
```

| 变量 | 作用 |
| :--- | :--- |
| `FETCH_PATHS_STRICT` | 工作目录显式为空、不存在、不是目录或为目录链接时，终止配置。省略工作目录仍使用当前源码目录。模块警告也会转为配置错误。 |
| `FETCH_PATHS_EXCLUDE_BINARY_DIR` | 当顶层或当前 CMake 构建目录位于搜索根目录之下时，跳过这些构建目录。构建目录与搜索根目录相同时，跳过其中的 `CMakeFiles` 子树。 |
| `FETCH_PATHS_SKIP_DIRECTORIES` | 直接跳过指定的子目录及其内容。使用绝对路径或相对 `WORKING_DIRECTORY` 的路径列表，按字面路径匹配。跳过的项目不经过正则筛选，也不进入 `EXCLUDE_LIST_VAR`。 |
| `FETCH_PATHS_CONFIGURE_DEPENDS` | 在 CMake 3.12 及以上版本的项目模式中启用构建时文件变化检查。旧版本和脚本模式下启用会报错。 |
| `FETCH_PATHS_INCLUDE_BASE_DIRECTORY` | 目录模式下，搜索结果中恰好等于输出基准的目录返回 `.`。默认延续旧行为，省略该空相对路径。 |

示例中的 `tests` 指 `src/tests`。跳过目录能减少大型目录的扫描开销。
若要查看被排除的路径，请使用 `EXCLUDE_FILTER_LIST`。当主输出中包含 CMake 的编译器识别源码时，
模块会给出警告，原有项目仍可自行决定是否保留这些文件。

构建时检查会增加每次构建的开销，且依赖生成器支持，详见 [CMake 的 GLOB 说明](https://cmake.org/cmake/help/latest/command/file.html#filesystem)。
Visual Studio 构建整个解决方案时，MSBuild 会载入更新后的项目文件。
若直接构建单个目标，先执行配置，让 MSBuild 从一开始就读取更新后的文件。
例如在项目根目录下已有的 `build` 目录中执行以下命令，同样适用于 CMake 3.10。

```sh
cmake ..
cmake --build . --config Release --target my_app
```

## 行为与限制

- 正则匹配返回的路径字符串，而不只是文件名。
  Windows 下输出基准与搜索目录位于不同卷时，返回绝对路径。
- 新结果按首个匹配的输出正则分组，组间遵循正则顺序。多个正则重叠不会使同一路径重复出现。
  `APPEND` 不会重新筛选或排列已有项。
- 指定 `EXCLUDE_LIST_VAR` 时，每次调用都会覆盖该变量，`APPEND` 模式也不例外。
  排除列表的次级筛选同样按正则顺序分组并保留匹配项，不改变主输出。
- 搜索中遇到的目录链接只在 `DIRECTORY` 模式下返回，不会递归搜索其内容。
  显式指定目录链接为搜索起点时，默认搜索其目标，严格模式下报错。
  有效文件链接仍可在文件模式下返回。失效的文件链接会被跳过并产生警告。
  Windows 上使用 CMake 3.10–3.12 时，模块会用同一 CMake 可执行文件检查文件链接能否打开。
- 显式传入空路径或空正则列表时，使用对应默认值。非空正则列表中的空项会被忽略。
  传入 `EXCLUDE_LIST_VAR ""` 表示不输出排除列表。
- 工作目录不存在时返回空列表。
  多值列表之外无法识别的参数、完全缺少值的关键字会报错。
  正则列表中的普通单词可能是有效的匹配规则。对于 `EXCLUDE_FILTER_LSIT` 等疑似拼错的关键字，
  默认给出警告并保留其正则含义。若确实想匹配该单词，可写成 `(EXCLUDE_FILTER_LSIT)`。
- 输出变量与排除变量不能同名。
  以 `_fetch_paths_` 开头的名称，以及 `ARGC`、`ARGN`、`ARGV` 和 `ARGV` 后接一位或多位数字的名称，属于保留名称。
- 在带引号的 CMake 字符串中应转义正则反斜杠，例如 `"\\.cpp$"`；也可以使用 `[=[\.cpp$]=]` 这样的括号参数。
  单个正则参数中的分号、字面量方括号会保留。
- 不支持含分号或不成对方括号的结果路径，
  因为它们无法在 CMake 列表中可靠表示。模块发现无法表示的结果或不存在的路径片段时会警告并跳过。
- 加载模块不会改写宿主项目的缓存项。模块仅在当前配置过程中记录已加载的路径。

## 运行测试

在仓库根目录执行：

```sh
mkdir build
cd build
cmake ..
cmake --build . --config Debug
ctest -C Debug --output-on-failure
```

原有断言也会在配置阶段执行。CTest 会运行这些断言、边界回归测试，以及实际新增和删除源码的配置与构建测试。
持续集成覆盖 Windows、Linux 和 macOS 自带的 CMake，并在 Windows 和 Linux 上额外测试 CMake 3.10.3。
环境无法创建符号链接时，对应检查会输出原因并跳过。
