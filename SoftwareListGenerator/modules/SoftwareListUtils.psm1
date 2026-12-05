#requires -Version 5.1

# ==================================================
# SOFTWARE LIST VALIDATION
# ==================================================

function ConvertTo-SoftwareList {
    param(
        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [AllowEmptyString()]
        [string[]]$Applications
    )
    $applications = @(
        $Applications |
            ForEach-Object { $_.Trim() } |
            Where-Object { $_ -and -not $_.StartsWith('#') }
    )
    foreach ($application in $applications) {
        if ($application -notmatch '^[A-Za-z0-9][A-Za-z0-9._+-]*$') {
            throw "Invalid WinGet package ID: $application"
        }
    }
    $applications | Sort-Object -Unique
}


# ==================================================
# SOFTWARE LIST READING
# ==================================================

function Read-SoftwareList {
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        throw "Software list does not exist: $Path"
    }
    Get-Content -LiteralPath $Path -Encoding UTF8 -ErrorAction Stop
}


# ==================================================
# SOFTWARE LIST SAVING
# ==================================================

function Save-SoftwareList {
    param(
        [Parameter(Mandatory)]
        [string]$Path,
        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [string[]]$Applications
    )
    $directory = Split-Path -Parent $Path
    [void][System.IO.Directory]::CreateDirectory($directory)
    $temporaryFile = Join-Path $directory ([guid]::NewGuid().ToString() + '.tmp')
    $encoding = New-Object System.Text.UTF8Encoding($false)
    try {
        [System.IO.File]::WriteAllLines(
            $temporaryFile,
            $Applications,
            $encoding
        )
        if ([System.IO.File]::Exists($Path)) {
            [System.IO.File]::Replace(
                $temporaryFile,
                $Path,
                [System.Management.Automation.Language.NullString]::Value
            )
        }
        else {
            [System.IO.File]::Move($temporaryFile, $Path)
        }
    }
    finally {
        if ([System.IO.File]::Exists($temporaryFile)) {
            [System.IO.File]::Delete($temporaryFile)
        }
    }
    return Get-Item -LiteralPath $Path -ErrorAction Stop
}


# ==================================================
# MODULE EXPORTS
# ==================================================

Export-ModuleMember -Function @(
    'ConvertTo-SoftwareList'
    'Read-SoftwareList'
    'Save-SoftwareList'
)