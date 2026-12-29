from typing import ClassVar

from conan import ConanFile
from conan.errors import ConanException


class Consumer(ConanFile):
    default_options: ClassVar = {"widget/*:doubled": True, "widget/*:note": "a b;c"}

    def requirements(self) -> None:
        self.requires("widget/[>=1.0 <2]")
        self.requires("detail/1.0", override=True)
        self.requires("peer/1.0")

    def build_requirements(self) -> None:
        self.test_requires("check/1.0")
        self.tool_requires("fixture-tool/2.0")

    def generate(self) -> None:
        raise ConanException("The backend ran generate()")
