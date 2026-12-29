import os

from conan import ConanFile
from conan.tools.files import save


class Fixture(ConanFile):
    version = "1.0"
    package_type = "header-library"
    python_requires = "fixture-shared/1.0"

    def build_requirements(self) -> None:
        if self.name in ("detail", "widget"):
            self.tool_requires("fixture-tool/1.0")
        elif self.name == "peer":
            self.tool_requires("fixture-tool/2.0")

    def requirements(self) -> None:
        if self.name == "widget":
            self.requires("detail/1.0", transitive_headers=True)
            self.requires("peer/1.0", transitive_headers=True)

    def package(self) -> None:
        header = os.path.join(self.package_folder, "include", f"{self.name}.hpp")
        save(self, header, f"constexpr int {self.name} = 21;\n")
