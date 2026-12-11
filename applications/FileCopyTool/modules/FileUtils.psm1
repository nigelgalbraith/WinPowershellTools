#requires -Version 5.1

# ==================================================
# PATH RESOLUTION AND SAFETY
# ==================================================

function Resolve-DirectoryPath {
    param([Parameter(Mandatory)][string]$Path)
    $expanded = [Environment]::ExpandEnvironmentVariables($Path.Trim())
    if ($expanded -notmatch '^(?:[a-zA-Z]:[\\/]|\\\\[^\\]+\\[^\\]+)') {
        throw 'Select an absolute directory path.'
    }
    $full = [IO.Path]::GetFullPath($expanded)
    if (-not [IO.Directory]::Exists($full)) {
        throw "Directory does not exist: $full"
    }
    $root = [IO.Path]::GetPathRoot($full)
    if ($full.Length -gt $root.Length) { $full = $full.TrimEnd('\') }
    return $full
}


function Assert-SafePath {
    param([Parameter(Mandatory)][string]$Path)
    $current = $Path
    while ($current) {
        try {
            $attributes = [IO.File]::GetAttributes($current)
            if ($attributes -band ([IO.FileAttributes]::ReparsePoint -bor [IO.FileAttributes]::Offline)) {
                throw "Linked or offline path not allowed: $current"
            }
        }
        catch [IO.FileNotFoundException] {
        }
        catch [IO.DirectoryNotFoundException] {
        }
        $current = [IO.Path]::GetDirectoryName($current)
    }
}


function Test-DirectoryPaths {
    param([string]$Source, [string]$Destination)
    $sourcePrefix = $Source.TrimEnd('\') + '\'
    $destinationPrefix = $Destination.TrimEnd('\') + '\'
    if ($sourcePrefix.StartsWith($destinationPrefix, [StringComparison]::OrdinalIgnoreCase) -or
        $destinationPrefix.StartsWith($sourcePrefix, [StringComparison]::OrdinalIgnoreCase)) {
        throw 'Source and destination must not overlap.'
    }
}


# ==================================================
# COPY LIST CONSTRUCTION
# ==================================================

function Get-CopyPlan {
    param([string]$Source, [string]$Destination, [hashtable]$Selection)
    $pending = New-Object 'System.Collections.Generic.Stack[object]'
    $files = New-Object 'System.Collections.Generic.List[object]'
    $directories = New-Object 'System.Collections.Generic.List[string]'
    $issues = New-Object 'System.Collections.Generic.List[string]'
    [long]$bytes = 0
    $prefix = $Source.TrimEnd('\') + '\'
    $pending.Push(@{ Path = $Source; Selected = $false })
    while ($pending.Count -gt 0) {
        $entry = $pending.Pop()
        $path = $entry.Path
        $selected = $entry.Selected
        if ($Selection.ContainsKey($path)) {
            $selected = $Selection[$path]
        }
        if (-not $selected -and -not $Selection.ContainsKey($path)) {
            continue
        }
        try {
            $item = Get-Item -LiteralPath $path -Force -ErrorAction Stop
            if ($item.Attributes -band ([IO.FileAttributes]::ReparsePoint -bor [IO.FileAttributes]::Offline)) {
                if ($selected) { $issues.Add("Skipped linked or offline item: $path") }
                continue
            }
            $target = $Destination
            if ($path -ne $Source) {
                $relative = $path.Substring($prefix.Length)
                $target = Join-Path $Destination $relative
            }
            if ($item.PSIsContainer) {
                if ($selected) { $directories.Add($target) }
                foreach ($child in (Get-ChildItem -LiteralPath $path -Force -ErrorAction Stop)) {
                    $pending.Push(@{ Path = $child.FullName; Selected = $selected })
                }
            }
            elseif ($selected) {
                $files.Add([PSCustomObject]@{ Source = $path; Destination = $target; Length = $item.Length; LastWriteTimeUtc = $item.LastWriteTimeUtc })
                $bytes += $item.Length
            }
        }
        catch {
            $issues.Add("${path}: $($_.Exception.Message)")
        }
    }
    return [PSCustomObject]@{ Files = $files; Directories = $directories; Issues = $issues; Bytes = $bytes }
}


Export-ModuleMember -Function @('Resolve-DirectoryPath', 'Assert-SafePath', 'Test-DirectoryPaths', 'Get-CopyPlan')
