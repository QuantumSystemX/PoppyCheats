cmake_minimum_required(VERSION 3.21)

project(PoppyCheats VERSION 0.1.23 LANGUAGES CXX)

if(NOT WIN32)
    message(FATAL_ERROR "PoppyCheats currently supports Windows only.")
endif()

if(NOT CMAKE_SIZEOF_VOID_P EQUAL 8)
    message(FATAL_ERROR "PoppyCheats must be built for 64-bit Windows.")
endif()

add_library(PoppyCheatsBootstrap SHARED
    src/dllmain.cpp
)

target_compile_features(PoppyCheatsBootstrap PRIVATE cxx_std_20)

target_compile_definitions(PoppyCheatsBootstrap PRIVATE
    WIN32_LEAN_AND_MEAN
    NOMINMAX
    UNICODE
    _UNICODE
)

if(MSVC)
    target_compile_options(PoppyCheatsBootstrap PRIVATE
        /W4
        /permissive-
        /EHsc
        /utf-8
    )
endif()

set_target_properties(PoppyCheatsBootstrap PROPERTIES
    OUTPUT_NAME "PoppyCheatsBootstrap"
    CXX_EXTENSIONS OFF
)
