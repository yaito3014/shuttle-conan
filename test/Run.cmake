cmake_minimum_required(VERSION 3.24)
set(src "${CMAKE_CURRENT_LIST_DIR}")
string(RANDOM nonce)
set(work "${CMAKE_CURRENT_BINARY_DIR}/test ${nonce}")
file(COPY "${src}/consumer" "${src}/recipe" "${src}/tool" "${src}/shared" DESTINATION "${work}")
set(workspace "${work}/consumer")
set(plugin "-DSHUTTLE_PLUGINS=${src}/../ShuttleConan.cmake")
set(tool "${CMAKE_COMMAND}" "${plugin}" "-DSHUTTLE_WORKSPACE=${workspace}" -DCMAKE_BUILD_TYPE=Release)
set(script -P "${shuttle}/cmake/ShuttleTool.cmake")
set(
  configure
  "${CMAKE_COMMAND}"
  -S
  "${workspace}"
  -G
  Ninja
  -DCMAKE_BUILD_TYPE=Release
  "-DCMAKE_PROJECT_TOP_LEVEL_INCLUDES=${shuttle}/cmake/ShuttleProvider.cmake"
  "${plugin}"
)

function(run)
  execute_process(COMMAND ${ARGV} COMMAND_ERROR_IS_FATAL ANY)
endfunction()

function(expect_error reason)
  execute_process(COMMAND ${ARGN} RESULT_VARIABLE result ERROR_VARIABLE error OUTPUT_QUIET)
  string(REGEX REPLACE "[ \r\n\t]+" " " error "${error}")
  if(result STREQUAL "0" OR NOT error MATCHES "${reason}")
    message(FATAL_ERROR "Expected '${reason}', got ${result}: ${error}")
  endif()
endfunction()

function(check_cache expected)
  execute_process(COMMAND conan list "widget/1.0:*" --format=json OUTPUT_VARIABLE listing COMMAND_ERROR_IS_FATAL ANY)
  string(JSON revisions GET "${listing}" "Local Cache" "widget/1.0" revisions)
  string(JSON revision MEMBER "${revisions}" 0)
  string(JSON count LENGTH "${revisions}" "${revision}" packages)
  if(NOT count EQUAL expected)
    message(FATAL_ERROR "Expected ${expected} widget binaries, got ${listing}")
  endif()
endfunction()

function(prepare_home home)
  set(ENV{CONAN_HOME} "${home}")
  run(conan profile detect)
  run(conan remote disable "*")
  run(conan export "${work}/shared")
  foreach(version IN ITEMS 1.0 2.0)
    run(conan export "${work}/tool" "--version=${version}")
  endforeach()
  foreach(name IN ITEMS detail widget peer)
    run(conan export "${work}/recipe" "--name=${name}")
  endforeach()
endfunction()

prepare_home("${work}/home")
file(READ "${workspace}/workspace.json" manifest)
string(REPLACE "widget/1.0" "widget/1.1" mismatch "${manifest}")
file(WRITE "${workspace}/workspace.json" "${mismatch}")
expect_error("candidate version 1.0 does not match widget/1.1" ${tool} -DSHUTTLE_ACTION=PLAN ${script})
string(REPLACE "widget/1.0" "widget/1.0;--update" invalid "${manifest}")
file(WRITE "${workspace}/workspace.json" "${invalid}")
expect_error("expected a single exact reference" ${tool} -DSHUTTLE_ACTION=PLAN ${script})
file(WRITE "${workspace}/workspace.json" "${manifest}")
expect_error("does not support READ_ONLY" ${tool} -DSHUTTLE_CACHE_READ_ONLY=ON -DSHUTTLE_ACTION=PLAN ${script})

run(${tool} -DSHUTTLE_ACTION=PLAN ${script})
run(${tool} -DSHUTTLE_ACTION=CREATE ${script})
check_cache(0)
# Conan reports the local path of each Python requirement alongside its revision.
prepare_home("${work}/other home")
run(${tool} -DSHUTTLE_ACTION=VERIFY ${script})
check_cache(0)
expect_error("Missing binary|Missing prebuilt|missing binary" ${configure} -B "${work}/missing" -DSHUTTLE_OFFLINE=ON)
check_cache(0)

file(WRITE "${work}/stale/detail-config.cmake" "message(FATAL_ERROR \"Stale detail config loaded\")\n")
run(${configure} -B "${work}/fresh" "-Ddetail_DIR=${work}/stale")
run("${CMAKE_COMMAND}" --build "${work}/fresh")
check_cache(1)
run(conan remove "widget/1.0:*" -c)
check_cache(0)
run(${tool} -DSHUTTLE_ACTION=PREFETCH ${script})
check_cache(1)
run(${tool} -DSHUTTLE_ACTION=VERIFY -DSHUTTLE_OFFLINE=ON ${script})
run(${configure} -B "${work}/cached" -DSHUTTLE_OFFLINE=ON)
run("${CMAKE_COMMAND}" --build "${work}/cached")

function(check_revision_change recipe)
  file(COPY_FILE "${src}/${recipe}/conanfile.py" "${work}/${recipe}/conanfile.py")
  file(APPEND "${work}/${recipe}/conanfile.py" "\n    description = 'Revised recipe'\n")
  run(conan export "${work}/${recipe}" ${ARGN})
  expect_error("changed pin" ${tool} -DSHUTTLE_ACTION=VERIFY ${script})
  run(${tool} -DSHUTTLE_ACTION=UPDATE ${script})
  run(${tool} -DSHUTTLE_ACTION=VERIFY ${script})
endfunction()

check_revision_change(recipe --name=detail)
check_revision_change(tool --version=1.0)
check_revision_change(tool --version=2.0)
check_revision_change(shared)
