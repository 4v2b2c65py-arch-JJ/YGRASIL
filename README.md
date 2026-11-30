# YGRASIL

YGRASIL contains two independent game projects. Clone the GitHub repository to a local drive, then choose the engine workflow you want; Unity does not build Unreal content, and Unreal does not build the Unity game.

- `VoxelGame_UnityProject` is the Unity voxel sandbox, with menus, chunk generation, save/load, a 10-block mining objective, and a composting loop.
- `Unreal\GodSlayer` is generated locally from an installed Unreal Engine Third Person template. It is not included in the clone because the setup script creates it on the user's machine.

This guide covers Windows 10/11 and PowerShell. Run repository commands from the cloned repository root unless a step says otherwise.

### Before you start

For the Unity game, install:

- Git for Windows.
- Unity Hub and Unity Editor `2022.3.24f1` (the version recorded by the project). Sign in to Unity Hub and activate a valid Unity Editor license before opening the project.
- The Unity Windows Build Support module for the desktop target you want to produce.

For the Unreal starter project, also install:

- Unreal Engine through Epic Games Launcher. Install the engine version you intend to use and its Third Person template.
- Visual Studio 2022 with the C++ game-development workload, MSVC toolchain, and a Windows SDK. Unreal's first C++ project build needs these tools.

Unity licensing is handled through Unity Hub. Signing into Epic Games Launcher provides access to Unreal Engine, not a Unity license.

### 1. Clone the GitHub source to a local drive

Choose a writable folder for the source checkout. The example uses `C:\src\YGRASIL`; replace it with your own local path if desired. In PowerShell:

```powershell
$repo = 'C:\src\YGRASIL'
New-Item -ItemType Directory -Path (Split-Path -Parent $repo) -Force | Out-Null
git clone https://github.com/4v2b2c65py-arch-JJ/YGRASIL.git $repo
Set-Location $repo
git status --short --branch
```

The final command should show the `main` branch and no local changes. If you already cloned the repository, use `Set-Location 'C:\path\to\your\YGRASIL'` instead. Do not run `git init` or add another `origin` remote in a normal clone; `git clone` already sets up the repository and its remote.

The key paths below are relative to that local checkout:

```text
YGRASIL\
  VoxelGame_UnityProject\       Unity project to open in Unity Hub
  Plugins\LeviathanHttpBridge\ Unreal plugin copied into the generated project
  config\unreal-setup.json      Per-machine Unreal project/build settings
  scripts\                      Unreal setup, launch, and packaging scripts
  tests\setup-unreal-smoke.ps1  Offline setup-script smoke test
```

### 2. Open and build the Unity voxel game

1. Open Unity Hub and choose **Add** / **Add project from disk**.
2. Select the local folder `C:\src\YGRASIL\VoxelGame_UnityProject` (substitute your clone location), not the repository root.
3. If Hub asks for an editor version, install and open the project with `2022.3.24f1`. Let Unity finish importing assets and resolving packages before entering Play mode.
4. Open the project menu scene at `Assets\VoxelGame\Core\Scenes\Menu.unity` if it is not already open, then press **Play**. Choose **Start Game** in the menu to enter the voxel scene.
5. To build a standalone desktop game, select **File > Build Settings**, confirm the Menu and Game scenes are enabled under **Scenes In Build**, select the target platform, use **Switch Platform** if needed, and choose **Build**. Save the build to a separate folder such as `C:\Builds\YGRASIL-Unity` rather than inside the Unity project.

In the game, use the on-screen controls and HUD as the source of truth for the configured keyboard/gamepad bindings. A quick feature check is to mine 10 blocks and confirm the objective counter completes. For composting, harvest leaves or grass until the HUD shows five plant-matter units, press `C` (or right-stick click) to start composting, wait for the eight-second curing timer, then aim at a dirt block and press the same control to apply fertilizer.

The Unity menu also has **Launch God Slayer**, which starts the separate Unreal Editor workflow on Windows. If you launch a standalone Unity build from outside the source checkout, set `DENGRAM_ROOT` to the checkout folder in the PowerShell window that starts the game so the menu can locate the launcher script:

```powershell
$env:DENGRAM_ROOT = 'C:\src\YGRASIL'
```

### 3. Configure and generate the Unreal God Slayer starter project

Open PowerShell and change to the local repository root:

```powershell
Set-Location 'C:\src\YGRASIL'
```

The defaults in `config\unreal-setup.json` are suitable when one Epic-installed Unreal Engine is discoverable and its `TP_ThirdPerson` template is installed. If you have multiple engine versions or the engine is installed in a nonstandard location, edit that file before setup:

| Setting | What to set |
| --- | --- |
| `EngineVersion` | Optional engine version, such as `5.4`; set it when more than one installed version is detected. |
| `EngineRoot` | Optional absolute path to the Unreal installation, such as `C:\Program Files\Epic Games\UE_5.4`; use it if automatic discovery fails or you need to choose a specific installation. |
| `TemplatePath` | Optional path to the directory containing the installed `TP_ThirdPerson` template when it is not under the engine's `Templates` directory. This path is resolved relative to `EngineRoot`. |
| `ProjectPath` | Where the generated `.uproject` will live. The default is `..\Unreal\GodSlayer\GodSlayer.uproject`, relative to the `config` folder. |
| `Map` | Leave empty to package all project maps, or set a map when you want to package only a specific one. |
| `ArchiveDirectory` | Package output folder. The default resolves to `Builds\GodSlayer` under the repository root. |

Keep machine-specific paths local; do not commit a personal `EngineRoot` or other local-only setting unless the team intentionally wants that shared configuration. First run a non-writing check, then generate the project:

```powershell
.\scripts\setup-unreal.ps1 -DryRun
.\scripts\setup-unreal.ps1
```

The setup script detects the engine, copies the installed Third Person template, renames it to `GodSlayer`, and adds/enables `LeviathanHttpBridge`. It creates `Unreal\GodSlayer\GodSlayer.uproject` locally and will not overwrite a non-empty destination. If the template cannot be found, install it through the engine setup or create a Third Person C++ project in Unreal Editor and point `ProjectPath` at its `.uproject`; `TemplatePath` can select an alternate installed template folder.

Now start the generated project:

```powershell
.\scripts\launch-god-slayer.ps1
```

The first Unreal launch may prompt to compile project modules or regenerate Visual Studio project files. Allow the build to finish, open the generated project, and use **Play** in Unreal Editor to check the template map. If Unreal reports missing C++ build tools, install the Visual Studio workload and Windows SDK listed above, then retry.

### 4. Package a Windows Unreal build

Preview the exact Unreal Automation Tool command before packaging:

```powershell
.\scripts\build-god-slayer.ps1 -DryRun
```

If the preview is correct, run:

```powershell
.\scripts\build-god-slayer.ps1
```

The script uses Unreal Automation Tool to build, cook, stage, and archive a Win64 Development build. With the default settings, output goes to `Builds\GodSlayer` under your local repository. The Unreal installation must include Automation Tool and the required C++ build components. If you only want a particular map, set `Map` in `config\unreal-setup.json` before running the build.

### 5. Validate your local setup

Run the repository's offline Unreal setup smoke test from the repository root:

```powershell
.\tests\setup-unreal-smoke.ps1
```

It uses a synthetic engine layout to check project generation, plugin installation, rerun safety, overwrite refusal, and the packaging dry-run. It does **not** prove that your installed Unreal Editor can compile/package the game; verify that separately by launching the project and running the real packaging command. For Unity, use the Editor Play mode and create a local desktop build as described above.

Common fixes:

- **Unreal Engine not detected:** set `EngineRoot` to the installed engine folder or set `EngineVersion` in `config\unreal-setup.json`.
- **Multiple engine versions detected:** set `EngineVersion` (and, if needed, `EngineRoot`) so the scripts select one installation.
- **Third Person template not found:** install the template or set `TemplatePath` to the directory containing its `.uproject` file.
- **Project destination already contains files:** do not delete user data to make setup pass. Set `ProjectPath` to a new empty folder or point it at the intended existing `.uproject`.
- **Unity opens with a version/license error:** use Unity `2022.3.24f1` and activate the Editor in Unity Hub.

### What this source currently provides

The Unity voxel game is independently playable and buildable. The generated Unreal project is an Unreal Third Person template foundation plus a generic HTTP bridge plugin; it is **not** a finished God Slayer game. God Slayer-specific maps, story, characters, gameplay, art, and any service integration still need to be created. No machine-learning model, training pipeline, or ML action system is included in this repository at present.

#### Local build action checklist

- [ ] Install Git, the required Unity Editor, and/or Unreal Engine plus Visual Studio C++ tools for the engine(s) you plan to use.
- [ ] Clone YGRASIL and open PowerShell at the cloned repository root.
- [ ] Open `VoxelGame_UnityProject` in Unity Hub, enter Play mode, and make a local Unity build.
- [ ] For Unreal, configure `config\unreal-setup.json`, run setup dry-run, then generate and launch the project.
- [ ] Run the Unreal smoke test, preview the package command, and package Win64 when the real project is ready.
- [ ] Add and test the God Slayer-specific content before presenting the Unreal starter as a complete game.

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
