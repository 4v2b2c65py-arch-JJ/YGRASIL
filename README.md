# YGRASIL

YGRASIL contains two separate game projects and runtimes:

- `VoxelGame_UnityProject` is the Unity voxel sandbox. It includes keyboard, gamepad, and touch controls, menus, save/load, chunk generation, a mining objective, and a composting loop.
- `Unreal/GodSlayer` is generated locally from an installed Unreal Engine template. Unity does not import or build Unreal content; the Unity menu has a separate action that launches the Unreal project.

### Build the Unity voxel game

Open `VoxelGame_UnityProject` with Unity `2022.3.24f1` and build it using Unity's Build Settings. In the main menu, **Start Game** loads the voxel scene. **Launch God Slayer** starts the separate Unreal Editor workflow on Windows.

For a standalone Unity build, set the `DENGRAM_ROOT` environment variable to this repository's root folder so the launcher can locate `scripts\launch-god-slayer.ps1`.

### Create and build the Unreal God Slayer starter project

Install Unreal Engine through Epic Games Launcher and install Visual Studio's C++ game-development workload. From the repository root, run:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\setup-unreal.ps1
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\build-god-slayer.ps1
```

Setup uses the installed engine's `TP_ThirdPerson` template and creates `Unreal\GodSlayer\GodSlayer.uproject` without overwriting an existing project. If more than one Unreal Engine installation is detected, set `EngineVersion` or `EngineRoot` in `config\unreal-setup.json`; use `TemplatePath` there if the installed template has a different location. The project includes the generic `LeviathanHttpBridge` plugin, but no service URL, credentials, or game-specific request schema is assumed.

The generated project is an Unreal template foundation, not a finished God Slayer game: the God Slayer world, story, custom characters, gameplay, and licensed art assets still need to be supplied and developed. The Unity project remains independently playable and buildable.

### Screenshots

#### World

<p align="center">
  <img src="/VoxelGame_Screenshots/screen%20v1.1.jpg" alt="Voxel world showcase" width="48%">
  <img src="/VoxelGame_Screenshots/screen%20base.png" alt="Voxel world base scene" width="48%">
  <img src="/VoxelGame_Screenshots/screen%20lighting.png" alt="Voxel world lighting showcase" width="48%">
</p>

#### Android

<p align="center">
  <img src="/VoxelGame_Screenshots/screen%20android%20v.1.1.2.jpg" alt="Android gameplay screenshot" width="32%">
  <img src="/VoxelGame_Screenshots/screen_android_1.jpg" alt="Android gameplay screenshot 1" width="32%">
  <img src="/VoxelGame_Screenshots/screen_android_2.jpg" alt="Android gameplay screenshot 2" width="32%">
  <img src="/VoxelGame_Screenshots/screen_android_3.jpg" alt="Android gameplay screenshot 3" width="32%">
  <img src="/VoxelGame_Screenshots/screen_android_4.jpg" alt="Android gameplay screenshot 4" width="32%">
  <img src="/VoxelGame_Screenshots/screen_android_5.jpg" alt="Android gameplay screenshot 5" width="32%">
</p>

#### Gameplay preview

<p align="center">
  <img src="/VoxelGame_Screenshots/voxelgame%20v1.1.gif" alt="Voxel game gameplay preview" width="960">
</p>
