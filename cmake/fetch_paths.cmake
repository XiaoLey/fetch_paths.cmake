if(CMAKE_VERSION VERSION_LESS "3.10")
    message(FATAL_ERROR "fetch_paths.cmake requires CMake 3.10 or newer (current version: ${CMAKE_VERSION})")
endif()

cmake_policy(PUSH)
cmake_policy(VERSION 3.10)
if(POLICY CMP0174)
    cmake_policy(SET CMP0174 NEW)
endif()

set(FETCH_PATHS_VERSION_MAJOR 0)
set(FETCH_PATHS_VERSION_MINOR 1)
set(FETCH_PATHS_VERSION_PATCH 6)

if(NOT FETCH_PATHS_LIST OR NOT "${CMAKE_CURRENT_LIST_FILE}" IN_LIST FETCH_PATHS_LIST)
    message(STATUS "Loading fetch_paths.cmake: ${CMAKE_CURRENT_LIST_FILE} (version: \"${FETCH_PATHS_VERSION_MAJOR}.${FETCH_PATHS_VERSION_MINOR}.${FETCH_PATHS_VERSION_PATCH}\")")
    list(APPEND FETCH_PATHS_LIST "${CMAKE_CURRENT_LIST_FILE}")
    set(FETCH_PATHS_LIST "${FETCH_PATHS_LIST}" CACHE INTERNAL "The list of loaded files" FORCE)
endif()


# Return an absolute path based on the current source directory
function(_fetch_paths_normalize_path value output_var)
    if("${value}" STREQUAL "")
        set(value "${CMAKE_CURRENT_SOURCE_DIR}")
    endif()

    get_filename_component(value "${value}" ABSOLUTE BASE_DIR "${CMAKE_CURRENT_SOURCE_DIR}")
    set("${output_var}" "${value}" PARENT_SCOPE)
endfunction()


# Group paths by the first matching regex, preserving order within each group
function(_fetch_paths_filter_list input_list filter_list output_list)
    set(_remaining "${${input_list}}")
    set(_result "")
    foreach(_regex IN LISTS ${filter_list})
        if("${_remaining}" STREQUAL "")
            break()
        endif()
        if("${_regex}" STREQUAL "")
            continue()
        endif()

        set(_matched "${_remaining}")
        list(FILTER _matched INCLUDE REGEX "${_regex}")
        list(APPEND _result ${_matched})
        list(REMOVE_ITEM _remaining ${_matched})
    endforeach()

    set("${output_list}" "${_result}" PARENT_SCOPE)
endfunction()


# Collect paths of the requested type, retaining absolute paths across volumes
function(_fetch_paths_collect_file_list output_var)
    # Treat glob metacharacters in the working directory literally
    set(_glob_directory "")
    string(LENGTH "${_fetch_paths_args_WORKING_DIRECTORY}" _path_length)
    math(EXPR _last_index "${_path_length} - 1")
    foreach(_index RANGE 0 ${_last_index})
        string(SUBSTRING "${_fetch_paths_args_WORKING_DIRECTORY}" ${_index} 1 _char)
        if(_char STREQUAL "[")
            string(APPEND _glob_directory "[[]")
        elseif(_char STREQUAL "]")
            string(APPEND _glob_directory "[]]")
        elseif(_char STREQUAL "*")
            string(APPEND _glob_directory "[*]")
        elseif(_char STREQUAL "?")
            string(APPEND _glob_directory "[?]")
        else()
            string(APPEND _glob_directory "${_char}")
        endif()
    endforeach()

    if(_fetch_paths_args_DISABLE_RECURSION)
        file(GLOB _collected LIST_DIRECTORIES ${_fetch_paths_args_DIRECTORY}
             RELATIVE "${_fetch_paths_args_RELATIVE_PATH}" "${_glob_directory}/*")
    else()
        file(GLOB_RECURSE _collected LIST_DIRECTORIES ${_fetch_paths_args_DIRECTORY}
             RELATIVE "${_fetch_paths_args_RELATIVE_PATH}" "${_glob_directory}/*")
    endif()

    # Classify entries by actual type, including directory symlinks
    set(_result "")
    foreach(_path IN LISTS _collected)
        if(IS_ABSOLUTE "${_path}")
            set(_absolute_path "${_path}")
        else()
            set(_absolute_path "${_fetch_paths_args_RELATIVE_PATH}/${_path}")
        endif()

        if(_fetch_paths_args_DIRECTORY)
            if(IS_DIRECTORY "${_absolute_path}")
                list(APPEND _result "${_path}")
            endif()
        elseif(NOT IS_DIRECTORY "${_absolute_path}")
            list(APPEND _result "${_path}")
        endif()
    endforeach()

    set("${output_var}" "${_result}" PARENT_SCOPE)
endfunction()


# Return retained and excluded paths in input order
function(_fetch_paths_apply_filters input_list output_var excluded_var)
    set(_output "")
    set(_excluded "")
    foreach(_path IN LISTS ${input_list})
        foreach(_regex IN LISTS _fetch_paths_args_OUTPUT_FILTER_LIST)
            if("${_regex}" STREQUAL "" OR NOT "${_path}" MATCHES "${_regex}")
                continue()
            endif()

            set(_exclude FALSE)
            foreach(_exclude_regex IN LISTS _fetch_paths_args_EXCLUDE_FILTER_LIST)
                if(NOT "${_exclude_regex}" STREQUAL "" AND "${_path}" MATCHES "${_exclude_regex}")
                    set(_exclude TRUE)
                    break()
                endif()
            endforeach()

            if(_exclude)
                list(APPEND _excluded "${_path}")
            else()
                list(APPEND _output "${_path}")
            endif()
            break()
        endforeach()
    endforeach()

    set("${output_var}" "${_output}" PARENT_SCOPE)
    set("${excluded_var}" "${_excluded}" PARENT_SCOPE)
endfunction()


# Collect file or directory paths; APPEND preserves existing entries and duplicates
function(fetch_paths _fetch_paths_output_var)
    if("${_fetch_paths_output_var}" STREQUAL "")
        message(FATAL_ERROR "output_var is empty")
    endif()

    # Reserve the internal prefix to avoid collisions with caller output variables
    if("${_fetch_paths_output_var}" MATCHES "^_fetch_paths_" OR
       "${_fetch_paths_output_var}" MATCHES "^(ARGC|ARGN|ARGV[0-9]*)$")
        message(FATAL_ERROR
            "Reserved output variable name: '${_fetch_paths_output_var}'. "
            "Choose a name that does not start with '_fetch_paths_' and is not "
            "ARGC, ARGN, ARGV, or ARGV followed by one or more digits.")
    endif()
    set(_fetch_paths_original_output "${${_fetch_paths_output_var}}")

    set(_fetch_paths_options APPEND DISABLE_RECURSION DIRECTORY)
    set(_fetch_paths_one_value_args RELATIVE_PATH WORKING_DIRECTORY EXCLUDE_LIST_VAR)
    set(_fetch_paths_multi_value_args OUTPUT_FILTER_LIST EXCLUDE_FILTER_LIST EXCLUDE_LIST_FILTER_LIST)
    set(_fetch_paths_keywords ${_fetch_paths_options} ${_fetch_paths_one_value_args} ${_fetch_paths_multi_value_args})

    # Accept explicit empty strings, but reject keywords without a value
    set(_fetch_paths_pending_keyword "")
    if(ARGC GREATER 1)
        math(EXPR _fetch_paths_last_argument "${ARGC} - 1")
        foreach(_fetch_paths_index RANGE 1 ${_fetch_paths_last_argument})
            set(_fetch_paths_argument "${ARGV${_fetch_paths_index}}")
            if("${_fetch_paths_argument}" IN_LIST _fetch_paths_keywords)
                if(NOT "${_fetch_paths_pending_keyword}" STREQUAL "")
                    message(FATAL_ERROR "Missing value for ${_fetch_paths_pending_keyword}")
                endif()
                if("${_fetch_paths_argument}" IN_LIST _fetch_paths_one_value_args OR
                   "${_fetch_paths_argument}" IN_LIST _fetch_paths_multi_value_args)
                    set(_fetch_paths_pending_keyword "${_fetch_paths_argument}")
                endif()
            else()
                set(_fetch_paths_pending_keyword "")
            endif()
        endforeach()
    endif()
    if(NOT "${_fetch_paths_pending_keyword}" STREQUAL "")
        message(FATAL_ERROR "Missing value for ${_fetch_paths_pending_keyword}")
    endif()

    cmake_parse_arguments(PARSE_ARGV 1 _fetch_paths_args
        "${_fetch_paths_options}" "${_fetch_paths_one_value_args}" "${_fetch_paths_multi_value_args}")
    if(DEFINED _fetch_paths_args_UNPARSED_ARGUMENTS)
        message(FATAL_ERROR "Unrecognized arguments: ${_fetch_paths_args_UNPARSED_ARGUMENTS}")
    endif()

    if(NOT "${_fetch_paths_args_EXCLUDE_LIST_VAR}" STREQUAL "")
        if("${_fetch_paths_args_EXCLUDE_LIST_VAR}" MATCHES "^_fetch_paths_" OR
           "${_fetch_paths_args_EXCLUDE_LIST_VAR}" MATCHES "^(ARGC|ARGN|ARGV[0-9]*)$")
            message(FATAL_ERROR
                "Reserved exclusion variable name: '${_fetch_paths_args_EXCLUDE_LIST_VAR}'. "
                "Choose a name that does not start with '_fetch_paths_' and is not "
                "ARGC, ARGN, ARGV, or ARGV followed by one or more digits.")
        endif()
        if("${_fetch_paths_args_EXCLUDE_LIST_VAR}" STREQUAL "${_fetch_paths_output_var}")
            message(FATAL_ERROR "output_var and EXCLUDE_LIST_VAR must be different (both are '${_fetch_paths_output_var}')")
        endif()
    endif()

    _fetch_paths_normalize_path("${_fetch_paths_args_RELATIVE_PATH}" _fetch_paths_args_RELATIVE_PATH)
    _fetch_paths_normalize_path("${_fetch_paths_args_WORKING_DIRECTORY}" _fetch_paths_args_WORKING_DIRECTORY)

    # Ignore empty regex entries; use defaults when the entire list is empty
    if("${_fetch_paths_args_OUTPUT_FILTER_LIST}" MATCHES "^;*$")
        if(_fetch_paths_args_DIRECTORY)
            set(_fetch_paths_args_OUTPUT_FILTER_LIST ".*")
        else()
            set(_fetch_paths_args_OUTPUT_FILTER_LIST ".+\\.(c|cpp|cc|cxx|C)$")
        endif()
    endif()
    if("${_fetch_paths_args_EXCLUDE_LIST_FILTER_LIST}" MATCHES "^;*$")
        set(_fetch_paths_args_EXCLUDE_LIST_FILTER_LIST ".*")
    endif()

    _fetch_paths_collect_file_list(_fetch_paths_collected)
    _fetch_paths_apply_filters(_fetch_paths_collected _fetch_paths_output _fetch_paths_excluded)

    # Group each result by its filters; exclusion filtering leaves the main output unchanged
    _fetch_paths_filter_list(_fetch_paths_output _fetch_paths_args_OUTPUT_FILTER_LIST _fetch_paths_output)
    if(NOT "${_fetch_paths_args_EXCLUDE_LIST_VAR}" STREQUAL "")
        _fetch_paths_filter_list(_fetch_paths_excluded _fetch_paths_args_EXCLUDE_LIST_FILTER_LIST _fetch_paths_excluded)
    endif()

    if(_fetch_paths_args_APPEND)
        set(_fetch_paths_output "${_fetch_paths_original_output};${_fetch_paths_output}")
    endif()
    list(FILTER _fetch_paths_output EXCLUDE REGEX "^$")

    set("${_fetch_paths_output_var}" "${_fetch_paths_output}" PARENT_SCOPE)
    if(NOT "${_fetch_paths_args_EXCLUDE_LIST_VAR}" STREQUAL "")
        set("${_fetch_paths_args_EXCLUDE_LIST_VAR}" "${_fetch_paths_excluded}" PARENT_SCOPE)
    endif()
endfunction()

cmake_policy(POP)
