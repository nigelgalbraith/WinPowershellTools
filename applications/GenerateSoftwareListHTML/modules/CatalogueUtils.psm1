#requires -Version 5.1

# ==================================================
# CATALOGUE READING
# ==================================================

function Read-Catalogue {
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        throw "Catalogue file does not exist: $Path"
    }
    $applications = @(Import-Csv -LiteralPath $Path -Encoding UTF8 -ErrorAction Stop)
    if ($applications.Count -eq 0) {
        throw 'The catalogue is empty.'
    }
    foreach ($property in @('PackageId', 'Name', 'Version')) {
        if ($property -notin $applications[0].PSObject.Properties.Name) {
            throw "Missing catalogue property: $property"
        }
    }
    $applications = @(
        $applications |
            Where-Object {
                -not [string]::IsNullOrWhiteSpace($_.PackageId) -and
                -not [string]::IsNullOrWhiteSpace($_.Name)
            } |
            Sort-Object -Property PackageId -Unique |
            Sort-Object -Property Name, PackageId
    )
    if ($applications.Count -eq 0) {
        throw 'The catalogue contains no valid applications.'
    }
    return $applications
}


# ==================================================
# CATALOGUE DOWNLOAD
# ==================================================

function Download-Catalogue {
    param(
        [Parameter(Mandatory)]
        [string]$Url,
        [Parameter(Mandatory)]
        [string]$Destination,
        [Parameter(Mandatory)]
        [ValidateRange(1, 600)]
        [int]$Timeout
    )
    Invoke-WebRequest `
        -Uri $Url `
        -OutFile $Destination `
        -UseBasicParsing `
        -TimeoutSec $Timeout `
        -ErrorAction Stop
    if (-not (Test-Path -LiteralPath $Destination -PathType Leaf)) {
        throw 'Catalogue download did not produce a file.'
    }
    if ((Get-Item -LiteralPath $Destination).Length -eq 0) {
        throw 'The downloaded catalogue is empty.'
    }
}


# ==================================================
# CATALOGUE CACHE
# ==================================================

function Get-CatalogueCacheStatus {
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )
    $exists = Test-Path -LiteralPath $Path -PathType Leaf
    $size = 0
    $lastUpdated = $null
    if ($exists) {
        $file = Get-Item -LiteralPath $Path -ErrorAction Stop
        $size = $file.Length
        $lastUpdated = $file.LastWriteTime
    }
    return [PSCustomObject]@{
        Path = $Path
        Exists = $exists
        Size = $size
        LastUpdated = $lastUpdated
    }
}


function Save-CatalogueCache {
    param(
        [Parameter(Mandatory)]
        [string]$Source,
        [Parameter(Mandatory)]
        [string]$Destination
    )
    if (-not (Test-Path -LiteralPath $Source -PathType Leaf)) {
        throw "Catalogue source file does not exist: $Source"
    }
    $directory = Split-Path -Parent $Destination
    [void][System.IO.Directory]::CreateDirectory($directory)
    $temporaryFile = Join-Path $directory ([guid]::NewGuid().ToString() + '.tmp')
    try {
        [System.IO.File]::Copy($Source, $temporaryFile)
        if ([System.IO.File]::Exists($Destination)) {
            [System.IO.File]::Replace(
                $temporaryFile,
                $Destination,
                [System.Management.Automation.Language.NullString]::Value
            )
        }
        else {
            [System.IO.File]::Move($temporaryFile, $Destination)
        }
    }
    finally {
        if ([System.IO.File]::Exists($temporaryFile)) {
            [System.IO.File]::Delete($temporaryFile)
        }
    }
}


# ==================================================
# CATALOGUE FILTERING
# ==================================================

function Find-CatalogueApplications {
    param(
        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [object[]]$Applications,
        [AllowEmptyString()]
        [string]$Query = '',
        [AllowEmptyCollection()]
        [string[]]$SelectedApplications = @(),
        [bool]$SelectedOnly = $false
    )
    $query = $Query.Trim()
    $selected = @{}
    if ($SelectedOnly) {
        foreach ($packageId in $SelectedApplications) {
            $selected[$packageId] = $true
        }
    }
    foreach ($application in $Applications) {
        if ($SelectedOnly -and -not $selected.ContainsKey($application.PackageId)) {
            continue
        }
        if ($query) {
            $nameMatch = $application.Name.IndexOf(
                $query,
                [System.StringComparison]::OrdinalIgnoreCase
            ) -ge 0
            $idMatch = $application.PackageId.IndexOf(
                $query,
                [System.StringComparison]::OrdinalIgnoreCase
            ) -ge 0
            if (-not $nameMatch -and -not $idMatch) {
                continue
            }
        }
        $application
    }
}


# ==================================================
# CATALOGUE MATCHING
# ==================================================

function Match-CatalogueApplications {
    param(
        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [object[]]$Applications,
        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [string[]]$SoftwareNames
    )
    $names = @{}
    foreach ($name in $SoftwareNames) {
        if (-not [string]::IsNullOrWhiteSpace($name)) {
            $names[$name.Trim()] = $true
        }
    }
    foreach ($application in $Applications) {
        if ($names.ContainsKey($application.Name) -or
            $names.ContainsKey($application.PackageId)) {
            $application
        }
    }
}


# ==================================================
# UNMATCHED APPLICATIONS
# ==================================================

function Get-UnmatchedApplications {
    param(
        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [object[]]$MatchedApplications,
        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [string[]]$SoftwareNames
    )
    $names = @{}
    foreach ($application in $MatchedApplications) {
        $names[$application.Name] = $true
        $names[$application.PackageId] = $true
    }
    $unmatched = foreach ($name in $SoftwareNames) {
        if (-not [string]::IsNullOrWhiteSpace($name)) {
            $name = $name.Trim()
            if (-not $names.ContainsKey($name)) {
                $name
            }
        }
    }
    return $unmatched | Sort-Object -Unique
}


# ==================================================
# MODULE EXPORTS
# ==================================================

Export-ModuleMember -Function @(
    'Read-Catalogue'
    'Download-Catalogue'
    'Get-CatalogueCacheStatus'
    'Save-CatalogueCache'
    'Find-CatalogueApplications'
    'Match-CatalogueApplications'
    'Get-UnmatchedApplications'
)