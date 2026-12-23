# Sounds and music from mods' own files (file_sounds.hpp), as the target verdot_sound: a game's port adds this folder. By itself it
# builds the tests:  cmake -S sound -B out/sound -G Ninja -DVERDOT_SANITIZE=ON && cmake --build out/sound && ctest --test-dir out/sound
cmake_minimum_required(VERSION 3.20)
project(verdot_sound C CXX)

set(VERDOT_XIPH ${CMAKE_CURRENT_SOURCE_DIR}/third_party)
add_library(verdot_xiph STATIC
    ${VERDOT_XIPH}/libogg/bitwise.c ${VERDOT_XIPH}/libogg/framing.c
    ${VERDOT_XIPH}/libvorbis/analysis.c ${VERDOT_XIPH}/libvorbis/bitrate.c ${VERDOT_XIPH}/libvorbis/block.c
    ${VERDOT_XIPH}/libvorbis/codebook.c ${VERDOT_XIPH}/libvorbis/envelope.c ${VERDOT_XIPH}/libvorbis/floor0.c
    ${VERDOT_XIPH}/libvorbis/floor1.c ${VERDOT_XIPH}/libvorbis/info.c ${VERDOT_XIPH}/libvorbis/lookup.c
    ${VERDOT_XIPH}/libvorbis/lpc.c ${VERDOT_XIPH}/libvorbis/lsp.c ${VERDOT_XIPH}/libvorbis/mapping0.c
    ${VERDOT_XIPH}/libvorbis/mdct.c ${VERDOT_XIPH}/libvorbis/psy.c ${VERDOT_XIPH}/libvorbis/registry.c
    ${VERDOT_XIPH}/libvorbis/res0.c ${VERDOT_XIPH}/libvorbis/sharedbook.c ${VERDOT_XIPH}/libvorbis/smallft.c
    ${VERDOT_XIPH}/libvorbis/synthesis.c ${VERDOT_XIPH}/libvorbis/vorbisfile.c ${VERDOT_XIPH}/libvorbis/window.c)
target_include_directories(verdot_xiph SYSTEM PUBLIC ${VERDOT_XIPH}/libogg ${VERDOT_XIPH}/libvorbis)
# as they are: with no warnings, and in a build with UBSan without its check of shifts (they shift 1s into an int's sign, which is meant)
get_target_property(VERDOT_XIPH_FILES verdot_xiph SOURCES)
set_source_files_properties(${VERDOT_XIPH_FILES} PROPERTIES COMPILE_OPTIONS "-w;-fno-sanitize=shift")

add_library(verdot_sound STATIC file_sounds.cpp recording.cpp)
target_include_directories(verdot_sound PUBLIC ${CMAKE_CURRENT_SOURCE_DIR})
target_link_libraries(verdot_sound PRIVATE verdot_xiph)
target_compile_options(verdot_sound PRIVATE -Wall -Wextra -Wshadow)
set_target_properties(verdot_sound PROPERTIES CXX_STANDARD 20 CXX_STANDARD_REQUIRED ON)

if(CMAKE_SOURCE_DIR STREQUAL CMAKE_CURRENT_SOURCE_DIR)
    option(VERDOT_SANITIZE "AddressSanitizer and UndefinedBehaviorSanitizer")
    if(VERDOT_SANITIZE)
        foreach(target verdot_xiph verdot_sound)
            target_compile_options(${target} PUBLIC -fsanitize=address,undefined -fno-sanitize-recover=undefined)
            target_link_options(${target} PUBLIC -fsanitize=address,undefined)
        endforeach()
    endif()
    enable_testing()
    add_executable(file_sounds_test tests/file_sounds_test.cpp)
    target_link_libraries(file_sounds_test PRIVATE verdot_sound)
    target_compile_options(file_sounds_test PRIVATE -Wall -Wextra -Wshadow)
    set_target_properties(file_sounds_test PROPERTIES CXX_STANDARD 20 CXX_STANDARD_REQUIRED ON)
    add_test(NAME file_sounds COMMAND file_sounds_test ${CMAKE_CURRENT_SOURCE_DIR}/tests/tone.ogg)
endif()
