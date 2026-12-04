#requires -Version 5.1

# ==================================================
# CONSTANTS
# ==================================================

$DEFAULT_MENU_WIDTH       = 60
$DEFAULT_HEADER_COLOR     = "Cyan"
$DEFAULT_TEXT_COLOR       = "White"
$DEFAULT_WARNING_COLOR    = "Yellow"
$DEFAULT_CANCEL_COLOR     = "Red"
$DEFAULT_SEPARATOR        = "="
$DEFAULT_CANCEL_LABEL     = "Cancel"
$DEFAULT_CANCEL_OPTION    = 0
$DEFAULT_HASH_ALGORITHM   = "SHA256"
$DEFAULT_COMPRESSION      = "Optimal"
$DEFAULT_JSON_DEPTH       = 20
$DEFAULT_SERVICE_TIMEOUT  = 30
$DEFAULT_TIMESTAMP_FORMAT = "yyyy-MM-dd_HH-mm-ss-fff"
$DEFAULT_CONFIRM_RESPONSE = "Y"
$DEFAULT_CONFIRM_PROMPT   = "Type Y to continue"
$DEFAULT_SELECTION_PROMPT = "Select an option"
$DEFAULT_ADMIN_ROLE       = [Security.Principal.WindowsBuiltInRole]::Administrator

$ZIP_ASSEMBLIES = @(
    "System.IO.Compression",
    "System.IO.Compression.FileSystem"
)


# ==================================================
# SYSTEM FUNCTIONS
# ==================================================

function Test-Administrator {
    param(
        [Security.Principal.WindowsBuiltInRole]$Role = $DEFAULT_ADMIN_ROLE
    )
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    try {
        $principal = [Security.Principal.WindowsPrincipal]::new($identity)
        return $principal.IsInRole($Role)
    }
    finally {
        $identity.Dispose()
    }
}


function Initialize-Assemblies {
    param(
        [string[]]$Assemblies
    )
    foreach ($assembly in $Assemblies) {
        Add-Type -AssemblyName $assembly -ErrorAction Stop
    }
}


function Get-ExecutionPolicyStatus {
    return [PSCustomObject]@{
        EffectivePolicy = Get-ExecutionPolicy
        Policies        = Get-ExecutionPolicy -List
    }
}


function Get-WindowsBuild {
    param(
        [string]$VersionPath
    )
    $os = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop
    $version = Get-ItemProperty -LiteralPath $VersionPath -ErrorAction Stop
    return [PSCustomObject]@{
        ProductName    = $os.Caption
        Edition        = $version.EditionID
        DisplayVersion = $version.DisplayVersion
        BuildNumber    = $version.CurrentBuild
        UBR            = $version.UBR
        Architecture   = $os.OSArchitecture
    }
}


function Open-SystemSettings {
    param(
        [string]$URI
    )
    Start-Process -FilePath $URI -ErrorAction Stop
}


# ==================================================
# MENU FUNCTIONS
# ==================================================

function Show-Menu {
    param(
        [string]$Title,
        [int]$Width = $DEFAULT_MENU_WIDTH,
        [System.Collections.IDictionary]$Options,
        [System.Collections.IDictionary]$Status,
        [System.Collections.IDictionary]$Colors,
        [System.Collections.IDictionary]$Descriptions,
        [ConsoleColor]$HeaderColor = $DEFAULT_HEADER_COLOR,
        [ConsoleColor]$TextColor = $DEFAULT_TEXT_COLOR,
        [string]$Separator = $DEFAULT_SEPARATOR,
        [bool]$ClearScreen = $true
    )
    if ($ClearScreen) {
        Clear-Host
    }
    $Width = [Math]::Max($Width, $Title.Length)
    $line = $Separator * $Width
    $padding = [int][Math]::Floor(($Width - $Title.Length) / 2)
    Write-Host $line -ForegroundColor $HeaderColor
    Write-Host ((" " * $padding) + $Title) -ForegroundColor $HeaderColor
    Write-Host $line -ForegroundColor $HeaderColor
    Write-Host ""
    if ($Status -and $Status.Count -gt 0) {
        $labelWidth = ($Status.Keys | ForEach-Object {
            ([string]$_).Length
        } | Measure-Object -Maximum).Maximum
        foreach ($key in $Status.Keys) {
            $label = ([string]$key).PadRight($labelWidth)
            Write-Host ("{0} : {1}" -f $label, $Status[$key]) -ForegroundColor $TextColor
        }
        Write-Host ""
    }
    foreach ($key in $Options.Keys) {
        $color = $TextColor
        if ($Colors -and $Colors.Contains($key)) {
            $color = [ConsoleColor]$Colors[$key]
        }
        Write-Host ("{0}. {1}" -f $key, $Options[$key]) -ForegroundColor $color
        if ($Descriptions -and $Descriptions.Contains($key)) {
            $indent = " " * (([string]$key).Length + 2)
            Write-Host ($indent + $Descriptions[$key]) -ForegroundColor $TextColor
        }
    }
    Write-Host ""
    Write-Host $line -ForegroundColor $HeaderColor
    Write-Host ""
}


function Confirm-Operation {
    param(
        [string]$Message,
        [string]$Prompt = $DEFAULT_CONFIRM_PROMPT,
        [string]$Response = $DEFAULT_CONFIRM_RESPONSE,
        [ConsoleColor]$Color = $DEFAULT_WARNING_COLOR
    )
    Write-Host ""
    Write-Host $Message -ForegroundColor $Color
    return (([string](Read-Host $Prompt)).Trim() -eq $Response)
}


function Select-Item {
    param(
        [object[]]$Items,
        [string]$DisplayProperty,
        [string]$Prompt = $DEFAULT_SELECTION_PROMPT,
        [string]$CancelLabel = $DEFAULT_CANCEL_LABEL,
        [int]$CancelOption = $DEFAULT_CANCEL_OPTION,
        [ConsoleColor]$TextColor = $DEFAULT_TEXT_COLOR,
        [ConsoleColor]$CancelColor = $DEFAULT_CANCEL_COLOR
    )
    if ($Items.Count -eq 0) {
        return
    }
    if ($CancelOption -ge 1 -and $CancelOption -le $Items.Count) {
        throw "Cancel option conflicts with an item number."
    }
    for ($i = 0; $i -lt $Items.Count; $i++) {
        $display = $Items[$i]
        if ($DisplayProperty) {
            $display = $Items[$i].$DisplayProperty
        }
        Write-Host ("{0}. {1}" -f ($i + 1), $display) -ForegroundColor $TextColor
    }
    Write-Host ("{0}. {1}" -f $CancelOption, $CancelLabel) -ForegroundColor $CancelColor
    $number = 0
    $choice = Read-Host $Prompt
    if (-not [int]::TryParse($choice, [ref]$number)) {
        throw "Invalid selection."
    }
    if ($number -eq $CancelOption) {
        return
    }
    if ($number -lt 1 -or $number -gt $Items.Count) {
        throw "Selection out of range."
    }
    return $Items[$number - 1]
}

function Invoke-Menu {
    param(
        [string]$Title,
        [int]$Width,
        [System.Collections.IDictionary]$Items,
        [hashtable]$Config,
        [scriptblock]$StatusAction,
        [string]$SelectionPrompt,
        [string]$ConfirmPrompt,
        [string]$ConfirmResponse,
        [string]$ReturnPrompt,
        [string]$ExitOption,
        [int]$ErrorDelay
    )
    $options = [ordered]@{}
    $colors = @{}
    $descriptions = @{}
    foreach ($key in $Items.Keys) {
        $options[$key] = $Items[$key].Name
        if ($Items[$key].Color) {
            $colors[$key] = $Items[$key].Color
        }
        if ($Items[$key].Description) {
            $descriptions[$key] = $Items[$key].Description
        }
    }
    while ($true) {
        try {
            $status = [ordered]@{}
            if ($StatusAction) {
                try {
                    $status = & $StatusAction $Config
                }
                catch {
                    $status["Status error"] = $_.Exception.Message
                }
            }
            Show-Menu `
                -Title $Title `
                -Width $Width `
                -Options $options `
                -Colors $colors `
                -Descriptions $descriptions `
                -Status $status
            $choice = ([string](Read-Host $SelectionPrompt)).Trim()
            if ($choice -eq $ExitOption) {
                break
            }
            if (-not $Items.Contains($choice)) {
                Write-Host "Invalid selection." -ForegroundColor Yellow
                Start-Sleep -Seconds $ErrorDelay
                continue
            }
            $item = $Items[$choice]
            if ($item.Confirm) {
                if (-not (Confirm-Operation `
                    -Message $item.Confirm `
                    -Prompt $ConfirmPrompt `
                    -Response $ConfirmResponse)) {
                    continue
                }
            }
            if ($item.Action) {
                & ($item.Action) $Config
            }
        }
        catch {
            Write-Host "`nOPERATION FAILED" -ForegroundColor Red
            Write-Host $_.Exception.Message -ForegroundColor Red
        }
        [void](Read-Host $ReturnPrompt)
    }
}

# ==================================================
# PATH FUNCTIONS
# ==================================================

function Get-FullFileSystemPath {
    param(
        [string]$Path
    )
    if ([string]::IsNullOrWhiteSpace($Path)) {
        throw "Path cannot be empty."
    }
    $provider = $null
    $drive = $null
    $resolved = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath(
        $Path,
        [ref]$provider,
        [ref]$drive
    )
    if ($provider.Name -ne "FileSystem") {
        throw "Not a filesystem path: $Path"
    }
    return [IO.Path]::GetFullPath($resolved)
}


function Assert-SafePath {
    param(
        [string]$Path,
        [bool]$AllowMissing = $false
    )
    $current = Get-FullFileSystemPath -Path $Path
    if (-not (Test-Path -LiteralPath $current -ErrorAction Stop) -and -not $AllowMissing) {
        throw "Path not found: $current"
    }
    while ($current) {
        if (Test-Path -LiteralPath $current -ErrorAction Stop) {
            $item = Get-Item -LiteralPath $current -Force -ErrorAction Stop
            if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) {
                throw "Reparse point detected: $current"
            }
        }
        $parent = [IO.Path]::GetDirectoryName($current)
        if (-not $parent -or $parent -eq $current) {
            break
        }
        $current = $parent
    }
}


function Assert-Directory {
    param(
        [string]$Path
    )
    Assert-SafePath -Path $Path
    if (-not (Test-Path -LiteralPath $Path -PathType Container -ErrorAction Stop)) {
        throw "Not a directory: $Path"
    }
}


function Assert-RegularFile {
    param(
        [string]$Path
    )
    Assert-SafePath -Path $Path
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf -ErrorAction Stop)) {
        throw "Not a regular file: $Path"
    }
}


function Assert-SafeFileName {
    param(
        [string]$Name
    )
    if ([string]::IsNullOrWhiteSpace($Name)) {
        throw "Filename cannot be empty."
    }
    if ($Name -in @(".", "..")) {
        throw "Invalid filename: $Name"
    }
    if ($Name.IndexOfAny([IO.Path]::GetInvalidFileNameChars()) -ge 0) {
        throw "Invalid filename: $Name"
    }
    if ($Name.EndsWith(".") -or $Name.EndsWith(" ")) {
        throw "Invalid filename: $Name"
    }
    if ($Name -match '^(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])(\.|$)') {
        throw "Reserved Windows filename: $Name"
    }
}


function Test-AllowedFileName {
    param(
        [string]$Name,
        [string[]]$Extensions,
        [string]$NamePattern
    )
    Assert-SafeFileName -Name $Name
    if ($Extensions.Count -gt 0 -and [IO.Path]::GetExtension($Name) -notin $Extensions) {
        return $false
    }
    if ($NamePattern -and $Name -notmatch $NamePattern) {
        return $false
    }
    return $true
}


# ==================================================
# DIRECTORY FUNCTIONS
# ==================================================

function Initialize-Directory {
    param(
        [string]$Path
    )
    $fullPath = Get-FullFileSystemPath -Path $Path
    Assert-SafePath -Path $fullPath -AllowMissing $true
    if (-not (Test-Path -LiteralPath $fullPath -PathType Container -ErrorAction Stop)) {
        [void][IO.Directory]::CreateDirectory($fullPath)
    }
    Assert-Directory -Path $fullPath
}


function New-TemporaryDirectory {
    param(
        [string]$Root
    )
    Assert-Directory -Path $Root
    $path = Join-Path $Root ([guid]::NewGuid().ToString())
    New-Item -Path $path -ItemType Directory -ErrorAction Stop | Out-Null
    Assert-Directory -Path $path
    return Get-FullFileSystemPath -Path $path
}


function Get-DirectoryItems {
    param(
        [string]$Path,
        [bool]$Recurse = $false
    )
    Assert-Directory -Path $Path
    foreach ($item in @(Get-ChildItem -LiteralPath $Path -Force -ErrorAction Stop)) {
        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) {
            throw "Unexpected reparse point: $($item.FullName)"
        }
        $item
        if ($Recurse -and $item.PSIsContainer) {
            Get-DirectoryItems -Path $item.FullName -Recurse $true
        }
    }
}


function Remove-Directory {
    param(
        [string]$Path
    )
    if (-not (Test-Path -LiteralPath $Path -ErrorAction Stop)) {
        return
    }
    Assert-Directory -Path $Path
    $fullPath = Get-FullFileSystemPath -Path $Path
    $root = [IO.Path]::GetPathRoot($fullPath)
    if ($fullPath.TrimEnd('\') -eq $root.TrimEnd('\')) {
        throw "Refusing to remove a filesystem root."
    }
    $null = @(Get-DirectoryItems -Path $fullPath -Recurse $true)
    Remove-Item -LiteralPath $fullPath -Recurse -Force -ErrorAction Stop
    if (Test-Path -LiteralPath $fullPath -ErrorAction Stop) {
        throw "Directory removal verification failed: $fullPath"
    }
}


function Open-Directory {
    param(
        [string]$Path,
        [string]$ExplorerPath
    )
    Initialize-Directory -Path $Path
    $fullPath = Get-FullFileSystemPath -Path $Path
    Start-Process -FilePath $ExplorerPath -ArgumentList ('"{0}"' -f $fullPath) -ErrorAction Stop
}


# ==================================================
# FILE FUNCTIONS
# ==================================================

function Get-DirectoryFiles {
    param(
        [string]$Path,
        [string[]]$Extensions,
        [string]$NamePattern,
        [bool]$AllowDirectories = $false,
        [bool]$RejectUnexpectedFiles = $true
    )
    foreach ($item in @(Get-DirectoryItems -Path $Path)) {
        if ($item.PSIsContainer) {
            if (-not $AllowDirectories) {
                throw "Unexpected directory: $($item.FullName)"
            }
            continue
        }
        if (-not (Test-AllowedFileName -Name $item.Name -Extensions $Extensions -NamePattern $NamePattern)) {
            if ($RejectUnexpectedFiles) {
                throw "Unexpected file: $($item.FullName)"
            }
            continue
        }
        $item
    }
}


function Get-DirectoryStatistics {
    param(
        [string]$Path,
        [bool]$Recurse = $false
    )
    $items = @(Get-DirectoryItems -Path $Path -Recurse $Recurse)
    $files = @($items | Where-Object { -not $_.PSIsContainer })
    $directories = @($items | Where-Object { $_.PSIsContainer })
    return [PSCustomObject]@{
        Path           = $Path
        FileCount      = $files.Count
        DirectoryCount = $directories.Count
        TotalBytes     = [long](($files | Measure-Object -Property Length -Sum).Sum)
    }
}


function Copy-Files {
    param(
        [System.IO.FileInfo[]]$Files,
        [string]$Destination,
        [bool]$Overwrite = $false
    )
    Assert-Directory -Path $Destination
    $destinationPath = Get-FullFileSystemPath -Path $Destination
    $names = @{}
    foreach ($file in $Files) {
        Assert-RegularFile -Path $file.FullName
        Assert-SafeFileName -Name $file.Name
        if ($names.ContainsKey($file.Name)) {
            throw "Duplicate destination filename: $($file.Name)"
        }
        $names[$file.Name] = $true
        $target = Join-Path $destinationPath $file.Name
        Assert-SafePath -Path $target -AllowMissing $true
        if ($file.FullName -eq $target) {
            throw "Source and destination are identical: $target"
        }
        if (Test-Path -LiteralPath $target) {
            Assert-RegularFile -Path $target
            if (-not $Overwrite) {
                throw "Destination file already exists: $target"
            }
        }
    }
    foreach ($file in $Files) {
        $target = Join-Path $destinationPath $file.Name
        [IO.File]::Copy($file.FullName, $target, $Overwrite)
    }
}


function Remove-Files {
    param(
        [System.IO.FileInfo[]]$Files
    )
    foreach ($file in $Files) {
        Assert-RegularFile -Path $file.FullName
    }
    foreach ($file in $Files) {
        Remove-Item -LiteralPath $file.FullName -Force -ErrorAction Stop
        if (Test-Path -LiteralPath $file.FullName -ErrorAction Stop) {
            throw "File removal verification failed: $($file.FullName)"
        }
    }
}


function Compare-FileHashes {
    param(
        [string]$Source,
        [string]$Destination,
        [string]$Algorithm = $DEFAULT_HASH_ALGORITHM
    )
    Assert-RegularFile -Path $Source
    Assert-RegularFile -Path $Destination
    $sourceHash = (Get-FileHash -LiteralPath $Source -Algorithm $Algorithm -ErrorAction Stop).Hash
    $targetHash = (Get-FileHash -LiteralPath $Destination -Algorithm $Algorithm -ErrorAction Stop).Hash
    return ($sourceHash -eq $targetHash)
}


function Test-CopiedFiles {
    param(
        [System.IO.FileInfo[]]$Files,
        [string]$Destination,
        [string]$Algorithm = $DEFAULT_HASH_ALGORITHM
    )
    Assert-Directory -Path $Destination
    foreach ($file in $Files) {
        $target = Join-Path $Destination $file.Name
        if (-not (Test-Path -LiteralPath $target -PathType Leaf -ErrorAction Stop)) {
            return $false
        }
        if (-not (Compare-FileHashes -Source $file.FullName -Destination $target -Algorithm $Algorithm)) {
            return $false
        }
    }
    return $true
}


function Get-TimestampedFilePath {
    param(
        [string]$Path,
        [string]$Prefix,
        [string]$Extension,
        [string]$TimestampFormat = $DEFAULT_TIMESTAMP_FORMAT
    )
    $timestamp = Get-Date -Format $TimestampFormat
    $identifier = [guid]::NewGuid().ToString("N").Substring(0, 8)
    $filename = "{0}_{1}_{2}{3}" -f $Prefix, $timestamp, $identifier, $Extension
    Assert-SafeFileName -Name $filename
    $destination = Join-Path $Path $filename
    if (Test-Path -LiteralPath $destination) {
        throw "File already exists: $destination"
    }
    return $destination
}


function Get-BackupFiles {
    param(
        [string]$Path,
        [string]$Filter,
        [string[]]$Prefixes
    )
    if (-not (Test-Path -LiteralPath $Path -PathType Container -ErrorAction Stop)) {
        return
    }
    Assert-Directory -Path $Path
    $files = foreach ($file in @(Get-ChildItem -LiteralPath $Path -Filter $Filter -File -ErrorAction Stop)) {
        if ($file.Attributes -band [IO.FileAttributes]::ReparsePoint) {
            continue
        }
        if ($Prefixes.Count -eq 0) {
            $file
            continue
        }
        foreach ($prefix in $Prefixes) {
            if ($file.Name.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase)) {
                $file
                break
            }
        }
    }
    $files | Sort-Object LastWriteTime -Descending
}


function Publish-File {
    param(
        [string]$Source,
        [string]$Destination
    )
    $sourcePath = Get-FullFileSystemPath -Path $Source
    $destinationPath = Get-FullFileSystemPath -Path $Destination
    Assert-RegularFile -Path $sourcePath
    Assert-SafePath -Path $destinationPath -AllowMissing $true
    Assert-Directory -Path (Split-Path -Parent $destinationPath)
    if (Test-Path -LiteralPath $destinationPath) {
        throw "Destination already exists: $destinationPath"
    }
    [IO.File]::Move($sourcePath, $destinationPath)
}


# ==================================================
# JSON FUNCTIONS
# ==================================================

function Compare-Objects {
    param(
        [object]$Expected,
        [object]$Actual,
        [int]$Depth = $DEFAULT_JSON_DEPTH
    )
    $expectedJson = ConvertTo-Json -InputObject $Expected -Depth $Depth -Compress
    $actualJson = ConvertTo-Json -InputObject $Actual -Depth $Depth -Compress
    return ($expectedJson -ceq $actualJson)
}


function Read-JsonFile {
    param(
        [string]$Path
    )
    Assert-RegularFile -Path $Path
    $content = Get-Content -LiteralPath $Path -Raw -Encoding UTF8 -ErrorAction Stop
    if ([string]::IsNullOrWhiteSpace($content)) {
        throw "JSON file is empty: $Path"
    }
    return ConvertFrom-Json -InputObject $content -ErrorAction Stop
}


function Write-JsonFile {
    param(
        [object]$Data,
        [string]$Path,
        [int]$Depth = $DEFAULT_JSON_DEPTH,
        [bool]$Overwrite = $false
    )
    $destination = Get-FullFileSystemPath -Path $Path
    Assert-SafePath -Path $destination -AllowMissing $true
    $parent = Split-Path -Parent $destination
    Assert-Directory -Path $parent
    if ((Test-Path -LiteralPath $destination) -and -not $Overwrite) {
        throw "JSON destination already exists: $destination"
    }
    $pending = Join-Path $parent ([guid]::NewGuid().ToString() + ".pending")
    $json = ConvertTo-Json -InputObject $Data -Depth $Depth
    try {
        $stream = [IO.File]::Open($pending, [IO.FileMode]::CreateNew)
        try {
            $bytes = [Text.UTF8Encoding]::new($false).GetBytes($json)
            $stream.Write($bytes, 0, $bytes.Length)
            $stream.Flush()
        }
        finally {
            $stream.Dispose()
        }
        $saved = Read-JsonFile -Path $pending
        $expected = ConvertFrom-Json -InputObject $json -ErrorAction Stop
        if (-not (Compare-Objects -Expected $expected -Actual $saved -Depth $Depth)) {
            throw "JSON backup verification failed."
        }
        if (Test-Path -LiteralPath $destination) {
            if (-not $Overwrite) {
                throw "JSON destination already exists: $destination"
            }
            Assert-RegularFile -Path $destination
            [IO.File]::Replace($pending, $destination, $null)
        }
        else {
            Publish-File -Source $pending -Destination $destination
        }
    }
    finally {
        if (Test-Path -LiteralPath $pending -PathType Leaf) {
            Remove-Item -LiteralPath $pending -Force -ErrorAction SilentlyContinue
        }
    }
}


function New-VerifiedJsonBackup {
    param(
        [object]$Data,
        [string]$Destination,
        [int]$Depth = $DEFAULT_JSON_DEPTH
    )
    Write-JsonFile -Data $Data -Path $Destination -Depth $Depth
    return $Destination
}


# ==================================================
# ZIP FUNCTIONS
# ==================================================

function New-ZipArchive {
    param(
        [System.IO.FileInfo[]]$Files,
        [string]$Destination,
        [string]$CompressionLevel = $DEFAULT_COMPRESSION,
        [string[]]$Assemblies = $ZIP_ASSEMBLIES
    )
    Initialize-Assemblies -Assemblies $Assemblies
    $destinationPath = Get-FullFileSystemPath -Path $Destination
    Assert-SafePath -Path $destinationPath -AllowMissing $true
    Assert-Directory -Path (Split-Path -Parent $destinationPath)
    $level = [IO.Compression.CompressionLevel]$CompressionLevel
    $names = @{}
    foreach ($file in $Files) {
        Assert-RegularFile -Path $file.FullName
        Assert-SafeFileName -Name $file.Name
        if ($names.ContainsKey($file.Name)) {
            throw "Duplicate archive filename: $($file.Name)"
        }
        $names[$file.Name] = $true
    }
    $stream = [IO.File]::Open($destinationPath, [IO.FileMode]::CreateNew)
    try {
        $archive = [IO.Compression.ZipArchive]::new(
            $stream,
            [IO.Compression.ZipArchiveMode]::Create,
            $true
        )
        try {
            foreach ($file in $Files) {
                [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile(
                    $archive,
                    $file.FullName,
                    $file.Name,
                    $level
                )
            }
        }
        finally {
            $archive.Dispose()
        }
    }
    finally {
        $stream.Dispose()
    }
}


function Test-ZipArchive {
    param(
        [System.IO.FileInfo[]]$Files,
        [string]$ArchivePath,
        [string]$Algorithm = $DEFAULT_HASH_ALGORITHM,
        [string[]]$Assemblies = $ZIP_ASSEMBLIES
    )
    Initialize-Assemblies -Assemblies $Assemblies
    Assert-RegularFile -Path $ArchivePath
    $fullPath = Get-FullFileSystemPath -Path $ArchivePath
    $archive = [IO.Compression.ZipFile]::OpenRead($fullPath)
    try {
        if ($archive.Entries.Count -ne $Files.Count) {
            return $false
        }
        $names = @{}
        foreach ($entry in $archive.Entries) {
            if ($entry.FullName -ne $entry.Name -or $names.ContainsKey($entry.Name)) {
                return $false
            }
            $names[$entry.Name] = $true
        }
        foreach ($file in $Files) {
            Assert-RegularFile -Path $file.FullName
            $entry = $archive.GetEntry($file.Name)
            if ($null -eq $entry -or $entry.Length -ne $file.Length) {
                return $false
            }
            $stream = $entry.Open()
            try {
                $archiveHash = (Get-FileHash -InputStream $stream -Algorithm $Algorithm -ErrorAction Stop).Hash
                $sourceHash = (Get-FileHash -LiteralPath $file.FullName -Algorithm $Algorithm -ErrorAction Stop).Hash
                if ($archiveHash -ne $sourceHash) {
                    return $false
                }
            }
            finally {
                $stream.Dispose()
            }
        }
        return $true
    }
    finally {
        $archive.Dispose()
    }
}


function Test-ZipEntries {
    param(
        [object[]]$Entries,
        [string[]]$Extensions,
        [string]$NamePattern
    )
    $names = @{}
    foreach ($entry in $Entries) {
        if ($entry.FullName -ne $entry.Name) {
            throw "Unsupported archive path: $($entry.FullName)"
        }
        if (-not (Test-AllowedFileName -Name $entry.Name -Extensions $Extensions -NamePattern $NamePattern)) {
            throw "Unexpected archive filename: $($entry.Name)"
        }
        if ($names.ContainsKey($entry.Name)) {
            throw "Duplicate archive filename: $($entry.Name)"
        }
        $names[$entry.Name] = $true
    }
    return $true
}


function Expand-ZipArchive {
    param(
        [string]$ArchivePath,
        [string]$Destination,
        [string[]]$Extensions,
        [string]$NamePattern,
        [string[]]$Assemblies = $ZIP_ASSEMBLIES
    )
    Initialize-Assemblies -Assemblies $Assemblies
    Assert-RegularFile -Path $ArchivePath
    Assert-Directory -Path $Destination
    $archiveFile = Get-FullFileSystemPath -Path $ArchivePath
    $destinationPath = Get-FullFileSystemPath -Path $Destination
    $archive = [IO.Compression.ZipFile]::OpenRead($archiveFile)
    try {
        [void](Test-ZipEntries -Entries @($archive.Entries) -Extensions $Extensions -NamePattern $NamePattern)
        foreach ($entry in $archive.Entries) {
            $target = Join-Path $destinationPath $entry.Name
            Assert-SafePath -Path $target -AllowMissing $true
            if (Test-Path -LiteralPath $target) {
                throw "Extraction destination already exists: $target"
            }
        }
        foreach ($entry in $archive.Entries) {
            $target = Join-Path $destinationPath $entry.Name
            [IO.Compression.ZipFileExtensions]::ExtractToFile($entry, $target, $false)
        }
    }
    finally {
        $archive.Dispose()
    }
}


function New-VerifiedBackup {
    param(
        [System.IO.FileInfo[]]$Files,
        [string]$Destination,
        [string]$CompressionLevel = $DEFAULT_COMPRESSION,
        [string]$Algorithm = $DEFAULT_HASH_ALGORITHM
    )
    $destinationPath = Get-FullFileSystemPath -Path $Destination
    Assert-SafePath -Path $destinationPath -AllowMissing $true
    $parent = Split-Path -Parent $destinationPath
    Assert-Directory -Path $parent
    if (Test-Path -LiteralPath $destinationPath) {
        throw "Backup destination already exists: $destinationPath"
    }
    $pending = Join-Path $parent ([guid]::NewGuid().ToString() + ".pending")
    try {
        New-ZipArchive -Files $Files -Destination $pending -CompressionLevel $CompressionLevel
        if (-not (Test-ZipArchive -Files $Files -ArchivePath $pending -Algorithm $Algorithm)) {
            throw "ZIP backup verification failed."
        }
        Publish-File -Source $pending -Destination $destinationPath
    }
    finally {
        if (Test-Path -LiteralPath $pending -PathType Leaf) {
            Remove-Item -LiteralPath $pending -Force -ErrorAction SilentlyContinue
        }
    }
}


# ==================================================
# SERVICE FUNCTIONS
# ==================================================

function Get-ServiceStatus {
    param(
        [string]$Name
    )
    return (Get-Service -Name $Name -ErrorAction Stop).Status.ToString()
}


function Get-ServiceStartupStatus {
    param(
        [string]$Name
    )
    $service = Get-Service -Name $Name -ErrorAction Stop
    return $service.StartType.ToString()
}


function Assert-ServiceStatus {
    param(
        [string]$Name,
        [string]$Status
    )
    if ((Get-ServiceStatus -Name $Name) -ne $Status) {
        throw "Service $Name is not $Status."
    }
}


function Stop-SystemService {
    param(
        [string]$Name,
        [int]$Timeout = $DEFAULT_SERVICE_TIMEOUT
    )
    $service = Get-Service -Name $Name -ErrorAction Stop
    if ($service.Status -ne "Stopped") {
        Stop-Service -Name $Name -ErrorAction Stop
        $service.WaitForStatus(
            [ServiceProcess.ServiceControllerStatus]::Stopped,
            [TimeSpan]::FromSeconds($Timeout)
        )
    }
    Assert-ServiceStatus -Name $Name -Status "Stopped"
}


function Start-SystemService {
    param(
        [string]$Name,
        [int]$Timeout = $DEFAULT_SERVICE_TIMEOUT
    )
    $service = Get-Service -Name $Name -ErrorAction Stop
    if ($service.Status -ne "Running") {
        if ($service.StartType -eq "Disabled") {
            throw "Service startup is disabled: $Name"
        }
        Start-Service -Name $Name -ErrorAction Stop
        $service.WaitForStatus(
            [ServiceProcess.ServiceControllerStatus]::Running,
            [TimeSpan]::FromSeconds($Timeout)
        )
    }
    Assert-ServiceStatus -Name $Name -Status "Running"
}


function Restart-SystemService {
    param(
        [string]$Name,
        [int]$Timeout = $DEFAULT_SERVICE_TIMEOUT
    )
    Assert-ServiceStatus -Name $Name -Status "Running"
    if ((Get-ServiceStartupStatus -Name $Name) -eq "Disabled") {
        throw "Cannot restart a disabled service: $Name"
    }
    try {
        Stop-SystemService -Name $Name -Timeout $Timeout
    }
    finally {
        Start-SystemService -Name $Name -Timeout $Timeout
    }
}


function Get-ServiceConfiguration {
    param(
        [string]$Name,
        [string]$RegistryPath,
        [string]$ComputerName,
        [bool]$RequireStable = $true
    )
    $status = Get-ServiceStatus -Name $Name
    $registry = Get-ItemProperty -LiteralPath $RegistryPath -ErrorAction Stop
    if ($RequireStable -and $status -notin @("Running", "Stopped")) {
        throw "Service is not in a stable state: $Name"
    }
    if ($registry.Start -notin @(2, 3, 4)) {
        throw "Unsupported service startup type: $Name"
    }
    return [PSCustomObject]@{
        Computer    = $ComputerName
        ServiceName = $Name
        Start       = [int]$registry.Start
        Delayed     = [int]$registry.DelayedAutoStart
        Running     = ($status -eq "Running")
        Status      = $status
    }
}


function Get-ServiceStartupMode {
    param(
        [int]$Start,
        [int]$Delayed
    )
    switch ($Start) {
        2 {
            if ($Delayed -eq 1) {
                return "delayed-auto"
            }
            return "auto"
        }
        3 {
            return "demand"
        }
        4 {
            return "disabled"
        }
        default {
            throw "Unsupported service startup mode: $Start"
        }
    }
}


function Test-ServiceConfiguration {
    param(
        [object]$Configuration,
        [string]$Name,
        [string]$ComputerName
    )
    if ($null -eq $Configuration) {
        return $false
    }
    if ($Configuration.Computer -ne $ComputerName) {
        return $false
    }
    if ($Configuration.ServiceName -ne $Name) {
        return $false
    }
    if ($Configuration.Start -notin @(2, 3, 4)) {
        return $false
    }
    if ($Configuration.Delayed -notin @(0, 1)) {
        return $false
    }
    if ($Configuration.Running -isnot [bool]) {
        return $false
    }
    return $true
}


function Compare-ServiceConfigurations {
    param(
        [object]$Expected,
        [object]$Actual
    )
    if ($null -eq $Expected -or $null -eq $Actual) {
        return $false
    }
    return (
        $Expected.Computer -eq $Actual.Computer -and
        $Expected.ServiceName -eq $Actual.ServiceName -and
        $Expected.Start -eq $Actual.Start -and
        $Expected.Running -eq $Actual.Running -and
        ($Expected.Start -ne 2 -or $Expected.Delayed -eq $Actual.Delayed)
    )
}


function Set-ServiceStartupMode {
    param(
        [string]$Name,
        [string]$ServiceControlPath,
        [ValidateSet("auto", "delayed-auto", "demand", "disabled")]
        [string]$Mode
    )
    $output = & $ServiceControlPath config $Name "start=" $Mode
    if ($LASTEXITCODE -ne 0) {
        throw ("Unable to configure service {0}: {1}" -f $Name, ($output -join " "))
    }
}


function Restore-ServiceConfiguration {
    param(
        [object]$Configuration,
        [string]$Name,
        [string]$RegistryPath,
        [string]$ComputerName,
        [string]$ServiceControlPath,
        [int]$Timeout = $DEFAULT_SERVICE_TIMEOUT
    )
    if (-not (Test-ServiceConfiguration -Configuration $Configuration -Name $Name -ComputerName $ComputerName)) {
        throw "Invalid saved service configuration."
    }
    $current = Get-ServiceConfiguration -Name $Name -RegistryPath $RegistryPath -ComputerName $ComputerName
    if (Compare-ServiceConfigurations -Expected $Configuration -Actual $current) {
        return
    }
    $mode = Get-ServiceStartupMode -Start $Configuration.Start -Delayed $Configuration.Delayed
    if (-not $Configuration.Running -and $current.Running) {
        Stop-SystemService -Name $Name -Timeout $Timeout
    }
    if ($Configuration.Running -and $mode -eq "disabled") {
        if ((Get-ServiceStatus -Name $Name) -ne "Running") {
            Set-ServiceStartupMode -Name $Name -ServiceControlPath $ServiceControlPath -Mode "demand"
            try {
                Start-SystemService -Name $Name -Timeout $Timeout
            }
            finally {
                Set-ServiceStartupMode -Name $Name -ServiceControlPath $ServiceControlPath -Mode $mode
            }
        }
        else {
            Set-ServiceStartupMode -Name $Name -ServiceControlPath $ServiceControlPath -Mode $mode
        }
    }
    else {
        Set-ServiceStartupMode -Name $Name -ServiceControlPath $ServiceControlPath -Mode $mode
        if ($Configuration.Running) {
            Start-SystemService -Name $Name -Timeout $Timeout
        }
    }
    $actual = Get-ServiceConfiguration -Name $Name -RegistryPath $RegistryPath -ComputerName $ComputerName
    if (-not (Compare-ServiceConfigurations -Expected $Configuration -Actual $actual)) {
        throw "Service configuration verification failed: $Name"
    }
}


function Disable-ServiceWithBackup {
    param(
        [string]$Name,
        [string]$RegistryPath,
        [string]$ComputerName,
        [string]$ServiceControlPath,
        [string]$BackupFile,
        [int]$Timeout = $DEFAULT_SERVICE_TIMEOUT
    )
    if (Test-Path -LiteralPath $BackupFile) {
        throw "An existing undo record must be restored first."
    }
    $parameters = @{
        Name         = $Name
        RegistryPath = $RegistryPath
        ComputerName = $ComputerName
    }
    $configuration = Get-ServiceConfiguration @parameters
    if ($configuration.Start -eq 4 -and -not $configuration.Running) {
        return
    }
    Write-JsonFile -Data $configuration -Path $BackupFile
    $saved = Read-JsonFile -Path $BackupFile
    if (-not (Compare-ServiceConfigurations -Expected $configuration -Actual $saved)) {
        throw "Service backup verification failed."
    }
    try {
        Stop-SystemService -Name $Name -Timeout $Timeout
        Set-ServiceStartupMode -Name $Name -ServiceControlPath $ServiceControlPath -Mode "disabled"
        $actual = Get-ServiceConfiguration @parameters
        if ($actual.Start -ne 4 -or $actual.Running) {
            throw "Service disable verification failed."
        }
    }
    catch {
        $originalError = $_
        try {
            Restore-ServiceConfiguration `
                @parameters `
                -Configuration $configuration `
                -ServiceControlPath $ServiceControlPath `
                -Timeout $Timeout
            Remove-Item -LiteralPath $BackupFile -ErrorAction Stop
        }
        catch {
            throw ("Operation failed: {0}. Rollback failed: {1}. Recovery file: {2}" -f `
                $originalError.Exception.Message, $_.Exception.Message, $BackupFile)
        }
        throw $originalError
    }
}


function Restore-ServiceFromBackup {
    param(
        [string]$Name,
        [string]$RegistryPath,
        [string]$ComputerName,
        [string]$ServiceControlPath,
        [string]$BackupFile,
        [int]$Timeout = $DEFAULT_SERVICE_TIMEOUT
    )
    if (-not (Test-Path -LiteralPath $BackupFile -PathType Leaf)) {
        return
    }
    $parameters = @{
        Name               = $Name
        RegistryPath       = $RegistryPath
        ComputerName       = $ComputerName
        ServiceControlPath = $ServiceControlPath
        Timeout            = $Timeout
    }
    $configuration = Read-JsonFile -Path $BackupFile
    if (-not (Test-ServiceConfiguration -Configuration $configuration -Name $Name -ComputerName $ComputerName)) {
        throw "Invalid service backup."
    }
    $current = Get-ServiceConfiguration -Name $Name -RegistryPath $RegistryPath -ComputerName $ComputerName
    try {
        Restore-ServiceConfiguration @parameters -Configuration $configuration
    }
    catch {
        $originalError = $_
        try {
            Restore-ServiceConfiguration @parameters -Configuration $current
        }
        catch {
            throw ("Restoration failed: {0}. Rollback failed: {1}. Recovery file: {2}" -f `
                $originalError.Exception.Message, $_.Exception.Message, $BackupFile)
        }
        throw $originalError
    }
    Remove-Item -LiteralPath $BackupFile -ErrorAction Stop
}


# ==================================================
# REGISTRY FUNCTIONS
# ==================================================

function Get-RegistryProperties {
    param(
        [string]$Path
    )
    if (-not (Test-Path -LiteralPath $Path -ErrorAction Stop)) {
        return $null
    }
    return Get-ItemProperty -LiteralPath $Path -ErrorAction Stop
}


function Get-RegistrySnapshot {
    param(
        [string]$Path,
        [string[]]$Properties
    )
    $exists = Test-Path -LiteralPath $Path -ErrorAction Stop
    $key = $null
    if ($exists) {
        $key = Get-Item -LiteralPath $Path -ErrorAction Stop
    }
    try {
        foreach ($property in $Properties) {
            $present = $exists -and ($key.GetValueNames() -contains $property)
            $value = $null
            $kind = $null
            if ($present) {
                $value = $key.GetValue(
                    $property,
                    $null,
                    [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames
                )
                $kind = $key.GetValueKind($property).ToString()
            }
            [PSCustomObject]@{
                Path       = $Path
                Name       = $property
                KeyPresent = $exists
                Present    = $present
                Value      = $value
                Type       = $kind
            }
        }
    }
    finally {
        if ($null -ne $key) {
            $key.Dispose()
        }
    }
}


function Get-RegistryConfiguration {
    param(
        [System.Collections.IDictionary]$RegistryProperties
    )
    foreach ($path in $RegistryProperties.Keys) {
        Get-RegistrySnapshot -Path $path -Properties $RegistryProperties[$path]
    }
}


function Remove-RegistryProperties {
    param(
        [string]$Path,
        [string[]]$Properties
    )
    if (-not (Test-Path -LiteralPath $Path -ErrorAction Stop)) {
        return
    }
    $key = Get-Item -LiteralPath $Path -ErrorAction Stop
    try {
        $names = @($key.GetValueNames())
    }
    finally {
        $key.Dispose()
    }
    foreach ($property in $Properties) {
        if ($names -contains $property) {
            Remove-ItemProperty -LiteralPath $Path -Name $property -ErrorAction Stop
        }
    }
}


function Test-RegistryPropertiesRemoved {
    param(
        [string]$Path,
        [string[]]$Properties
    )
    $snapshot = @(Get-RegistrySnapshot -Path $Path -Properties $Properties)
    foreach ($entry in $snapshot) {
        if ($entry.Present) {
            return $false
        }
    }
    return $true
}


function Convert-RegistryValue {
    param(
        [object]$Value,
        [string]$Type
    )
    switch ($Type) {
        "DWord" {
            return [int]$Value
        }
        "QWord" {
            return [long]$Value
        }
        "Binary" {
            return ,([byte[]]$Value)
        }
        "MultiString" {
            return ,([string[]]$Value)
        }
        "String" {
            return [string]$Value
        }
        "ExpandString" {
            return [string]$Value
        }
        default {
            throw "Unsupported registry value type: $Type"
        }
    }
}


function Set-RegistryValue {
    param(
        [string]$Path,
        [string]$Name,
        [object]$Value,
        [string]$Type
    )
    $converted = Convert-RegistryValue -Value $Value -Type $Type
    if (-not (Test-Path -LiteralPath $Path -ErrorAction Stop)) {
        New-Item -Path $Path -Force -ErrorAction Stop | Out-Null
    }
    New-ItemProperty `
        -LiteralPath $Path `
        -Name $Name `
        -Value $converted `
        -PropertyType $Type `
        -Force `
        -ErrorAction Stop | Out-Null
}


function Test-RegistrySnapshotStructure {
    param(
        [object[]]$Snapshot,
        [System.Collections.IDictionary]$RegistryProperties
    )
    $seen = @{}
    foreach ($entry in $Snapshot) {
        if ([string]::IsNullOrWhiteSpace($entry.Path)) {
            return $false
        }
        if ([string]::IsNullOrWhiteSpace($entry.Name)) {
            return $false
        }
        if ($entry.Present -isnot [bool]) {
            return $false
        }
        $identity = $entry.Path + "|" + $entry.Name
        if ($seen.ContainsKey($identity)) {
            return $false
        }
        $seen[$identity] = $true
        if ($RegistryProperties) {
            if (-not $RegistryProperties.Contains($entry.Path)) {
                return $false
            }
            if ($entry.Name -notin $RegistryProperties[$entry.Path]) {
                return $false
            }
        }
        if ($entry.Present) {
            try {
                [void](Convert-RegistryValue -Value $entry.Value -Type $entry.Type)
            }
            catch {
                return $false
            }
        }
    }
    if ($RegistryProperties) {
        $expectedCount = 0
        foreach ($path in $RegistryProperties.Keys) {
            $expectedCount += @($RegistryProperties[$path]).Count
        }
        if ($Snapshot.Count -ne $expectedCount) {
            return $false
        }
    }
    return $true
}


function Restore-RegistrySnapshot {
    param(
        [object[]]$Snapshot,
        [System.Collections.IDictionary]$RegistryProperties
    )
    if (-not (Test-RegistrySnapshotStructure -Snapshot $Snapshot -RegistryProperties $RegistryProperties)) {
        throw "Invalid registry snapshot."
    }
    foreach ($entry in $Snapshot) {
        if ($entry.Present) {
            Set-RegistryValue -Path $entry.Path -Name $entry.Name -Value $entry.Value -Type $entry.Type
        }
        else {
            Remove-RegistryProperties -Path $entry.Path -Properties @($entry.Name)
        }
    }
}


function Test-RegistrySnapshot {
    param(
        [object[]]$Snapshot
    )
    foreach ($entry in $Snapshot) {
        $actual = Get-RegistrySnapshot -Path $entry.Path -Properties @($entry.Name)
        if ($actual.Present -ne $entry.Present) {
            return $false
        }
        if (-not $entry.Present) {
            continue
        }
        if ($actual.Type -ne $entry.Type) {
            return $false
        }
        $expectedValue = Convert-RegistryValue -Value $entry.Value -Type $entry.Type
        $actualValue = Convert-RegistryValue -Value $actual.Value -Type $actual.Type
        if (-not (Compare-Objects -Expected $expectedValue -Actual $actualValue)) {
            return $false
        }
    }
    return $true
}


# ==================================================
# CONFIGURATION BACKUP FUNCTIONS
# ==================================================

function New-ConfigurationBackup {
    param(
        [string]$ComputerName,
        [System.Collections.IDictionary]$Configuration,
        [string]$Destination
    )
    $backup = [ordered]@{
        Computer = $ComputerName
        Created  = (Get-Date).ToString("o")
    }
    foreach ($key in $Configuration.Keys) {
        if ($backup.Contains($key)) {
            throw "Reserved configuration field: $key"
        }
        $backup[$key] = $Configuration[$key]
    }
    Write-JsonFile -Data $backup -Path $Destination
    return $Destination
}


function Test-ConfigurationComputer {
    param(
        [object]$Configuration,
        [string]$ComputerName
    )
    if ($null -eq $Configuration) {
        return $false
    }
    return ($Configuration.Computer -eq $ComputerName)
}


function Read-ConfigurationBackup {
    param(
        [string]$Path,
        [string]$ComputerName,
        [string[]]$RequiredProperties
    )
    $configuration = Read-JsonFile -Path $Path
    if (-not (Test-ConfigurationComputer -Configuration $configuration -ComputerName $ComputerName)) {
        throw "Configuration backup belongs to another computer."
    }
    foreach ($property in $RequiredProperties) {
        if ($null -eq $configuration.PSObject.Properties[$property]) {
            throw "Missing configuration property: $property"
        }
    }
    return $configuration
}


# ==================================================
# MODULE EXPORTS
# ==================================================

Export-ModuleMember -Function @(
    "Test-Administrator",
    "Initialize-Assemblies",
    "Get-ExecutionPolicyStatus",
    "Get-WindowsBuild",
    "Open-SystemSettings",
    "Show-Menu",
    "Invoke-Menu",
    "Confirm-Operation",
    "Select-Item",
    "Get-FullFileSystemPath",
    "Assert-SafePath",
    "Assert-Directory",
    "Assert-RegularFile",
    "Assert-SafeFileName",
    "Test-AllowedFileName",
    "Initialize-Directory",
    "New-TemporaryDirectory",
    "Get-DirectoryItems",
    "Remove-Directory",
    "Open-Directory",
    "Get-DirectoryFiles",
    "Get-DirectoryStatistics",
    "Copy-Files",
    "Remove-Files",
    "Compare-FileHashes",
    "Test-CopiedFiles",
    "Get-TimestampedFilePath",
    "Get-BackupFiles",
    "Publish-File",
    "Compare-Objects",
    "Read-JsonFile",
    "Write-JsonFile",
    "New-VerifiedJsonBackup",
    "New-ZipArchive",
    "Test-ZipArchive",
    "Test-ZipEntries",
    "Expand-ZipArchive",
    "New-VerifiedBackup",
    "Get-ServiceStatus",
    "Get-ServiceStartupStatus",
    "Assert-ServiceStatus",
    "Stop-SystemService",
    "Start-SystemService",
    "Restart-SystemService",
    "Get-ServiceConfiguration",
    "Get-ServiceStartupMode",
    "Test-ServiceConfiguration",
    "Compare-ServiceConfigurations",
    "Set-ServiceStartupMode",
    "Restore-ServiceConfiguration",
    "Disable-ServiceWithBackup",
    "Restore-ServiceFromBackup",
    "Get-RegistryProperties",
    "Get-RegistrySnapshot",
    "Get-RegistryConfiguration",
    "Remove-RegistryProperties",
    "Test-RegistryPropertiesRemoved",
    "Convert-RegistryValue",
    "Set-RegistryValue",
    "Test-RegistrySnapshotStructure",
    "Restore-RegistrySnapshot",
    "Test-RegistrySnapshot",
    "New-ConfigurationBackup",
    "Test-ConfigurationComputer",
    "Read-ConfigurationBackup"
)