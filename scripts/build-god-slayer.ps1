[CmdletBinding()]
param(
    [string]$ConfigPath = (Join-Path $PSScriptRoot '..\config\unreal-setup.json'),
    [string]$ProjectPath,
    [string]$EngineRoot,
    [switch]$DryRun
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'unreal-common.ps1')

$resolvedConfigPath = (Resolve-Path -LiteralPath $ConfigPath -ErrorAction Stop).Path
$configDirectory = Split-Path -Parent $resolvedConfigPath
$config = Read-DengramConfig -Path $resolvedConfigPath
$resolvedProjectPath = Resolve-GodSlayerProjectPath -OverridePath $ProjectPath -Configuration $config -ConfigDirectory $configDirectory
if (-not (Test-Path -LiteralPath $resolvedProjectPath -PathType Leaf)) {
    throw "God Slayer project was not found at '$resolvedProjectPath'. Run scripts\setup-unreal.ps1 first."
}

$configuredEngineRoot = $EngineRoot
if ([string]::IsNullOrWhiteSpace($configuredEngineRoot)) {
    $configuredEngineRoot = [string](Get-DengramValue -Object $config -Name 'EngineRoot')
}
$engine = Select-UnrealEngine `
    -EngineRoot $configuredEngineRoot `
    -EngineVersion ([string](Get-DengramValue -Object $config -Name 'EngineVersion')) `
    -BaseDirectory $configDirectory
if (-not (Test-Path -LiteralPath $engine.UAT -PathType Leaf)) {
    throw "Unreal Automation Tool was not found at '$($engine.UAT)'. Install the engine's build components through Epic Games Launcher."
}

$platform = [string](Get-DengramValue -Object $config -Name 'PackagePlatform')
if ([string]::IsNullOrWhiteSpace($platform)) {
    $platform = 'Win64'
}
if ($platform -notmatch '^[A-Za-z0-9_]+$') {
    throw "PackagePlatform '$platform' contains invalid characters."
}
$buildConfiguration = [string](Get-DengramValue -Object $config -Name 'BuildConfiguration')
if ([string]::IsNullOrWhiteSpace($buildConfiguration)) {
    $buildConfiguration = 'Development'
}
if ($buildConfiguration -notmatch '^[A-Za-z0-9_]+$') {
    throw "BuildConfiguration '$buildConfiguration' contains invalid characters."
}
$archivePathValue = [string](Get-DengramValue -Object $config -Name 'ArchiveDirectory')
if ([string]::IsNullOrWhiteSpace($archivePathValue)) {
    $archivePathValue = '..\Builds\GodSlayer'
}
$archiveDirectory = Resolve-DengramPath -Path $archivePathValue -BaseDirectory $configDirectory
$map = [string](Get-DengramValue -Object $config -Name 'Map')

$arguments = @(
    'BuildCookRun',
    "-project=$resolvedProjectPath",
    '-noP4',
    "-platform=$platform",
    "-clientconfig=$buildConfiguration",
    '-build',
    '-cook',
    '-stage',
    '-pak',
    '-archive',
    "-archivedirectory=$archiveDirectory"
)
if ([string]::IsNullOrWhiteSpace($map)) {
    $arguments += '-allmaps'
}
else {
    $arguments += "-map=$map"
}

Write-Host "Unreal Engine $($engine.Version): $($engine.Root)"
Write-Host "God Slayer project: $resolvedProjectPath"
Write-Host "Package target: $platform ($buildConfiguration)"
Write-Host "Archive directory: $archiveDirectory"
if ($DryRun) {
    Write-Host "Dry run: $($engine.UAT) $($arguments -join ' ')"
    return
}

New-Item -ItemType Directory -Path $archiveDirectory -Force | Out-Null
& $engine.UAT @arguments
if ($LASTEXITCODE -ne 0) {
    throw "Unreal packaging failed with exit code $LASTEXITCODE. Check the Unreal Automation Tool output above."
}
Write-Host "Packaged God Slayer to '$archiveDirectory'."