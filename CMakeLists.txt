cmake_minimum_required(VERSION 3.4)
project(mhook)

option(MHOOK_ENABLE_ASAN "Enable MSVC AddressSanitizer for Debug builds" OFF)

add_subdirectory(disasm)
add_subdirectory(mhook)
add_subdirectory(mhook-test-app)

