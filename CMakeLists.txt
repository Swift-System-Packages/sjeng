# Builds the sjeng engine as a program for a system image (Buildroot and the
# like), which chess programs run as a separate process and talk to over the
# xboard protocol.
#
# SwiftPM (Package.swift) stays the way to develop and test sjeng.

cmake_minimum_required(VERSION 3.22...4.2)

if(POLICY CMP0157)
  # Swift's new build model: modules are emitted on their own, in parallel.
  cmake_policy(SET CMP0157 NEW)
endif()

project(sjeng
  LANGUAGES C Swift)

set(CMAKE_RUNTIME_OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR}/bin)

# The engine, in C89 with GNU extensions, as SwiftPM builds it.
file(GLOB CSJENG_SOURCES CONFIGURE_DEPENDS
  ${PROJECT_SOURCE_DIR}/Sources/CSjeng/*.c)
add_library(CSjeng STATIC ${CSJENG_SOURCES})
set_target_properties(CSjeng PROPERTIES
  C_STANDARD 90
  C_EXTENSIONS ON)
target_include_directories(CSjeng PUBLIC
  ${PROJECT_SOURCE_DIR}/Sources/CSjeng/include)
# floorf and friends live in libm, which Linux doesn't link by default.
target_link_libraries(CSjeng PUBLIC m)

# The program, whose main runs the engine's.
add_executable(sjeng ${PROJECT_SOURCE_DIR}/Sources/SjengCommand/main.swift)
target_link_libraries(sjeng PRIVATE CSjeng)

# Where the program installs, under the prefix: a chess app that builds sjeng
# as part of itself puts it in its own bundle.
set(SJENG_INSTALL_BINDIR "bin" CACHE STRING "Where sjeng installs, under the prefix")
install(TARGETS sjeng RUNTIME DESTINATION ${SJENG_INSTALL_BINDIR})
