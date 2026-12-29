# shuttle-conan

A Conan 2 backend for [Shuttle](https://github.com/yaito3014/shuttle).
Shuttle selects the dependencies and asks Conan to install them. Consumers
use ordinary CMake `find_package()` and `target_link_libraries()` calls.

## Try it with fmt

Use CMake 3.24 or newer, Shuttle v0.6.4, Conan 2 (tested with 2.36.0),
a C++ compiler and a single-config generator such as Ninja. Put `shuttle`
and `conan` on PATH. If you have no Conan profile yet, run
`conan profile detect` and check that the compiler and ABI match your build.

Save this `workspace.json` beside your project's `CMakeLists.txt`.

```json
{
  "$schema": "https://yaito3014.github.io/shuttle/latest/workspace-v2.json",
  "schema_version": 2,
  "dependencies": {
    "fmt": {
      "candidates": [
        {
          "kind": "backend",
          "backend": "conan",
          "version": "11.2.0",
          "request": {"reference": "fmt/11.2.0"}
        }
      ]
    }
  }
}
```

For an existing target named `app`, add the following after `add_executable`.

```cmake
find_package(fmt CONFIG REQUIRED)
target_link_libraries(app PRIVATE fmt::fmt)
```

Pass the absolute path to your trusted copy of the plugin.

```sh
plugin=/path/to/shuttle-conan/ShuttleConan.cmake
shuttle configure -B build -G Ninja -DCMAKE_BUILD_TYPE=Release "-DSHUTTLE_PLUGINS=$plugin"
cmake --build build
```

Shuttle resolves all selected Conan requests together. The first compatible
`find_package()` triggers one `conan install --build=missing` for the batch.
Conan downloads available binaries, builds missing ones, and generates
CMakeDeps configs under the build directory. Only use trusted recipes and
profiles. Conan can run recipe code even during graph resolution.

## Profiles and package names

Use an exact `name/version` or `name/version@user/channel` reference. A
candidate's optional `version` must match the reference exactly. The
workspace dependency name must match the CMakeDeps config package name.
Set `target` on the dependency if it differs from `Name::Name`.

Conan uses its default profiles unless you specify named profiles in the
top-level workspace settings, for example
`"backends": {"conan": {"host_profile": "linux-gcc", "build_profile": "default"}}`.
The plugin passes `CMAKE_BUILD_TYPE` to the host profile. Keep that setting
and the profiles consistent across commands. Use a separate build tree for
each configuration.

## Use a conanfile

If your project already has a `conanfile.txt` or `conanfile.py`, name it in
the backend settings. A relative path starts at the file that declares the
setting and needs Shuttle v0.6.6.

```json
{
  "schema_version": 2,
  "backends": {"conan": {"conanfile": "conanfile.txt"}},
  "dependencies": {
    "fmt": {
      "candidates": [
        {"kind": "backend", "backend": "conan", "request": {"package": "fmt"}}
      ]
    }
  }
}
```

The conanfile then selects packages, versions and options, including version
ranges and overrides. The workspace maps CMake package names to those
packages. Requests name a `package` instead of a `reference`.

- Add every requested package to the conanfile. The backend installs the
  whole graph, including tool and test requirements, but only packages mapped
  in the workspace are available through `find_package()`. Tools are not
  added to the build's `PATH`.
- A `conan.lock` beside the conanfile applies, and must cover every
  requirement.
- The backend reads the dependency graph and installs it without the
  conanfile. It ignores `generate()`, `[generators]` and `[layout]`, so CMake
  names changed in `generate()` do not apply. Other code in a `conanfile.py`
  runs while Conan resolves the graph.
- Changes to the conanfile or `conan.lock` reconfigure the build. Configure
  again after adding a `conan.lock` or changing another file that a
  `conanfile.py` reads.
- The backend keeps the resolved Conan lockfile in `SHUTTLE_CACHE_DIR`.
  Without that setting, script commands such as `shuttle lock` use
  `_shuttle/cache` in the current directory.

## Lock and prefetch

Run these optional commands from the workspace root. Script commands need
the plugin path on each invocation.

```sh
shuttle plan -DCMAKE_BUILD_TYPE=Release "-DSHUTTLE_PLUGINS=$plugin"
shuttle lock -DCMAKE_BUILD_TYPE=Release "-DSHUTTLE_PLUGINS=$plugin"
shuttle verify -DCMAKE_BUILD_TYPE=Release "-DSHUTTLE_PLUGINS=$plugin"
shuttle prefetch -DCMAKE_BUILD_TYPE=Release "-DSHUTTLE_PLUGINS=$plugin"
shuttle configure -B offline -G Ninja -DCMAKE_BUILD_TYPE=Release -DSHUTTLE_OFFLINE=ON "-DSHUTTLE_PLUGINS=$plugin"
```

Planning and verification use `conan graph info`. They may fetch recipes.
Prefetch installs packages without creating CMake targets. Offline mode
uses `--no-remote --build=never` and requires cached packages. Read-only
cache mode is unsupported because Conan can update cache metadata.

Shuttle fingerprints the resolved recipe revisions, package IDs and host
settings, including transitive packages and private build tools. Each
package's fingerprint includes its resolved `python_requires` revisions.
A binary revision may only exist after the first build, so the lock does
not pin binary contents. The plugin ignores ambient `conan.lock` files
unless the workspace uses a [conanfile](#use-a-conanfile), and checks the
graph returned by installation against the planned graph.

## Run the integration test

Point `SHUTTLE_ROOT` at a Shuttle v0.6.6 checkout or its installed
`share/Shuttle` directory. The test uses an isolated Conan home, disables
remotes and exports local recipes. It requires Ninja.

```sh
cmake -S . -B build -DSHUTTLE_ROOT=/path/to/shuttle
ctest --test-dir build --output-on-failure
```
