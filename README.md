# IKE Ultimate Alchemy 3.1

A Windows alchemy game by Igor Pieper, built with Godot 4.7.2.

Download the ready-to-play Windows ZIP from [Releases](https://github.com/IgorPieper/Alchemy_Game/releases/tag/v3.1), extract it and run **IKE Ultimate Alchemy.exe**. No engine or additional runtime installation is needed.

Version 3.1 adds new elements and recipes, three challenges, challenge rewards, achievement requirements and collection completion achievements. It also improves keyboard search, browsing, responsiveness and the developer tools. Many more updates are coming.

The game supports English and Polish, local progress, progress import/export, achievements, undo and category-based recipes. Android is still in development; this release is for Windows 10/11, 64-bit.

## Build from source on Windows

Install Python for the development tools, then run:

```powershell
python tools/setup.py --windows-only
./tools/Build.ps1 -Target Windows
./tools/Test.ps1
```

The portable build is written to `builds/windows/Alchemy.exe`. Generated engine files, personal progress and development tools are not included in this repository snapshot.

[Author and more projects](https://igorpieper.github.io) · [Support development](https://igorpieper.github.io/#support)
