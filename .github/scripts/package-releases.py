from pathlib import Path
import hashlib, json, zipfile

root = Path.cwd()
out = root / "release-assets"
out.mkdir(exist_ok=True)
for version in ["1.0", "2.0"]:
    files = {}
    if version == "1.0":
        for name in ["Alchemy-1.0.sb3", "Alchemy-1.0.html", "README.md", "LICENSE.txt"]:
            files[name] = (root / "scratch" / name).read_bytes()
        filename = "Alchemy-1.0-Scratch.zip"
    else:
        files["Alchemy-2.0.exe"] = (root / "dist/Alchemy-2.0.exe").read_bytes()
        for name in ["README.md", "LICENSE.txt"]:
            files[name] = (root / name).read_bytes()
        for folder in ["art", "data", "language", "logic", "styles", "utils", "tests", "Third-party licenses"]:
            for path in (root / folder).rglob("*"):
                if path.is_file() and "__pycache__" not in path.parts and path.suffix != ".pyc":
                    relative = path.relative_to(root).as_posix()
                    files[relative if folder == "Third-party licenses" else "Source/" + relative] = path.read_bytes()
        for name in ["main.py", "requirements.txt", "requirements-build.txt", "build-release.ps1", "app.ico"]:
            files["Source/" + name] = (root / name).read_bytes()
        filename = "Alchemy-2.0-Windows-Python.zip"
    manifest = "\n".join(hashlib.sha256(data).hexdigest() + "  " + name for name, data in sorted(files.items())) + "\n"
    files["SHA256SUMS.txt"] = manifest.encode()
    with zipfile.ZipFile(out / filename, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as archive:
        for name, data in sorted(files.items()):
            assert not name.endswith(".gd") and "project.godot" not in name
            archive.writestr("Alchemy-" + version + "/" + name, data)
    with zipfile.ZipFile(out / filename) as archive:
        assert archive.testzip() is None
    (out / (filename + ".sha256")).write_text(hashlib.sha256((out / filename).read_bytes()).hexdigest() + "  " + filename + "\n")
    print(filename, (out / filename).stat().st_size)
