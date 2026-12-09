$ErrorActionPreference = 'Stop'
$releaseRoot = $PSScriptRoot
python -m pip install -r "$releaseRoot/requirements.txt" -r "$releaseRoot/requirements-build.txt"
if ($LASTEXITCODE -ne 0) { throw 'Dependency installation failed' }
python -m PyInstaller --noconfirm --clean --onefile --windowed --name Alchemy-2.0 --paths "$releaseRoot" --add-data "$releaseRoot/art;art" --add-data "$releaseRoot/language;language" --add-data "$releaseRoot/data/combinations.json;data" --icon "$releaseRoot/app.ico" --distpath "$releaseRoot/dist" --workpath "$releaseRoot/.build" --specpath "$releaseRoot/.build" "$releaseRoot/main.py"
if ($LASTEXITCODE -ne 0) { throw 'Build failed' }
