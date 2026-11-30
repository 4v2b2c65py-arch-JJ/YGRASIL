function Get-DengramValue {
    param(
        [AllowNull()][object]$Object,
        [Parameter(Mandatory = $true)][string]$Name
    )

    if ($null -eq $Object) {
        return $null
    }

    $property = $Object.PSObject.Properties[$Name]
    if ($null -eq $property) {
        return $null
    }

    return $property.Value
}

function Resolve-DengramPath {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string]$BaseDirectory
    )

    if (-not [System.IO.Path]::IsPathRooted($Path)) {
        $Path = Join-Path $BaseDirectory $Path
    }

    return [System.IO.Path]::GetFullPath($Path)
}

function Read-DengramConfig {
    param([Parameter(Mandatory = $true)][string]$Path)

    try {
        $configuration = [System.IO.File]::ReadAllText($Path) | ConvertFrom-Json -ErrorAction Stop
    }
    catch {
        throw "Could not read Unreal setup configuration '$Path': $($_.Exception.Message)"
    }

    if ($null -eq $configuration -or $configuration -is [array] -or $configuration -is [string]) {
        throw "Unreal setup configuration '$Path' must contain a JSON object."
    }

    return $configuration
}

function Get-UnrealEngineRoots {
    $roots = New-Object 'System.Collections.Generic.List[string]'
    $registryPaths = @(
        'HKLM:\SOFTWARE\Epic Games\Unreal Engine\Builds',
        'HKCU:\SOFTWARE\Epic Games\Unreal Engine\Builds',
        'HKLM:\SOFTWARE\WOW6432Node\Epic Games\Unreal Engine\Builds',
        'HKLM:\SOFTWARE\EpicGames\Unreal Engine\Builds',
        'HKCU:\SOFTWARE\EpicGames\Unreal Engine\Builds',
        'HKLM:\SOFTWARE\WOW6432Node\EpicGames\Unreal Engine\Builds'
    )

    foreach ($registryPath in $registryPaths) {
        if (-not (Test-Path -LiteralPath $registryPath)) {
            continue
        }

        $properties = Get-ItemProperty -LiteralPath $registryPath
        foreach ($property in $properties.PSObject.Properties) {
            if ($property.Name -notlike 'PS*' -and $property.Value -is [string]) {
                $candidate = [System.IO.Path]::GetFullPath($property.Value)
                if ($roots.ToArray() -notcontains $candidate) {
                    $roots.Add($candidate)
                }
            }
        }
    }

    foreach ($programDirectory in @($env:ProgramW6432, $env:ProgramFiles, ${env:ProgramFiles(x86)})) {
        if ([string]::IsNullOrWhiteSpace($programDirectory)) {
            continue
        }

        $epicDirectory = Join-Path $programDirectory 'Epic Games'
        if (-not (Test-Path -LiteralPath $epicDirectory -PathType Container)) {
            continue
        }

        foreach ($directory in Get-ChildItem -LiteralPath $epicDirectory -Directory -ErrorAction SilentlyContinue) {
            if ($directory.Name -match '^UE_[0-9]' -and $roots.ToArray() -notcontains $directory.FullName) {
                $roots.Add([System.IO.Path]::GetFullPath($directory.FullName))
            }
        }
    }

    return @($roots.ToArray())
}

function Get-UnrealEngineInfo {
    param([Parameter(Mandatory = $true)][string]$Root)

    $resolvedRoot = [System.IO.Path]::GetFullPath($Root)
    $versionPath = Join-Path $resolvedRoot 'Engine\Build\Build.version'
    $editorPath = Join-Path $resolvedRoot 'Engine\Binaries\Win64\UnrealEditor.exe'
    $uatPath = Join-Path $resolvedRoot 'Engine\Build\BatchFiles\RunUAT.bat'
    if (-not (Test-Path -LiteralPath $versionPath -PathType Leaf) -or
        -not (Test-Path -LiteralPath $editorPath -PathType Leaf)) {
        return $null
    }

    try {
        $build = [System.IO.File]::ReadAllText($versionPath) | ConvertFrom-Json -ErrorAction Stop
        if ($null -eq $build.MajorVersion -or $null -eq $build.MinorVersion) {
            return $null
        }

        $major = [int]$build.MajorVersion
        $minor = [int]$build.MinorVersion
        $patch = if ($null -ne $build.PatchVersion) { [int]$build.PatchVersion } else { 0 }
        return [pscustomobject]@{
            Root = $resolvedRoot
            Editor = $editorPath
            UAT = $uatPath
            Version = '{0}.{1}.{2}' -f $major, $minor, $patch
            Major = $major
            Minor = $minor
            Patch = $patch
        }
    }
    catch {
        return $null
    }
}

function Test-UnrealVersionMatch {
    param(
        [Parameter(Mandatory = $true)][string]$RequestedVersion,
        [Parameter(Mandatory = $true)]$Engine
    )

    if ($RequestedVersion -notmatch '^(?<major>\d+)\.(?<minor>\d+)(?:\.(?<patch>\d+))?$') {
        throw "EngineVersion '$RequestedVersion' must use major.minor or major.minor.patch format."
    }

    if ([int]$Matches['major'] -ne $Engine.Major -or [int]$Matches['minor'] -ne $Engine.Minor) {
        return $false
    }

    return -not $Matches['patch'] -or [int]$Matches['patch'] -eq $Engine.Patch
}

function Select-UnrealEngine {
    param(
        [string]$EngineRoot,
        [string]$EngineVersion,
        [Parameter(Mandatory = $true)][string]$BaseDirectory
    )

    $roots = @()
    if (-not [string]::IsNullOrWhiteSpace($EngineRoot)) {
        $resolvedRoot = Resolve-DengramPath -Path $EngineRoot -BaseDirectory $BaseDirectory
        $roots = @($resolvedRoot)
    }
    else {
        $roots = @(Get-UnrealEngineRoots)
    }

    $engines = @($roots | ForEach-Object { Get-UnrealEngineInfo -Root $_ } | Where-Object { $null -ne $_ })
    if (-not [string]::IsNullOrWhiteSpace($EngineVersion)) {
        $matches = @($engines | Where-Object { Test-UnrealVersionMatch -RequestedVersion $EngineVersion -Engine $_ })
    }
    else {
        $matches = $engines
    }

    if ($matches.Count -ne 1) {
        $versions = @($engines | ForEach-Object { $_.Version } | Sort-Object -Unique)
        $detected = if ($versions.Count -gt 0) { $versions -join ', ' } else { 'none detected' }
        if ([string]::IsNullOrWhiteSpace($EngineVersion)) {
            throw "Expected exactly one installed Unreal Engine but detected $detected. Set EngineRoot or EngineVersion in config\unreal-setup.json."
        }
        throw "No unique installed Unreal Engine matches '$EngineVersion' (detected: $detected). Check EngineRoot and EngineVersion."
    }

    return $matches[0]
}

function Resolve-GodSlayerProjectPath {
    param(
        [string]$OverridePath,
        [Parameter(Mandatory = $true)]$Configuration,
        [Parameter(Mandatory = $true)][string]$ConfigDirectory
    )

    $projectPath = $OverridePath
    if ([string]::IsNullOrWhiteSpace($projectPath)) {
        $projectPath = [string](Get-DengramValue -Object $Configuration -Name 'ProjectPath')
    }
    if ([string]::IsNullOrWhiteSpace($projectPath)) {
        $projectPath = '..\Unreal\GodSlayer\GodSlayer.uproject'
    }

    if ([System.IO.Path]::GetExtension($projectPath) -ine '.uproject') {
        throw "ProjectPath '$projectPath' must point to a .uproject file."
    }

    return Resolve-DengramPath -Path $projectPath -BaseDirectory $ConfigDirectory
}