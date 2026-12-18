set(TARGET mhook-test-app)

file(GLOB SOURCES src/*.cpp include/mhook-test-app/*.h)

add_executable(${TARGET} ${SOURCES})

target_link_libraries(${TARGET} mhook ws2_32)
add_dependencies(${TARGET} mhook)
target_compile_features(${TARGET} PUBLIC cxx_std_20)

# Warnings as errors (milestone 0002).
if (MSVC)
  target_compile_options(${TARGET} PRIVATE /W4 /WX)
else ()
  target_compile_options(${TARGET} PRIVATE -Wall -Wextra -Werror)
endif ()

# Opt-in MSVC AddressSanitizer, Debug only (milestone 0002; docs/dev/sanitizers.md).
if (MHOOK_ENABLE_ASAN AND MSVC)
  target_compile_options(${TARGET} PRIVATE $<$<CONFIG:Debug>:/fsanitize=address>)
  # ASan-instrumented objects make the linker ignore /INCREMENTAL (LNK4300); say so explicitly.
  target_link_options(${TARGET} PRIVATE $<$<CONFIG:Debug>:/INCREMENTAL:NO>)
endif ()
