[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Write-SmokeFile {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string]$Content
    )

    $parentDirectory = Split-Path -Parent $Path
    if (-not (Test-Path -LiteralPath $parentDirectory -PathType Container)) {
        New-Item -ItemType Directory -Path $parentDirectory -Force | Out-Null
    }
    [System.IO.File]::WriteAllText($Path, $Content, [System.Text.UTF8Encoding]::new($false))
}

$repositoryRoot = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$setupScript = Join-Path $repositoryRoot 'scripts\setup-unreal.ps1'
$buildScript = Join-Path $repositoryRoot 'scripts\build-god-slayer.ps1'
$pluginPath = Join-Path $repositoryRoot 'Plugins\LeviathanHttpBridge'
$testRoot = Join-Path $PSScriptRoot ('.setup-smoke-' + [guid]::NewGuid().ToString('N'))

try {
    $engineRoot = Join-Path $testRoot 'FakeEngine'
    $templateRoot = Join-Path $engineRoot 'Templates\TP_ThirdPerson'
    Write-SmokeFile -Path (Join-Path $engineRoot 'Engine\Build\Build.version') -Content '{"MajorVersion":5,"MinorVersion":4,"PatchVersion":4}'
    Write-SmokeFile -Path (Join-Path $engineRoot 'Engine\Binaries\Win64\UnrealEditor.exe') -Content 'fake editor marker'
    Write-SmokeFile -Path (Join-Path $engineRoot 'Engine\Build\BatchFiles\RunUAT.bat') -Content '@echo off'
    Write-SmokeFile -Path (Join-Path $templateRoot 'TP_ThirdPerson.uproject') -Content '{"FileVersion":3,"EngineAssociation":"","Modules":[{"Name":"TP_ThirdPerson","Type":"Runtime","LoadingPhase":"Default"}],"Plugins":[]}'
    Write-SmokeFile -Path (Join-Path $templateRoot 'Config\DefaultEngine.ini') -Content '[EngineSettings]\nGameDefaultMap=/Game/ThirdPerson/Maps/ThirdPersonMap'
    Write-SmokeFile -Path (Join-Path $templateRoot 'Content\ThirdPerson\Maps\ThirdPersonMap.umap') -Content 'fake map marker'
    Write-SmokeFile -Path (Join-Path $templateRoot 'Source\TP_ThirdPerson\TP_ThirdPerson.Build.cs') -Content 'public class TP_ThirdPerson : ModuleRules { }'
    Write-SmokeFile -Path (Join-Path $templateRoot 'Source\TP_ThirdPerson.Target.cs') -Content 'public class TP_ThirdPersonTarget : TargetRules { }'

    $projectPath = Join-Path $testRoot 'Generated\SmokeGame\SmokeGame.uproject'
    $configuration = [ordered]@{
        ProjectName = 'SmokeGame'
        ProjectPath = $projectPath
        TemplateName = 'TP_ThirdPerson'
        TemplatePath = $templateRoot
        EngineVersion = ''
        EngineRoot = ''
        PluginName = 'LeviathanHttpBridge'
        PluginPath = $pluginPath
        PackagePlatform = 'Win64'
        BuildConfiguration = 'Development'
        Map = ''
        ArchiveDirectory = (Join-Path $testRoot 'Build')
    }
    $configPath = Join-Path $testRoot 'unreal-setup.json'
    Write-SmokeFile -Path $configPath -Content (ConvertTo-Json -InputObject $configuration -Depth 10)

    & $setupScript -ConfigPath $configPath -EngineRoot $engineRoot -DryRun
    if (Test-Path -LiteralPath $projectPath) {
        throw 'Dry run created the Unreal project unexpectedly.'
    }

    & $setupScript -ConfigPath $configPath -EngineRoot $engineRoot
    if (-not (Test-Path -LiteralPath $projectPath -PathType Leaf)) {
        throw 'Setup did not create the configured .uproject file.'
    }

    $projectDescriptor = [System.IO.File]::ReadAllText($projectPath) | ConvertFrom-Json -ErrorAction Stop
    if ($projectDescriptor.EngineAssociation -ne '5.4') {
        throw "Expected EngineAssociation 5.4, found '$($projectDescriptor.EngineAssociation)'."
    }
    if ($projectDescriptor.Modules[0].Name -ne 'SmokeGame') {
        throw 'Setup did not rename the template project module in the .uproject descriptor.'
    }
    $generatedBuildFile = Join-Path (Split-Path -Parent $projectPath) 'Source\SmokeGame\SmokeGame.Build.cs'
    if (-not (Test-Path -LiteralPath $generatedBuildFile -PathType Leaf) -or
        [System.IO.File]::ReadAllText($generatedBuildFile) -notmatch 'class SmokeGame') {
        throw 'Setup did not rename template C# source files and module identifiers.'
    }
    $pluginEntries = @($projectDescriptor.Plugins | Where-Object { $_.Name -eq 'LeviathanHttpBridge' -and $_.Enabled -eq $true })
    if ($pluginEntries.Count -ne 1) {
        throw 'Setup did not enable the LeviathanHttpBridge plugin exactly once.'
    }
    $projectPlugin = Join-Path (Split-Path -Parent $projectPath) 'Plugins\LeviathanHttpBridge\LeviathanHttpBridge.uplugin'
    if (-not (Test-Path -LiteralPath $projectPlugin -PathType Leaf)) {
        throw 'Setup did not copy the plugin into the generated project.'
    }

    $markerPath = Join-Path (Split-Path -Parent $projectPath) 'user-data.marker'
    Write-SmokeFile -Path $markerPath -Content 'keep this file'
    $descriptorHash = (Get-FileHash -LiteralPath $projectPath -Algorithm SHA256).Hash
    & $setupScript -ConfigPath $configPath -EngineRoot $engineRoot
    if ([System.IO.File]::ReadAllText($markerPath) -ne 'keep this file') {
        throw 'Rerunning setup changed user data in the existing project.'
    }
    if ((Get-FileHash -LiteralPath $projectPath -Algorithm SHA256).Hash -ne $descriptorHash) {
        throw 'Rerunning setup rewrote an already-correct project descriptor.'
    }

    & $buildScript -ConfigPath $configPath -EngineRoot $engineRoot -DryRun
    if (Test-Path -LiteralPath (Join-Path $testRoot 'Build')) {
        throw 'Build dry run created the archive directory unexpectedly.'
    }

    $conflictDirectory = Join-Path $testRoot 'Conflict'
    New-Item -ItemType Directory -Path $conflictDirectory -Force | Out-Null
    $conflictMarker = Join-Path $conflictDirectory 'keep.txt'
    Write-SmokeFile -Path $conflictMarker -Content 'do not overwrite'
    $conflictConfiguration = [ordered]@{}
    foreach ($key in $configuration.Keys) {
        $conflictConfiguration[$key] = $configuration[$key]
    }
    $conflictConfiguration.ProjectName = 'Conflict'
    $conflictConfiguration.ProjectPath = Join-Path $conflictDirectory 'Conflict.uproject'
    $conflictConfigPath = Join-Path $testRoot 'conflict-setup.json'
    Write-SmokeFile -Path $conflictConfigPath -Content (ConvertTo-Json -InputObject $conflictConfiguration -Depth 10)
    $conflictRejected = $false
    try {
        & $setupScript -ConfigPath $conflictConfigPath -EngineRoot $engineRoot
    }
    catch {
        $conflictRejected = $_.Exception.Message -match 'already contains files'
        if (-not $conflictRejected) {
            throw
        }
    }
    if (-not $conflictRejected -or [System.IO.File]::ReadAllText($conflictMarker) -ne 'do not overwrite') {
        throw 'Setup did not safely reject the occupied project destination.'
    }

    Write-Host 'Unreal setup smoke test passed.'
}
finally {
    if (Test-Path -LiteralPath $testRoot -PathType Container) {
        Remove-Item -LiteralPath $testRoot -Recurse -Force
    }
}