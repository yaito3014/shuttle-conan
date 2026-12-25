# shuttle-conan

A Conan 2 backend for [Shuttle](https://github.com/yaito3014/shuttle).
Shuttle selects the dependencies and asks Conan to install them. Consumers
use ordinary CMake `find_package()` and `target_link_libraries()` calls.
