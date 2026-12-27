cmake_minimum_required(VERSION 3.10)

project(fetch_paths_cmake VERSION 0.1.6 LANGUAGES)

set(FETCH_PATHS_CMAKE_DIR "${CMAKE_CURRENT_SOURCE_DIR}/cmake" CACHE PATH "Path to cmake directory")

if("${CMAKE_SOURCE_DIR}" STREQUAL "${CMAKE_CURRENT_SOURCE_DIR}")
    enable_testing()
    add_subdirectory(tests)

    add_test(NAME fetch_paths.existing
        COMMAND "${CMAKE_COMMAND}" "-DFETCH_PATHS_CMAKE_DIR=${FETCH_PATHS_CMAKE_DIR}"
                -P "${CMAKE_CURRENT_SOURCE_DIR}/tests/CMakeLists.txt")
    add_test(NAME fetch_paths.regressions
        COMMAND "${CMAKE_COMMAND}" "-DFETCH_PATHS_MODULE=${FETCH_PATHS_CMAKE_DIR}/fetch_paths.cmake"
                "-DFETCH_PATHS_TEST_DIR=${CMAKE_CURRENT_BINARY_DIR}/regressions"
                "-DFETCH_PATHS_TEST_GENERATOR=${CMAKE_GENERATOR}"
                "-DFETCH_PATHS_TEST_LINK_CMAKE=${FETCH_PATHS_TEST_LINK_CMAKE}"
                -P "${CMAKE_CURRENT_SOURCE_DIR}/tests/regressions.cmake")
endif()
