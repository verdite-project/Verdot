# Pictures from mods' own files (picture.hpp), as the target verdot_pictures: a game's port adds this folder. By itself it builds the tests:
#   cmake -S pictures -B out/pictures -G Ninja -DVERDOT_SANITIZE=ON && cmake --build out/pictures && ctest --test-dir out/pictures
cmake_minimum_required(VERSION 3.20)
project(verdot_pictures CXX)

add_library(verdot_pictures STATIC picture.cpp png.cpp)
target_include_directories(verdot_pictures PUBLIC ${CMAKE_CURRENT_SOURCE_DIR})
target_compile_options(verdot_pictures PRIVATE -Wall -Wextra -Wshadow)
set_target_properties(verdot_pictures PROPERTIES CXX_STANDARD 20 CXX_STANDARD_REQUIRED ON)

if(CMAKE_SOURCE_DIR STREQUAL CMAKE_CURRENT_SOURCE_DIR)
    option(VERDOT_SANITIZE "AddressSanitizer and UndefinedBehaviorSanitizer")
    if(VERDOT_SANITIZE)
        target_compile_options(verdot_pictures PUBLIC -fsanitize=address,undefined -fno-sanitize-recover=undefined)
        target_link_options(verdot_pictures PUBLIC -fsanitize=address,undefined)
    endif()
    enable_testing()
    add_executable(picture_test tests/picture_test.cpp)
    target_link_libraries(picture_test PRIVATE verdot_pictures)
    target_compile_options(picture_test PRIVATE -Wall -Wextra -Wshadow)
    set_target_properties(picture_test PROPERTIES CXX_STANDARD 20 CXX_STANDARD_REQUIRED ON)
    add_test(NAME picture COMMAND picture_test ${CMAKE_CURRENT_SOURCE_DIR}/tests/shades.png)
endif()
