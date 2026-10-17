# fetch_paths.cmake

## 介绍

**这是一个轻量级 CMake 工具，专为简化文件/目录路径管理而设计。它能自动检索项目中的文件结构，告别繁琐的手动路径维护。**

**核心功能：**

- 🔍 动态检索文件/目录路径
- ⚙️ 支持递归搜索和正则过滤
- 📏 生成相对于指定目录的路径

```cmake
include("${CMAKE_CURRENT_SOURCE_DIR}/cmake/fetch_paths.cmake")
fetch_paths(output_files OUTPUT_FILTER_LIST ".+\\.(c|cpp|h|hpp|qrc|ui)$")  # 看这里！
add_executable(qt_pro ${output_files})
```

**适用场景：**

✔ 现代 CMake 项目

✔ 文件结构动态变化的项目

✔ 替代笨重的 `file(GLOB)` 或手动路径列表

## 环境要求与接入

需要 **CMake 3.10 或更高版本**。将 `cmake/fetch_paths.cmake` 复制到项目的 `cmake/` 目录，然后按上方示例使用明确路径引入。

也可以将该目录加入模块搜索路径，再使用**不带** `.cmake` 后缀的模块名：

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

| 参数名称                                | 描述                                                         |
| :------------------------------------- | :----------------------------------------------------------- |
| `output_var`                           | 必选参数，用于存放搜索得到的路径列表（文件或目录）。                |
| `RELATIVE_PATH <relative_path>`        | 指定输出路径应采用的相对基准。启用后，所有结果都将转换为相对于该路径的形式（默认基准为 `CMAKE_CURRENT_SOURCE_DIR`）。 |
| `WORKING_DIRECTORY <directory>`        | 设置搜索的起始目录。支持相对路径（相对于 `CMAKE_CURRENT_SOURCE_DIR`），未指定时默认为 `CMAKE_CURRENT_SOURCE_DIR`。 |
| `OUTPUT_FILTER_LIST <regex> ...`       | 使用**一组正则表达式**筛选输出结果，只有匹配其中至少一个模式的路径才会被保留。默认值针对文件搜索为 `.+\.(c\|cpp\|cc\|cxx\|C)$`，若同时设置 DIRECTORY 则默认为 `.*`。 |
| `EXCLUDE_FILTER_LIST <regex> ...`      | 定义**一组正则表达式**，用于在 `OUTPUT_FILTER_LIST` 筛选后进一步排除指定路径。 |
| `EXCLUDE_LIST_VAR <var>`               | 指定一个变量名，用于保存那些未通过（被排除的）路径列表。如果没有配置 `EXCLUDE_FILTER_LIST`，则此变量始终为空。 |
| `EXCLUDE_LIST_FILTER_LIST <regex> ...` | 对存放在 `EXCLUDE_LIST_VAR` 中的路径进行次级过滤，只有匹配这些正则表达式的路径会被保留。**注意：此过滤只影响排除列表，不改变输出变量（`output_var`）的内容。** |
| `APPEND`                               | 启用追加模式时，新获取的结果将添加到 `output_var` 已有的列表中；若不使用该选项，则新结果会覆盖原有内容。 |
| `DISABLE_RECURSION`                    | 使用此选项可禁用递归搜索，仅在指定的工作目录内查找，不遍历子目录。 |
| `DIRECTORY`                            | 当设置此选项时，指定目标为目录而**非文件**，且默认的**输出过滤规则**会相应调整为 ".*"。 |

## 行为与限制

- **扫描发生在 CMake 配置阶段，不会持续监听文件变化。** 新增或删除文件后，需要重新运行 CMake 更新列表；仅执行构建不会发现这些变化。
- 正则匹配返回的路径，通常是相对于 `RELATIVE_PATH` 的路径，而不只是文件名。Windows 下基准目录与搜索目录位于不同卷时，返回绝对路径。
- 新结果按首个匹配的输出正则分组，组间遵循正则顺序，组内保持路径字典序。多个正则重叠不会使同一路径重复出现。`APPEND` 保留已有项和重复项，不重新排序已有内容。
- 排除列表只包含通过输出筛选、随后又匹配排除规则的路径。每次调用都会覆盖排除列表，`APPEND` 模式也不例外。排除列表的次级筛选同样按正则顺序分组并保留匹配项，不改变主输出。
- 目录符号链接只在 `DIRECTORY` 模式下返回，不会递归搜索其内容；文件符号链接仍可在文件模式下返回。
- 空路径或空筛选列表使用对应默认值，空 `EXCLUDE_LIST_VAR` 表示不输出排除列表。工作目录不存在时返回空列表。无法识别的参数、完全缺少值的关键字会报错。
- 输出变量与排除变量不能同名。以 `_fetch_paths_` 开头的名称，以及 CMake 参数变量 `ARGC`、`ARGN`、`ARGV` 和 `ARGV<n>`，属于保留名称。
- 在带引号的 CMake 字符串中应转义正则反斜杠，例如 `"\\.cpp$"`；也可以使用 `[=[\.cpp$]=]` 这样的括号参数。单个正则参数中的分号会保留。结果路径若含分号或不成对的方括号，无法在 CMake 列表中可靠表示，不受支持。

## 示例

- 获取 `CMAKE_CURRENT_SOURCE_DIR` 目录中所有 C/C++ 源文件的相对路径。

  ```cmake
  fetch_paths(output_files)
  ```

- 获取 `CMAKE_CURRENT_SOURCE_DIR` 目录中所有 C/C++ 源文件的相对路径，但不查找子目录。

  ```cmake
  fetch_paths(output_files DISABLE_RECURSION)
  ```

- 获取 `CMAKE_CURRENT_SOURCE_DIR` 目录中所有 C/C++ 源文件的相对于 `CMAKE_SOURCE_DIR` 的路径。

  ```cmake
  fetch_paths(output_files RELATIVE_PATH ${CMAKE_SOURCE_DIR})
  ```

- 获取 `CMAKE_SOURCE_DIR` 目录中所有 C/C++ 源文件的相对于 `CMAKE_CURRENT_SOURCE_DIR` 的路径。

  ```cmake
  fetch_paths(output_files WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  ```

- 获取 `CMAKE_CURRENT_SOURCE_DIR` 目录中所有参与 Qt 编译的文件的相对路径。

  ```cmake
  fetch_paths(output_files OUTPUT_FILTER_LIST ".+\\.ui$" ".+\\.qrc$" ".+\\.(c|cpp|cc|cxx)$" ".+\\.h$")
  ```

- 获取 `CMAKE_CURRENT_SOURCE_DIR` 目录中所有目录路径。

  ```cmake
  fetch_paths(output_dirs DIRECTORY)
  ```

- 获取 `CMAKE_CURRENT_SOURCE_DIR` 目录中所有目录的相对于系统根目录的路径。

  ```cmake
  # Linux
  fetch_paths(output_dirs DIRECTORY RELATIVE_PATH "/")
  # Windows
  fetch_paths(output_dirs DIRECTORY RELATIVE_PATH "C:/")
  ```

- 获取 `CMAKE_CURRENT_SOURCE_DIR` 目录中所有文件和目录的相对路径。

  ```cmake
  fetch_paths(output OUTPUT_FILTER_LIST ".*")
  fetch_paths(output DIRECTORY APPEND)
  ```

## 运行测试

在仓库根目录执行：

```sh
mkdir build
cd build
cmake ..
cmake --build . --config Debug
ctest -C Debug --output-on-failure
```

原有断言也会在配置阶段执行。CTest 会运行这些断言和边界回归测试；环境无法创建符号链接时，对应检查会输出原因并跳过。