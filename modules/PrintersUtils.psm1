#requires -Version 5.1

function Get-QueueFiles {
    param(
        [string]$Path,
        [string[]]$Extensions
    )
    Get-DirectoryFiles -Path $Path -Extensions $Extensions -AllowDirectories $true -RejectUnexpectedFiles $false
}



function Get-PrinterStatus {
    param(
        [hashtable]$Config
    )
    $service = Get-Service -Name $Config.ServiceName -ErrorAction Stop
    $files = @(Get-QueueFiles `
        -Path $Config.SpoolerPath `
        -Extensions $Config.Extensions)
    $backups = @(Get-BackupFiles `
        -Path $Config.BackupPath `
        -Filter $Config.BackupFilter `
        -Prefixes @($Config.BackupPrefix, $Config.RestorePrefix))
    return [ordered]@{
        "Spooler status" = $service.Status
        "Startup type"   = $service.StartType
        "Spool files"    = $files.Count
        "Backups found"  = $backups.Count
        "Backup folder"  = $Config.BackupPath
    }
}


function Backup-PrintQueue {
    param(
        [hashtable]$Config,
        [string]$Prefix
    )
    $files = @(Get-QueueFiles `
        -Path $Config.SpoolerPath `
        -Extensions $Config.Extensions)
    if ($files.Count -eq 0) {
        return
    }
    $timestamp = Get-Date -Format $Config.TimestampFormat
    $filename = "$Prefix-$timestamp$($Config.BackupExtension)"
    $backup = Join-Path $Config.BackupPath $filename
    New-VerifiedBackup -Files $files -Destination $backup
    Write-Host "Backup created: $backup" -ForegroundColor Green
}


function Reset-PrintQueue {
    param(
        [hashtable]$Config
    )
    $wasRunning = (Get-Service -Name $Config.ServiceName -ErrorAction Stop).Status -eq "Running"
    Stop-Service -Name $Config.ServiceName -ErrorAction Stop
    try {
        Backup-PrintQueue -Config $Config -Prefix $Config.BackupPrefix
        Get-QueueFiles `
            -Path $Config.SpoolerPath `
            -Extensions $Config.Extensions |
            Remove-Item -Force -ErrorAction Stop
        Write-Host "Print queue cleared." -ForegroundColor Green
    }
    finally {
        if ($wasRunning) {
            Start-Service -Name $Config.ServiceName -ErrorAction Stop
        }
    }
}


function Restore-PrintQueue {
    param(
        [hashtable]$Config
    )
    $backups = @(Get-BackupFiles `
        -Path $Config.BackupPath `
        -Filter $Config.BackupFilter `
        -Prefixes @($Config.BackupPrefix, $Config.RestorePrefix))
    if ($backups.Count -eq 0) {
        Write-Host "No queue backups found." -ForegroundColor Yellow
        return
    }
    $backup = Select-Item `
        -Items $backups `
        -DisplayProperty "Name" `
        -Prompt $Config.RestorePrompt `
        -CancelLabel $Config.CancelLabel
    if ($null -eq $backup) {
        return
    }
    Write-Host "Selected backup: $($backup.Name)" -ForegroundColor Cyan
    if (-not (Confirm-Operation `
        -Message $Config.RestoreConfirm `
        -Prompt $Config.ConfirmPrompt `
        -Response $Config.ConfirmResponse)) {
        return
    }
    $wasRunning = (Get-Service -Name $Config.ServiceName -ErrorAction Stop).Status -eq "Running"
    Stop-Service -Name $Config.ServiceName -ErrorAction Stop
    try {
        Backup-PrintQueue -Config $Config -Prefix $Config.RestorePrefix
        Get-QueueFiles `
            -Path $Config.SpoolerPath `
            -Extensions $Config.Extensions |
            Remove-Item -Force -ErrorAction Stop
        Expand-ZipArchive -ArchivePath $backup.FullName -Destination $Config.SpoolerPath -Extensions $Config.Extensions
        Write-Host "Print queue restored." -ForegroundColor Green
    }
    finally {
        if ($wasRunning) {
            Start-Service -Name $Config.ServiceName -ErrorAction Stop
        }
    }
}


function Show-PrinterStatus {
    param([hashtable]$Config)
    if ((Get-Service -Name $Config.ServiceName -ErrorAction Stop).Status -eq "Running") {
        Get-Printer -ErrorAction Stop | Format-Table Name, DriverName, PortName, PrinterStatus -AutoSize | Out-Host
    }
    else {
        Write-Host "Print Spooler is not running." -ForegroundColor Yellow
    }
}


Export-ModuleMember -Function @(
    "Get-QueueFiles",
    "Get-PrinterStatus",
    "Backup-PrintQueue",
    "Reset-PrintQueue",
    "Restore-PrintQueue",
    "Show-PrinterStatus"
)
