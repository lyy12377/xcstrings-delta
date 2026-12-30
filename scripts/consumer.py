"""Build and use the packaged library in a separate, offline MoonBit module."""
import json
from pathlib import Path, PurePosixPath
import re
import shutil
import stat
import subprocess
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[1]
REQUIRED = {
    "moon.mod", "moon.pkg", "README.md", "LICENSE", "docs/API.md", "docs/GIT.md",
    "docs/FORMAT_PARSER.md", "docs/UNICODE-LICENSE.txt", "project.mbt",
    "coverage.mbt", "report_v2.mbt", "plural_data.mbt",
    "internal/format/scan.mbt", "examples/basic/main.mbt", "fixtures/expected.json",
    "fixtures/coverage/base.xcstrings", "fixtures/coverage/head.xcstrings",
}
EXTENSIONS = {".mbt", ".mbti", ".md", ".mod", ".pkg", ".xcstrings", ".json", ".mjs", ".py"}


def metadata(text):
    def read(key, value_pattern):
        matches = re.findall(rf'^\s*{key}\s*=\s*("(?:[^"\\]|\\.)*")\s*$', text, re.M)
        if len(matches) != 1:
            raise ValueError(f"Expected exactly one {key} in moon.mod")
        value = json.loads(matches[0])
        if not re.fullmatch(value_pattern, value):
            raise ValueError(f"Invalid {key} in moon.mod: {value!r}")
        return value

    return (
        read("name", r"[a-zA-Z0-9_-]+/[a-zA-Z0-9_-]+"),
        read("version", r"\d+\.\d+\.\d+(?:-[a-zA-Z0-9.-]+)?(?:\+[a-zA-Z0-9.-]+)?"),
    )


def moon(directory, *args):
    subprocess.run(["moon", *args], cwd=directory, check=True)


def validate_and_extract(archive, lib, expected_metadata):
    with zipfile.ZipFile(archive) as package:
        entries = package.infolist()
        names = set(package.namelist())
        if len(names) != len(entries):
            raise RuntimeError("Duplicate entries in package")
        if not REQUIRED <= names:
            raise RuntimeError(f"Missing release files: {REQUIRED - names}")
        for entry in entries:
            name = entry.filename
            path = PurePosixPath(name)
            if (
                path.is_absolute() or "\\" in name or ":" in name
                or ".." in path.parts or not path.parts or path.parts[0] == "web"
                or any(part.startswith(".") for part in path.parts)
                or stat.S_ISLNK(entry.external_attr >> 16)
                or (path.suffix not in EXTENSIONS and name not in {"LICENSE", "docs/UNICODE-LICENSE.txt"})
            ):
                raise RuntimeError(f"Unexpected release file: {name}")
        if metadata(package.read("moon.mod").decode("utf8")) != expected_metadata:
            raise RuntimeError("Packaged module metadata does not match the source")
        package.extractall(lib)
    return len(names)


def main():
    name, version = metadata((ROOT / "moon.mod").read_text(encoding="utf8"))
    filename = f"{name.replace('/', '-')}-{version}.zip"
    # Build in a fresh target. Keep the consumer workspace outside the source
    # tree so Moon cannot discover its moon.work as part of the source module.
    target = ROOT / "_build"
    target.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="delta-package-", dir=target) as build, \
         tempfile.TemporaryDirectory(prefix="delta-consumer-") as temp:
        workspace = Path(temp)
        moon(ROOT, "package", "--frozen", "--target-dir", build)
        archive = Path(build) / "publish" / filename
        lib = workspace / "lib"
        count = validate_and_extract(archive, lib, (name, version))
        app = workspace / "consumer"
        app.mkdir()
        (app / "moon.mod").write_text(
            'name = "demo/consumer"\nversion = "0.1.0"\n'
            f'import {{ "{name}@{version}", }}\n', encoding="utf8",
        )
        (app / "moon.pkg").write_text(
            f'import {{ "{name}" @delta, }}\npkgtype(kind: "executable")\n', encoding="utf8",
        )
        shutil.copyfile(lib / "examples/basic/main.mbt", app / "main.mbt")
        moon(workspace, "work", "init", "lib", "consumer")
        moon(app, "run", ".")
        moon(app, "run", ".", "--target", "js")
        output = target / "publish" / filename
        output.parent.mkdir(exist_ok=True)
        archive.replace(output)
    print(f"PASS packaged public API ({count} files): {output}")


if __name__ == "__main__":
    main()
