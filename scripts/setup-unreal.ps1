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

function Write-ProjectDescriptor {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)]$Descriptor
    )

    $json = ConvertTo-Json -InputObject $Descriptor -Depth 100
    [System.IO.File]::WriteAllText($Path, $json + [Environment]::NewLine, [System.Text.UTF8Encoding]::new($false))
}

function Rename-TemplateSourceModule {
    param(
        [Parameter(Mandatory = $true)][string]$ProjectRoot,
        [Parameter(Mandatory = $true)][string]$OldName,
        [Parameter(Mandatory = $true)][string]$NewName
    )

    $sourceRoot = Join-Path $ProjectRoot 'Source'
    if (-not (Test-Path -LiteralPath $sourceRoot -PathType Container)) {
        return
    }

    $directories = @(Get-ChildItem -LiteralPath $sourceRoot -Directory -Recurse -Force | Sort-Object { $_.FullName.Length } -Descending)
    foreach ($directory in $directories) {
        if ($directory.Name.Contains($OldName)) {
            Rename-Item -LiteralPath $directory.FullName -NewName $directory.Name.Replace($OldName, $NewName)
        }
    }

    $textExtensions = @('.cs', '.cpp', '.h', '.hpp', '.inl', '.ini', '.json', '.txt')
    foreach ($file in Get-ChildItem -LiteralPath $sourceRoot -File -Recurse -Force) {
        if ($textExtensions -contains $file.Extension.ToLowerInvariant()) {
            $content = [System.IO.File]::ReadAllText($file.FullName)
            $updatedContent = $content.Replace($OldName, $NewName)
            if ($updatedContent -cne $content) {
                [System.IO.File]::WriteAllText($file.FullName, $updatedContent, [System.Text.UTF8Encoding]::new($false))
            }
        }

        if ($file.Name.Contains($OldName)) {
            Rename-Item -LiteralPath $file.FullName -NewName $file.Name.Replace($OldName, $NewName)
        }
    }
}

function Copy-TemplateProject {
    param(
        [Parameter(Mandatory = $true)][string]$TemplateRoot,
        [Parameter(Mandatory = $true)][string]$TemplateProjectPath,
        [Parameter(Mandatory = $true)][string]$StagingRoot
    )

    $excludedNames = @('Binaries', 'DerivedDataCache', 'Intermediate', 'Saved', '.git', '.vs', 'UserSettings')
    foreach ($item in Get-ChildItem -LiteralPath $TemplateRoot -Force) {
        if ($item.Name -ieq [System.IO.Path]::GetFileName($TemplateProjectPath) -or
            $excludedNames -contains $item.Name -or
            $item.Extension -in @('.sln', '.suo', '.opensdf', '.sdf')) {
            continue
        }

        Copy-Item -LiteralPath $item.FullName -Destination (Join-Path $StagingRoot $item.Name) -Recurse
    }
}

function Enable-ProjectPlugin {
    param(
        [Parameter(Mandatory = $true)]$Descriptor,
        [Parameter(Mandatory = $true)][string]$PluginName
    )

    $pluginEntries = @((Get-DengramValue -Object $Descriptor -Name 'Plugins') | Where-Object { $null -ne $_ })
    $matches = @($pluginEntries | Where-Object { [string](Get-DengramValue -Object $_ -Name 'Name') -ieq $PluginName })
    $changed = $false
    if ($matches.Count -gt 1) {
        throw "Project descriptor has multiple entries for plugin '$PluginName'; resolve duplicates before setup."
    }

    if ($matches.Count -eq 0) {
        $pluginEntries += [pscustomobject]@{ Name = $PluginName; Enabled = $true }
        $changed = $true
    }
    else {
        $enabledProperty = $matches[0].PSObject.Properties['Enabled']
        if ($null -eq $enabledProperty) {
            $matches[0] | Add-Member -NotePropertyName Enabled -NotePropertyValue $true
            $changed = $true
        }
        elseif ($enabledProperty.Value -ne $true) {
            $enabledProperty.Value = $true
            $changed = $true
        }
    }

    $pluginsProperty = $Descriptor.PSObject.Properties['Plugins']
    if ($null -eq $pluginsProperty) {
        $Descriptor | Add-Member -NotePropertyName Plugins -NotePropertyValue @($pluginEntries)
        $changed = $true
    }
    elseif ($changed) {
        $pluginsProperty.Value = @($pluginEntries)
    }

    return $changed
}

$resolvedConfigPath = (Resolve-Path -LiteralPath $ConfigPath -ErrorAction Stop).Path
$configDirectory = Split-Path -Parent $resolvedConfigPath
$config = Read-DengramConfig -Path $resolvedConfigPath
$configuredEngineRoot = $EngineRoot
if ([string]::IsNullOrWhiteSpace($configuredEngineRoot)) {
    $configuredEngineRoot = [string](Get-DengramValue -Object $config -Name 'EngineRoot')
}
$engine = Select-UnrealEngine `
    -EngineRoot $configuredEngineRoot `
    -EngineVersion ([string](Get-DengramValue -Object $config -Name 'EngineVersion')) `
    -BaseDirectory $configDirectory

$projectName = [string](Get-DengramValue -Object $config -Name 'ProjectName')
if ([string]::IsNullOrWhiteSpace($projectName)) {
    $projectName = 'GodSlayer'
}
if ($projectName -notmatch '^[A-Za-z][A-Za-z0-9_]*$') {
    throw "ProjectName '$projectName' must start with a letter and contain only letters, numbers, or underscores."
}

$resolvedProjectPath = Resolve-GodSlayerProjectPath -OverridePath $ProjectPath -Configuration $config -ConfigDirectory $configDirectory
$projectDirectory = Split-Path -Parent $resolvedProjectPath
$projectExists = Test-Path -LiteralPath $resolvedProjectPath -PathType Leaf
if (-not $projectExists -and [System.IO.Path]::GetFileNameWithoutExtension($resolvedProjectPath) -cne $projectName) {
    throw "ProjectName '$projectName' must match the new project descriptor name '$([System.IO.Path]::GetFileNameWithoutExtension($resolvedProjectPath))'."
}
if ((Test-Path -LiteralPath $projectDirectory -PathType Container) -and -not $projectExists) {
    $existingItems = @(Get-ChildItem -LiteralPath $projectDirectory -Force)
    if ($existingItems.Count -gt 0) {
        throw "Project destination '$projectDirectory' already contains files but no '$([System.IO.Path]::GetFileName($resolvedProjectPath) )'; refusing to overwrite it."
    }
    throw "Project destination '$projectDirectory' already exists. Move or remove the empty folder before creating the project."
}

$pluginName = [string](Get-DengramValue -Object $config -Name 'PluginName')
if ([string]::IsNullOrWhiteSpace($pluginName)) {
    $pluginName = 'LeviathanHttpBridge'
}
if ($pluginName -notmatch '^[A-Za-z0-9_]+$') {
    throw "PluginName '$pluginName' is not a valid Unreal plugin identifier."
}
$pluginPathValue = [string](Get-DengramValue -Object $config -Name 'PluginPath')
if ([string]::IsNullOrWhiteSpace($pluginPathValue)) {
    $pluginPathValue = '..\Plugins\LeviathanHttpBridge'
}
$pluginSource = Resolve-DengramPath -Path $pluginPathValue -BaseDirectory $configDirectory
$pluginDescriptorPath = Join-Path $pluginSource "$pluginName.uplugin"
if (-not (Test-Path -LiteralPath $pluginDescriptorPath -PathType Leaf)) {
    throw "Plugin '$pluginName' descriptor was not found at '$pluginDescriptorPath'."
}

$templateRoot = $null
$templateProjectPath = $null
$templateDescriptor = $null
if (-not $projectExists) {
    $templateName = [string](Get-DengramValue -Object $config -Name 'TemplateName')
    if ([string]::IsNullOrWhiteSpace($templateName)) {
        $templateName = 'TP_ThirdPerson'
    }
    $templatePathValue = [string](Get-DengramValue -Object $config -Name 'TemplatePath')
    if ([string]::IsNullOrWhiteSpace($templatePathValue)) {
        $templateRoot = Join-Path (Join-Path $engine.Root 'Templates') $templateName
    }
    else {
        $templateRoot = Resolve-DengramPath -Path $templatePathValue -BaseDirectory $engine.Root
    }

    if (-not (Test-Path -LiteralPath $templateRoot -PathType Container)) {
        throw "Unreal template '$templateName' was not found at '$templateRoot'. Set TemplatePath in config\unreal-setup.json or create a project from an Unreal template and set ProjectPath."
    }
    $templateProjects = @(Get-ChildItem -LiteralPath $templateRoot -Filter '*.uproject' -File -ErrorAction SilentlyContinue)
    if ($templateProjects.Count -ne 1) {
        throw "Template '$templateRoot' must contain exactly one top-level .uproject descriptor; found $($templateProjects.Count)."
    }
    $templateProjectPath = $templateProjects[0].FullName
    try {
        $templateDescriptor = [System.IO.File]::ReadAllText($templateProjectPath) | ConvertFrom-Json -ErrorAction Stop
    }
    catch {
        throw "Template project descriptor '$templateProjectPath' is invalid JSON: $($_.Exception.Message)"
    }
    if ($null -eq $templateDescriptor -or $templateDescriptor -is [array] -or $templateDescriptor -is [string]) {
        throw "Template project descriptor '$templateProjectPath' must contain a JSON object."
    }

    $pluginDestination = Join-Path (Join-Path $projectDirectory 'Plugins') $pluginName
    if (Test-Path -LiteralPath $pluginDestination) {
        throw "Template destination already contains '$pluginDestination'; refusing to overwrite or merge it."
    }
}
else {
    try {
        $templateDescriptor = [System.IO.File]::ReadAllText($resolvedProjectPath) | ConvertFrom-Json -ErrorAction Stop
    }
    catch {
        throw "Project descriptor '$resolvedProjectPath' is invalid JSON: $($_.Exception.Message)"
    }
    if ($null -eq $templateDescriptor -or $templateDescriptor -is [array] -or $templateDescriptor -is [string]) {
        throw "Project descriptor '$resolvedProjectPath' must contain a JSON object."
    }

    $pluginDestination = Join-Path (Join-Path $projectDirectory 'Plugins') $pluginName
    if ((Test-Path -LiteralPath $pluginDestination -PathType Container) -and
        -not (Test-Path -LiteralPath (Join-Path $pluginDestination "$pluginName.uplugin") -PathType Leaf)) {
        throw "Plugin destination '$pluginDestination' exists without '$pluginName.uplugin'; refusing to merge unrelated files."
    }
}

if ($projectExists) {
    $association = [string](Get-DengramValue -Object $templateDescriptor -Name 'EngineAssociation')
    if ($association -match '^\d+\.\d+(?:\.\d+)?$' -and
        -not (Test-UnrealVersionMatch -RequestedVersion $association -Engine $engine)) {
        throw "The project is associated with Unreal $association, but the selected engine is $($engine.Version). Select a compatible version."
    }
}

Write-Host "Unreal Engine $($engine.Version): $($engine.Root)"
Write-Host "God Slayer project: $resolvedProjectPath"
if (-not $projectExists) {
    Write-Host "Template source: $templateRoot"
}
Write-Host "Plugin source: $pluginSource"
if ($DryRun) {
    Write-Host 'Dry run passed; no project or plugin files were modified.'
    return
}

if (-not $projectExists) {
    $projectParent = Split-Path -Parent $projectDirectory
    if (-not (Test-Path -LiteralPath $projectParent -PathType Container)) {
        New-Item -ItemType Directory -Path $projectParent -Force | Out-Null
    }
    $stagingDirectory = Join-Path $projectParent ('.' + $projectName + '.setup-' + [guid]::NewGuid().ToString('N'))
    try {
        New-Item -ItemType Directory -Path $stagingDirectory | Out-Null
        Copy-TemplateProject -TemplateRoot $templateRoot -TemplateProjectPath $templateProjectPath -StagingRoot $stagingDirectory

        $templateName = [System.IO.Path]::GetFileNameWithoutExtension($templateProjectPath)
        Rename-TemplateSourceModule -ProjectRoot $stagingDirectory -OldName $templateName -NewName $projectName
        $templateDescriptor.EngineAssociation = '{0}.{1}' -f $engine.Major, $engine.Minor
        foreach ($module in @((Get-DengramValue -Object $templateDescriptor -Name 'Modules') | Where-Object { $null -ne $_ })) {
            if ([string](Get-DengramValue -Object $module -Name 'Name') -eq $templateName) {
                $module.Name = $projectName
            }
        }

        $stagedProjectPath = Join-Path $stagingDirectory ([System.IO.Path]::GetFileName($resolvedProjectPath))
        $null = Enable-ProjectPlugin -Descriptor $templateDescriptor -PluginName $pluginName
        New-Item -ItemType Directory -Path (Join-Path $stagingDirectory 'Plugins') -Force | Out-Null
        Copy-Item -LiteralPath $pluginSource -Destination (Join-Path (Join-Path $stagingDirectory 'Plugins') $pluginName) -Recurse
        Write-ProjectDescriptor -Path $stagedProjectPath -Descriptor $templateDescriptor
        Move-Item -LiteralPath $stagingDirectory -Destination $projectDirectory
    }
    catch {
        if (Test-Path -LiteralPath $stagingDirectory -PathType Container) {
            Remove-Item -LiteralPath $stagingDirectory -Recurse -Force -ErrorAction SilentlyContinue
        }
        throw
    }
}
else {
    if (-not (Test-Path -LiteralPath $pluginDestination -PathType Container)) {
        New-Item -ItemType Directory -Path (Split-Path -Parent $pluginDestination) -Force | Out-Null
        Copy-Item -LiteralPath $pluginSource -Destination $pluginDestination -Recurse
    }
    $descriptorChanged = Enable-ProjectPlugin -Descriptor $templateDescriptor -PluginName $pluginName
    if ($descriptorChanged) {
        Write-ProjectDescriptor -Path $resolvedProjectPath -Descriptor $templateDescriptor
    }
}

Write-Host "God Slayer project is ready: $resolvedProjectPath"
Write-Host 'Open it in Unreal Editor, add God Slayer content, or run scripts\build-god-slayer.ps1 to package the configured maps.'