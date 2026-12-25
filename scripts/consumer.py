"""Build and use the packaged library in a separate, offline MoonBit module."""
from pathlib import Path
import shutil
import subprocess
import tempfile
import zipfile

root = Path(__file__).resolve().parents[1]
archive = root / "_build/publish/lyy12377-xcstrings_delta-0.2.0.zip"


def moon(directory, *args):
    subprocess.run(["moon", *args], cwd=directory, check=True)


moon(root, "package")
with tempfile.TemporaryDirectory(prefix="delta-consumer-") as temp:
    workspace = Path(temp)
    lib = workspace / "lib"
    app = workspace / "consumer"
    with zipfile.ZipFile(archive) as package:
        names = set(package.namelist())
        required = {"moon.mod", "moon.pkg", "README.md", "LICENSE",
                    "docs/API.md", "project.mbt", "internal/format/scan.mbt",
                    "docs/GIT.md", "docs/FORMAT_PARSER.md", "examples/basic/main.mbt", "fixtures/expected.json"}
        if not required <= names:
            raise RuntimeError(f"Missing release files: {required - names}")
        for name in names:
            path = Path(name)
            if (path.is_absolute() or ".." in path.parts or
                    any(part.startswith(".") for part in path.parts) or
                    path.suffix not in {".mbt", ".mbti", ".md", ".mod", ".pkg",
                                        ".xcstrings", ".json", ".mjs", ".py"} and name != "LICENSE"):
                raise RuntimeError(f"Unexpected release file: {name}")
        package.extractall(lib)
    app.mkdir()
    (app / "moon.mod").write_text(
        'name = "demo/consumer"\nversion = "0.1.0"\n'
        'import { "lyy12377/xcstrings_delta@0.2.0", }\n', encoding="utf8")
    for name in ("main.mbt", "moon.pkg"):
        shutil.copyfile(lib / "examples/basic" / name, app / name)
    moon(workspace, "work", "init", "lib", "consumer")
    moon(app, "run", ".")
    moon(app, "run", ".", "--target", "js")
print(f"PASS packaged public API ({len(names)} files)")
