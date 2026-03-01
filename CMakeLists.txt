cmake_minimum_required(VERSION 3.25)

project(wrapper)
include(ExternalProject)

set(CMAKE_C_STANDARD 99)
set(CMAKE_CXX_STANDARD 11)

set(ANDROID_NDK_PATH "$ENV{ANDROID_NDK_PATH}")
set(TOOLCHAIN "${ANDROID_NDK_PATH}/toolchains/llvm/prebuilt/linux-x86_64")

set(CMAKE_C_COMPILER "${TOOLCHAIN}/bin/x86_64-linux-android22-clang")
set(CMAKE_CXX_COMPILER "${TOOLCHAIN}/bin/x86_64-linux-android22-clang++")
set(C_COMPILER "${TOOLCHAIN}/bin/clang")

set(CMDLINE_SOURCE cmdline.c)
set(HANDLE_SOURCE main.cpp)
set(CJSON_SOURCE cjson/cjson.c)
set(MAIN_SOURCE main.c)
set(WRAPPER_SOURCE wrapper.c)

add_library(cmdline_object OBJECT ${CMDLINE_SOURCE})
add_library(handle_object OBJECT ${HANDLE_SOURCE})
add_library(cjson_object OBJECT ${CJSON_SOURCE})

add_executable(main ${MAIN_SOURCE} $<TARGET_OBJECTS:cmdline_object> $<TARGET_OBJECTS:handle_object> $<TARGET_OBJECTS:cjson_object>)

set(MAIN_ROOTFS_PATH "$ENV{MAIN_ROOTFS_PATH}")
set(MAIN_RUNTIME_OUTPUT_DIR "$ENV{MAIN_RUNTIME_OUTPUT_DIR}")

set_target_properties(main PROPERTIES 
    COMPILE_DEFINITIONS "MyRelease"
    SKIP_BUILD_RPATH TRUE
    BUILD_WITH_INSTALL_RPATH FALSE
    INSTALL_RPATH ""
    RUNTIME_OUTPUT_DIRECTORY "${MAIN_RUNTIME_OUTPUT_DIR}"
)

find_library(ANDROIDAPPMUSIC_LIB androidappmusic
  PATHS "${MAIN_ROOTFS_PATH}"
)
find_library(STORESERVICESCORE_LIB storeservicescore
  PATHS "${MAIN_ROOTFS_PATH}"
)
find_library(MEDIAPLATFORM_LIB mediaplatform
  PATHS "${MAIN_ROOTFS_PATH}"
)
find_library(CXX_SHARED_LIB c++_shared
  PATHS "${MAIN_ROOTFS_PATH}"
)
find_library(CURL_SHARED_LIB curl
  PATHS "${MAIN_ROOTFS_PATH}"
)
find_library(LOG_SHARED_LIB log
  PATHS "${MAIN_ROOTFS_PATH}"
)

# Link libraries
target_link_libraries(main
    ${CXX_SHARED_LIB}
    ${ANDROIDAPPMUSIC_LIB}
    ${STORESERVICESCORE_LIB}
    ${MEDIAPLATFORM_LIB}
)

get_target_property(MAIN_COMPILE_DEFINITIONS main COMPILE_DEFINITIONS)
if(NOT "MyRelease" IN_LIST MAIN_COMPILE_DEFINITIONS)
    target_link_libraries(main
        ${LOG_SHARED_LIB}
        ${CURL_SHARED_LIB}
    )
    set(CMAKE_C_FLAGS "-Werror -g")
    set(CMAKE_CXX_FLAGS "-Werror -g")
else()
    set(CMAKE_C_FLAGS "-Wall -Werror")
    set(CMAKE_CXX_FLAGS "-Wall -Werror")
endif()

link_directories("${MAIN_ROOTFS_PATH}")

ExternalProject_Add(
    wrapper
    PREFIX ${CMAKE_BINARY_DIR}
    SOURCE_DIR ${CMAKE_CURRENT_SOURCE_DIR}
    CONFIGURE_COMMAND ""
    BUILD_COMMAND ${C_COMPILER} -O3 $ENV{NIX_CMAKE_C_FLAGS} -Wall -o wrapper ${WRAPPER_SOURCE} ${CMAKE_CURRENT_SOURCE_DIR}/cmdline.c
    BUILD_IN_SOURCE 1
    INSTALL_COMMAND ""
    DEPENDS main
)
