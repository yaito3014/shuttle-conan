cmake_minimum_required(VERSION 3.24)
set(src "${CMAKE_CURRENT_LIST_DIR}")
string(RANDOM nonce)
set(work "${CMAKE_CURRENT_BINARY_DIR}/conanfile ${format} ${nonce}")
set(project "${work}/project")
set(conanfile "${project}/conanfile.${format}")
foreach(input IN ITEMS CMakeLists.txt main.cpp workspace.json conanfile.${format})
  file(COPY "${src}/conanfile/${input}" DESTINATION "${project}")
endforeach()
include("${src}/Common.cmake")

set(ENV{CONAN_HOME} "${work}/home")
run(conan profile detect)
run(conan remote disable "*")
foreach(version IN ITEMS 1.0 2.0)
  run(conan export "${src}/tool" "--version=${version}")
  run(
    conan
    export
    "${src}/library"
    --name=detail
    "--version=${version}"
  )
endforeach()
foreach(name IN ITEMS widget peer check)
  run(
    conan
    export
    "${src}/library"
    "--name=${name}"
    --version=1.0
  )
endforeach()

set(plugin "-DSHUTTLE_PLUGINS=${src}/../ShuttleConan.cmake")
set(cache "-DSHUTTLE_CACHE_DIR=${work}/cache")
set(
  tool
  "${CMAKE_COMMAND}"
  "${plugin}"
  "${cache}"
  "-DSHUTTLE_WORKSPACE=${project}"
  -DCMAKE_BUILD_TYPE=Release
)
set(script -P "${shuttle}/cmake/ShuttleTool.cmake")
set(plan ${tool} -DSHUTTLE_ACTION=PLAN ${script})
set(verify ${tool} -DSHUTTLE_ACTION=VERIFY ${script})
file(READ "${project}/workspace.json" workspace)
string(JSON workspace SET "${workspace}" backends conan conanfile "\"conanfile.${format}\"")
file(WRITE "${project}/workspace.json" "${workspace}")
file(READ "${conanfile}" recipe)

function(expect_workspace_error reason)
  string(JSON changed SET "${workspace}" ${ARGN})
  file(WRITE "${project}/workspace.json" "${changed}")
  expect_error("${reason}" ${plan})
  file(WRITE "${project}/workspace.json" "${workspace}")
endfunction()

set(candidate dependencies widget candidates 0)
expect_workspace_error("request a package by name for custom-widget" ${candidate} request [[{"reference": "widget/1.0"}]])
expect_workspace_error("request a package by name for custom-widget" ${candidate} request [[{"package": "widget/1.0"}]])
expect_workspace_error("add missing to .*conanfile.${format}" ${candidate} request [[{"package": "missing"}]])
expect_workspace_error("candidate version 1.1 does not match widget/1.0" ${candidate} version [["1.1"]])
expect_workspace_error("expected a single exact reference" backends conan "{}")
expect_workspace_error("conanfile must name a conanfile.txt or conanfile.py file" backends conan conanfile [["workspace.json"]])
expect_workspace_error("conanfile must name a conanfile.txt or conanfile.py file" backends conan conanfile [[true]])
expect_workspace_error("no conanfile at .*absent/conanfile.txt" backends conan conanfile [["absent/conanfile.txt"]])

run(${tool} -DSHUTTLE_ACTION=CREATE ${script})
file(WRITE "${conanfile}" "${recipe}\n# Does not affect the selection\n")
run(${verify})
string(REPLACE "detail/1.0" "detail/2.0" changed "${recipe}")
file(WRITE "${conanfile}" "${changed}")
expect_error("changed pin" ${verify})
file(WRITE "${conanfile}" "${recipe}")

run(
  conan
  lock
  create
  "${conanfile}"
  --lockfile=
  --build=missing
  "--lockfile-out=${work}/conan.lock"
)
run(
  conan
  export
  "${src}/library"
  --name=widget
  --version=1.1
)
expect_error("candidate version 1.0 does not match widget/1.1" ${verify})
file(COPY "${work}/conan.lock" DESTINATION "${project}")
run(${verify})
run(
  conan
  export
  "${src}/library"
  --name=unlocked
  --version=1.0
)
string(REPLACE "peer/1.0" "unlocked/1.0" changed "${recipe}")
file(WRITE "${conanfile}" "${changed}")
expect_error("unlocked/1.0' not in lockfile" ${verify})
file(WRITE "${conanfile}" "${recipe}")

set(build "${work}/build")
set(
  configure
  "${CMAKE_COMMAND}"
  -S
  "${project}"
  -G
  Ninja
  -DCMAKE_BUILD_TYPE=Release
  "-DCMAKE_PROJECT_TOP_LEVEL_INCLUDES=${shuttle}/cmake/ShuttleProvider.cmake"
  "${plugin}"
  "${cache}"
  -DSHUTTLE_OFFLINE=ON
)
expect_error("[Mm]issing binary|Missing prebuilt" ${configure} -B "${work}/missing")
run(${tool} -DSHUTTLE_ACTION=PREFETCH ${script})
run(${configure} -B "${build}")
run("${CMAKE_COMMAND}" --build "${build}")

foreach(input IN ITEMS "${conanfile}" "${project}/conan.lock")
  file(READ "${input}" contents)
  # Ninja compares timestamps, which can be coarse.
  execute_process(COMMAND "${CMAKE_COMMAND}" -E sleep 1)
  file(WRITE "${input}" "${contents}\n")
  execute_process(COMMAND "${CMAKE_COMMAND}" --build "${build}" OUTPUT_VARIABLE log COMMAND_ERROR_IS_FATAL ANY)
  if(NOT log MATCHES "Configured the conanfile consumer")
    message(FATAL_ERROR "Changing ${input} did not reconfigure the build: ${log}")
  endif()
endforeach()

file(GLOB contents RELATIVE "${project}" "${project}/*")
list(
  REMOVE_ITEM contents
  CMakeLists.txt
  main.cpp
  workspace.json
  workspace.lock.json
  conan.lock
  "conanfile.${format}"
)
if(contents)
  message(FATAL_ERROR "The backend wrote to the project: ${contents}")
endif()
