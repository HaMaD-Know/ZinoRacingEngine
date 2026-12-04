cmake_minimum_required(VERSION 3.20)
project(ZinoRacingEngine LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

add_library(zre_core STATIC
    Engine/Core/Logger.cpp
    Engine/Core/Mesh.cpp
    Engine/Core/GltfLoader.cpp
    Engine/Core/Scene.cpp
    Engine/Core/CommandStack.cpp
    Engine/Core/Track.cpp
    Engine/Core/World.cpp
    Engine/Core/UIScreen.cpp
    Engine/Core/BlockVM.cpp
    Engine/Core/RaceManager.cpp
    Engine/Core/Exporter.cpp
    Engine/Core/Project.cpp
    Engine/Core/VehicleRuntime.cpp
    Engine/Core/Animation.cpp
    Engine/Core/Particles.cpp
    Engine/Core/Validator.cpp
    Engine/CAPI/zre_c_api.cpp
)

target_include_directories(zre_core PUBLIC
    ${CMAKE_CURRENT_SOURCE_DIR}/Engine
)

if (MSVC)
    target_compile_options(zre_core PRIVATE /W4)
else()
    target_compile_options(zre_core PRIVATE -Wall -Wextra -Wpedantic)
endif()

enable_testing()

add_executable(zre_tests
    Engine/Tests/test_main.cpp
)
target_link_libraries(zre_tests PRIVATE zre_core)
if (MSVC)
    target_compile_options(zre_tests PRIVATE /W4)
else()
    target_compile_options(zre_tests PRIVATE -Wall -Wextra -Wpedantic)
endif()

add_test(NAME zre_unit_and_integration_tests COMMAND zre_tests)

if (WIN32)
    add_executable(zre_player
        Runtime/Windows/main_runtime.cpp
    )
    target_link_libraries(zre_player PRIVATE zre_core opengl32 gdi32 user32)
    if (MSVC)
        target_compile_options(zre_player PRIVATE /W4)
    else()
        target_compile_options(zre_player PRIVATE -Wall -Wextra -Wpedantic)
    endif()
endif()
