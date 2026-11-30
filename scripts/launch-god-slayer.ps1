[CmdletBinding()]
param(
    [string]$ConfigPath = (Join-Path $PSScriptRoot '..\config\unreal-setup.json'),
    [string]$ProjectPath,
    [string]$EngineRoot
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

$projectDescriptor = [System.IO.File]::ReadAllText($resolvedProjectPath) | ConvertFrom-Json -ErrorAction Stop
$association = [string](Get-DengramValue -Object $projectDescriptor -Name 'EngineAssociation')
if ($association -match '^\d+\.\d+(?:\.\d+)?$' -and
    -not (Test-UnrealVersionMatch -RequestedVersion $association -Engine $engine)) {
    throw "The project requires Unreal $association, but selected engine $($engine.Version) is not compatible."
}

$projectArgument = '"{0}"' -f $resolvedProjectPath
$process = Start-Process -FilePath $engine.Editor -ArgumentList $projectArgument -WorkingDirectory (Split-Path -Parent $resolvedProjectPath) -PassThru
Write-Host "Started Unreal Editor $($engine.Version) for '$resolvedProjectPath' (PID $($process.Id))."