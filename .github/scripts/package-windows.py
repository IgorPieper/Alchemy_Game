"""Package the Windows release without any developer tools or player saves."""
from pathlib import Path
import hashlib
import shutil
import zipfile

ROOT = Path(__file__).resolve().parents[2]
ASSETS = ROOT / "release-assets"
ASSETS.mkdir(exist_ok=True)
archive = ASSETS / "IKE-Ultimate-Alchemy-3.0-Windows.zip"
readme = """IKE Ultimate Alchemy 3.0 - Basic Update

Windows 10/11 (64-bit)

PL: Rozpakuj cala paczke i uruchom IKE Ultimate Alchemy.exe.
Nie musisz instalowac Godota, Pythona ani dodatkowych bibliotek.
Gra zapisuje postep na Twoim komputerze. Eksport i import postepu
sa dostepne w Ustawieniach.
Gre czeka jeszcze wiele aktualizacji.

EN: Extract the entire archive and run IKE Ultimate Alchemy.exe.
No Godot, Python or additional runtime installation is required.
Progress is saved on your computer. Export and import are available
in Settings. Many more updates are coming.

Author: Igor Pieper
https://igorpieper.github.io
https://github.com/IgorPieper/Alchemy_Game/releases/tag/v3.0
"""
files = {
    "IKE Ultimate Alchemy.exe": ROOT / "builds/windows/Alchemy.exe",
    "LICENSE.txt": ROOT / "LICENSE.txt",
    "Godot-THIRD-PARTY-NOTICES.txt": ROOT / "licenses/Godot-THIRD-PARTY-NOTICES.txt",
}
with zipfile.ZipFile(archive, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as output:
    for name, path in files.items():
        output.write(path, name)
    output.writestr("README.txt", readme)
with zipfile.ZipFile(archive) as check:
    assert check.testzip() is None
    assert set(check.namelist()) == set(files) | {"README.txt"}
    for name, path in files.items():
        assert hashlib.sha256(check.read(name)).digest() == hashlib.sha256(path.read_bytes()).digest()
checksum = hashlib.sha256(archive.read_bytes()).hexdigest()
archive.with_suffix(".zip.sha256").write_text(checksum + "  " + archive.name + "\n", encoding="ascii")
print(f"RELEASE ARCHIVE: {archive.name}; {archive.stat().st_size} bytes; SHA256 {checksum}")
