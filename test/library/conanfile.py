import os
from typing import ClassVar

from conan import ConanFile
from conan.tools.files import save


class Library(ConanFile):
    options: ClassVar = {"doubled": [True, False], "note": [None, "ANY"]}
    default_options: ClassVar = {"doubled": False, "note": None}

    def requirements(self) -> None:
        if self.name == "widget":
            self.requires("detail/[>=1.0]", transitive_headers=True)

    def build_requirements(self) -> None:
        self.tool_requires("fixture-tool/1.0")

    def package(self) -> None:
        value = int(str(self.version).split(".")[0]) * (
            2 if self.options.doubled else 1
        )
        header = os.path.join(self.package_folder, "include", f"{self.name}.hpp")
        save(self, header, f"constexpr int {self.name} = {value};\n")
