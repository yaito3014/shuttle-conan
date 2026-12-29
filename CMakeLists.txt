cmake_minimum_required(VERSION 3.24)
project(shuttle_conan LANGUAGES NONE)

include(CTest)
if(BUILD_TESTING)
  set(SHUTTLE_ROOT "${CMAKE_CURRENT_SOURCE_DIR}/../shuttle" CACHE PATH "Shuttle checkout or installed SDK directory")
  add_test(NAME shuttle-conan.integration COMMAND "${CMAKE_COMMAND}" "-Dshuttle=${SHUTTLE_ROOT}" -P "${CMAKE_CURRENT_SOURCE_DIR}/test/Run.cmake")
  foreach(format IN ITEMS txt py)
    add_test(
      NAME shuttle-conan.conanfile.${format}
      COMMAND "${CMAKE_COMMAND}" "-Dshuttle=${SHUTTLE_ROOT}" "-Dformat=${format}" -P "${CMAKE_CURRENT_SOURCE_DIR}/test/Conanfile.cmake"
    )
  endforeach()
endif()
