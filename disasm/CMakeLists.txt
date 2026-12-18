set(TARGET disasm)

file(GLOB SOURCES src/*.c include/disasm/*.h)
include_directories(include)

add_library(${TARGET} ${SOURCES})

target_include_directories(${TARGET} PUBLIC ${CMAKE_CURRENT_SOURCE_DIR}/include)

# Warnings as errors (milestone 0002). disasm is vendored and frozen (no source
# edits), so the warning classes its code triggers at /W4 today are disabled for
# this target only; any other warning still fails the build. See
# docs/roadmap/0002-cxx20-toolchain-baseline/status.md (disasm /W4 /WX ruling).
if (MSVC)
  target_compile_options(${TARGET} PRIVATE /W4 /WX
    /wd4100  # unreferenced formal parameter
    /wd4115  # named type definition in parentheses
    /wd4189  # local variable initialized but not referenced
    /wd4201  # nameless struct/union
    /wd4211  # redefined extern to static
    /wd4245  # signed/unsigned mismatch in conversion
    /wd4313  # printf format conflicts with argument type
    /wd4324  # structure padded due to alignment specifier
    /wd4474  # too many arguments for format string
    /wd4477  # format string / argument type mismatch
    /wd4702  # unreachable code
    /wd5287  # operands are different enum types
  )
else ()
  target_compile_options(${TARGET} PRIVATE -Wall -Wextra -Werror)
endif ()

# Opt-in MSVC AddressSanitizer, Debug only (milestone 0002; docs/dev/sanitizers.md).
if (MHOOK_ENABLE_ASAN AND MSVC)
  target_compile_options(${TARGET} PRIVATE $<$<CONFIG:Debug>:/fsanitize=address>)
endif ()
