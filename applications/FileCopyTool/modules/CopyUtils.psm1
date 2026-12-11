#requires -Version 5.1

# ==================================================
# COPY PREPARATION
# ==================================================

function Get-CopyDecision {
    param($Entry, [string]$Policy)
    if ([IO.Directory]::Exists($Entry.Destination)) {
        throw "Destination is a directory: $($Entry.Destination)"
    }
    if (-not [IO.File]::Exists($Entry.Destination)) { return 'New' }
    if ($Policy -eq 'Skip existing') { return 'Skip' }
    if ($Policy -eq 'Copy newer' -and [IO.File]::GetLastWriteTimeUtc($Entry.Destination) -ge $Entry.LastWriteTimeUtc) { return 'Skip' }
    return 'Replace'
}


function New-CopyTransfer {
    param($Entry, [string]$Decision)
    $parent = [IO.Path]::GetDirectoryName($Entry.Destination)
    [void][IO.Directory]::CreateDirectory($parent)
    $temporary = Join-Path $parent ('.filecopy-' + [guid]::NewGuid().ToString('N') + '.tmp')
    $inputStream = $null
    $outputStream = $null
    try {
        $inputStream = [IO.File]::Open($Entry.Source, 'Open', 'Read', 'Read')
        if ($inputStream.Length -ne $Entry.Length -or [IO.File]::GetLastWriteTimeUtc($Entry.Source) -ne $Entry.LastWriteTimeUtc) {
            throw 'Source changed after preview.'
        }
        $outputStream = [IO.File]::Open($temporary, 'CreateNew', 'Write', 'None')
        return @{ Entry = $Entry; Decision = $Decision; Temporary = $temporary; Input = $inputStream; Output = $outputStream }
    }
    catch {
        if ($inputStream) { $inputStream.Dispose() }
        if ($outputStream) { $outputStream.Dispose(); [IO.File]::Delete($temporary) }
        throw
    }
}


# ==================================================
# COPY EXECUTION AND VERIFICATION
# ==================================================

function Copy-TransferChunk {
    param([hashtable]$Transfer, [byte[]]$Buffer)
    $count = $Transfer.Input.Read($Buffer, 0, $Buffer.Length)
    if ($count -gt 0) { $Transfer.Output.Write($Buffer, 0, $count) }
    return $count
}


function Complete-CopyTransfer {
    param([hashtable]$Transfer, [bool]$VerifyHash)
    $entry = $Transfer.Entry
    $Transfer.Output.Dispose()
    $Transfer.Input.Dispose()
    if ([IO.File]::GetLastWriteTimeUtc($entry.Source) -ne $entry.LastWriteTimeUtc) { throw 'Source changed during copy.' }
    $info = Get-Item -LiteralPath $Transfer.Temporary -Force -ErrorAction Stop
    if ($info.Length -ne $entry.Length) { throw 'File size verification failed.' }
    if ($VerifyHash) {
        $sourceHash = Get-FileHash -LiteralPath $entry.Source -Algorithm SHA256 -ErrorAction Stop
        $copyHash = Get-FileHash -LiteralPath $Transfer.Temporary -Algorithm SHA256 -ErrorAction Stop
        if ($sourceHash.Hash -ne $copyHash.Hash) { throw 'SHA256 verification failed.' }
    }
    [IO.File]::SetLastWriteTimeUtc($Transfer.Temporary, $entry.LastWriteTimeUtc)
    if ($Transfer.Decision -eq 'Replace') {
        [IO.File]::Replace($Transfer.Temporary, $entry.Destination, $null)
    }
    else {
        [IO.File]::Move($Transfer.Temporary, $entry.Destination)
    }
}


function Remove-CopyTransfer {
    param([hashtable]$Transfer)
    $Transfer.Input.Dispose()
    $Transfer.Output.Dispose()
    if ([IO.File]::Exists($Transfer.Temporary)) { [IO.File]::Delete($Transfer.Temporary) }
}


Export-ModuleMember -Function @('Get-CopyDecision', 'New-CopyTransfer', 'Copy-TransferChunk', 'Complete-CopyTransfer', 'Remove-CopyTransfer')
