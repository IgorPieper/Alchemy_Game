"""Download portable development tools into .tools; never install system-wide.

Run on Windows with Python 3.11+ and network access. Players do not need this.
"""
import argparse
import hashlib
import json
import re
import shutil
import urllib.request
import xml.etree.ElementTree as ET
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TOOLS = ROOT / '.tools'
VERSION = '4.7.2'
TEMPLATES = {
    'windows_debug_x86_64.exe', 'windows_release_x86_64.exe',
    'android_debug.apk', 'android_release.apk', 'android_source.zip', 'version.txt',
}


def fetch_json(url):
    request = urllib.request.Request(url, headers={'User-Agent': 'Alchemy-local-build'})
    with urllib.request.urlopen(request, timeout=60) as response:
        return json.load(response)


def download(url, filename, digest=None, algorithm='sha256'):
    path = TOOLS / filename
    if path.exists() and digest:
        with path.open('rb') as file:
            valid = hashlib.file_digest(file, algorithm).hexdigest() == digest
        if not valid:
            path.unlink()
    if not path.exists():
        print('Downloading', filename, flush=True)
        temporary = path.with_suffix(path.suffix + '.part')
        urllib.request.urlretrieve(url, temporary)
        if digest:
            with temporary.open('rb') as file:
                if hashlib.file_digest(file, algorithm).hexdigest() != digest:
                    raise RuntimeError('Download checksum mismatch: ' + filename)
        temporary.replace(path)
    return path


def unpack(archive, directory, selected=None):
    directory = directory.resolve()
    directory.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(archive) as source:
        for member in source.infolist():
            if selected and Path(member.filename).name not in selected:
                continue
            target = (directory / member.filename).resolve()
            if not target.is_relative_to(directory):
                raise RuntimeError('Invalid archive path')
            source.extract(member, directory)


def github_asset(asset):
    digest = asset.get('digest') or ''
    checksum = digest.split(':', 1)[1] if digest.startswith('sha256:') else None
    return download(asset['browser_download_url'], asset['name'], checksum)


def setup_godot():
    engine = TOOLS / f'godot/Godot_v{VERSION}-stable_win64.exe'
    templates_ready = all((TOOLS / 'templates' / name).exists() for name in TEMPLATES)
    if not engine.exists() or not templates_ready:
        release = fetch_json(f'https://api.github.com/repos/godotengine/godot/releases/tags/{VERSION}-stable')
        by_name = {asset['name']: asset for asset in release['assets']}
        if not engine.exists():
            unpack(github_asset(by_name[f'Godot_v{VERSION}-stable_win64.exe.zip']), TOOLS / 'godot')
        if not templates_ready:
            unpack(github_asset(by_name[f'Godot_v{VERSION}-stable_export_templates.tpz']), TOOLS, TEMPLATES)
    (TOOLS / 'godot/_sc_').touch()
    return engine


def setup_android():
    java_candidates = list((TOOLS / 'java').glob('jdk-17*'))
    if not java_candidates:
        release = fetch_json('https://api.github.com/repos/adoptium/temurin17-binaries/releases/latest')
        asset = next(a for a in release['assets'] if a['name'].startswith('OpenJDK17U-jdk_x64_windows_hotspot_') and a['name'].endswith('.zip'))
        unpack(github_asset(asset), TOOLS / 'java')
        java_candidates = list((TOOLS / 'java').glob('jdk-17*'))
    sdk = TOOLS / 'android-sdk'
    packages = {
        'platform-tools': sdk / 'platform-tools',
        'build-tools;36.1.0': sdk / 'build-tools/36.1.0',
        'platforms;android-36': sdk / 'platforms/android-36',
    }
    missing = {key: value for key, value in packages.items() if not value.exists()}
    if missing:
        url = 'https://dl.google.com/android/repository/'
        with urllib.request.urlopen(url + 'repository2-1.xml', timeout=60) as response:
            repository = ET.fromstring(response.read())
        for key, destination in missing.items():
            matches = [p for p in repository.findall('remotePackage') if p.get('path') == key]
            if not matches:
                raise RuntimeError('Android package unavailable: ' + key)
            archive = next(a for a in matches[-1].findall('./archives/archive') if a.findtext('host-os') in [None, 'windows'])
            complete = archive.find('complete')
            checksum = complete.find('checksum')
            filename = complete.findtext('url')
            path = download(url + filename, filename, checksum.text, checksum.get('type', 'sha1'))
            stage = TOOLS / ('unpack-' + key.replace(';', '-'))
            unpack(path, stage)
            children = list(stage.iterdir())
            if len(children) != 1:
                raise RuntimeError('Unexpected Android archive contents')
            source = children[0].resolve()
            destination = destination.resolve()
            if not source.is_relative_to(TOOLS) or not destination.is_relative_to(TOOLS):
                raise RuntimeError('Invalid SDK destination')
            destination.parent.mkdir(parents=True, exist_ok=True)
            shutil.move(str(source), str(destination))
    settings = TOOLS / 'godot/editor_data/editor_settings-4.7.tres'
    settings.parent.mkdir(parents=True, exist_ok=True)
    text = settings.read_text(encoding='utf-8') if settings.exists() else '[gd_resource type="EditorSettings" format=3]\n\n[resource]\n'
    for key, value in {'export/android/java_sdk_path': java_candidates[0], 'export/android/android_sdk_path': sdk}.items():
        line = f'{key} = "{value.as_posix()}"'
        pattern = '^' + re.escape(key) + ' = .*$'
        text = re.sub(pattern, lambda _: line, text, flags=re.M) if re.search(pattern, text, re.M) else text + '\n' + line + '\n'
    settings.write_text(text, encoding='utf-8')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--windows-only', action='store_true')
    args = parser.parse_args()
    TOOLS.mkdir(exist_ok=True)
    (TOOLS / '.gdignore').touch()
    setup_godot()
    if not args.windows_only:
        setup_android()
    print('Portable local tools ready. Run Uruchom.cmd or tools/Build.ps1.')


if __name__ == '__main__':
    main()
