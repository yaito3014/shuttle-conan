cmake_minimum_required(VERSION 3.24)
project(shuttle_conan LANGUAGES NONE)

include(CTest)
if(BUILD_TESTING)
  set(SHUTTLE_ROOT "${CMAKE_CURRENT_SOURCE_DIR}/../shuttle" CACHE PATH "Shuttle checkout or installed SDK directory")
  add_test(NAME shuttle-conan.integration COMMAND "${CMAKE_COMMAND}" "-Dshuttle=${SHUTTLE_ROOT}" -P "${CMAKE_CURRENT_SOURCE_DIR}/test/Run.cmake")
endif()
