
#requires -Version 5.1

# ==================================================
# STATUS FUNCTIONS
# ==================================================

function Get-QueueFiles {
    param(
        [string]$Path,
        [string[]]$Extensions
    )
    Get-DirectoryFiles `
        -Path $Path `
        -Extensions $Extensions `
        -AllowDirectories $true `
        -RejectUnexpectedFiles $false
}


function Get-PrinterNames {
    Get-Printer -ErrorAction Stop |
        Sort-Object Name |
        Select-Object -ExpandProperty Name
}


function Get-PrinterStatus {
    param(
        [hashtable]$Config
    )
    $service = Get-Service -Name $Config.ServiceName -ErrorAction Stop
    $files = @(Get-QueueFiles `
        -Path $Config.SpoolerPath `
        -Extensions $Config.Extensions)
    $queueBackups = @(Get-BackupFiles `
        -Path $Config.BackupPath `
        -Filter $Config.BackupFilter `
        -Prefixes @($Config.BackupPrefix, $Config.RestorePrefix))
    $configurationBackups = @(Get-BackupFiles `
        -Path $Config.BackupPath `
        -Filter $Config.ConfigurationBackupFilter `
        -Prefixes @($Config.ConfigurationBackupPrefix))
    $printers = @()
    $drivers = @()
    if ($service.Status -eq 'Running') {
        $printers = @(Get-Printer -ErrorAction Stop)
        $drivers = @(Get-PrinterDriver -ErrorAction Stop)
    }
    return [ordered]@{
        'Spooler status'        = $service.Status
        'Startup type'          = $service.StartType
        'Installed printers'    = if ($service.Status -eq 'Running') { $printers.Count } else { 'Unavailable' }
        'Installed drivers'     = if ($service.Status -eq 'Running') { $drivers.Count } else { 'Unavailable' }
        'Spool files'           = $files.Count
        'Queue backups'         = $queueBackups.Count
        'Configuration backups' = $configurationBackups.Count
        'Backup folder'         = $Config.BackupPath
    }
}


function Show-PrinterStatus {
    param(
        [hashtable]$Config
    )
    $status = Get-PrinterStatus -Config $Config
    [PSCustomObject]$status | Format-List | Out-Host
    if ($status['Spooler status'] -eq 'Running') {
        Get-Printer -ErrorAction Stop |
            Format-Table Name, DriverName, PortName, PrinterStatus -AutoSize |
            Out-Host
    }
}


function Get-AllPrintJobs {
    foreach ($printer in @(Get-PrinterNames)) {
        Get-PrintJob -PrinterName $printer -ErrorAction Stop
    }
}


# ==================================================
# PRINT QUEUE FUNCTIONS
# ==================================================

function Reset-PrinterQueues {
    param(
        [Parameter(Mandatory = $true)]
        [string[]]$PrinterNames
    )
    $installedPrinters = @(Get-PrinterNames)
    foreach ($printer in $PrinterNames) {
        if ($printer -notin $installedPrinters) {
            throw "Printer not found: $printer"
        }
    }
    foreach ($printer in $PrinterNames) {
        $jobs = @(Get-PrintJob -PrinterName $printer -ErrorAction Stop)
        foreach ($job in $jobs) {
            Remove-PrintJob `
                -InputObject $job `
                -Confirm:$false `
                -ErrorAction Stop
        }
        $remaining = @(Get-PrintJob -PrinterName $printer -ErrorAction Stop)
        if ($remaining.Count -gt 0) {
            throw "Print queue could not be completely cleared: $printer"
        }
        Write-Host "Printer queue reset: $printer ($($jobs.Count) jobs removed)." -ForegroundColor Green
    }
}


function Backup-PrintQueue {
    param(
        [hashtable]$Config,
        [string]$Prefix
    )
    if (-not $Prefix) {
        $Prefix = $Config.BackupPrefix
    }
    $service = Get-Service -Name $Config.ServiceName -ErrorAction Stop
    if ($service.Status -notin @('Running', 'Stopped')) {
        throw "Unexpected Print Spooler state: $($service.Status)"
    }
    $wasRunning = $service.Status -eq 'Running'
    if ($wasRunning) {
        Stop-Service -Name $Config.ServiceName -ErrorAction Stop
    }
    try {
        $files = @(Get-QueueFiles `
            -Path $Config.SpoolerPath `
            -Extensions $Config.Extensions)
        if ($files.Count -eq 0) {
            Write-Host 'No spool files to back up.' -ForegroundColor Cyan
            return
        }
        $backup = Get-TimestampedFilePath `
            -Path $Config.BackupPath `
            -Prefix $Prefix `
            -Extension $Config.BackupExtension `
            -TimestampFormat $Config.TimestampFormat
        New-VerifiedBackup -Files $files -Destination $backup
        Write-Host "Queue backup created: $backup" -ForegroundColor Green
    }
    finally {
        if ($wasRunning) {
            Start-Service -Name $Config.ServiceName -ErrorAction Stop
        }
    }
}


function Clear-PrintQueue {
    param(
        [hashtable]$Config
    )
    $service = Get-Service -Name $Config.ServiceName -ErrorAction Stop
    if ($service.Status -ne 'Stopped') {
        throw 'The Print Spooler must be stopped before clearing the queue.'
    }
    $files = @(Get-QueueFiles `
        -Path $Config.SpoolerPath `
        -Extensions $Config.Extensions)
    foreach ($file in $files) {
        Remove-Item -LiteralPath $file.FullName -Force -ErrorAction Stop
    }
    $remaining = @(Get-QueueFiles `
        -Path $Config.SpoolerPath `
        -Extensions $Config.Extensions)
    if ($remaining.Count -gt 0) {
        throw 'Print queue could not be completely cleared.'
    }
    Write-Host "Print queue cleared: $($files.Count) spool files removed." -ForegroundColor Green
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
        Write-Host 'No queue backups found.' -ForegroundColor Yellow
        return
    }
    $backup = Select-Item `
        -Items $backups `
        -DisplayProperty 'Name' `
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
    $service = Get-Service -Name $Config.ServiceName -ErrorAction Stop
    if ($service.Status -notin @('Running', 'Stopped')) {
        throw "Unexpected Print Spooler state: $($service.Status)"
    }
    $wasRunning = $service.Status -eq 'Running'
    Stop-Service -Name $Config.ServiceName -ErrorAction Stop
    try {
        Backup-PrintQueue -Config $Config -Prefix $Config.RestorePrefix
        Clear-PrintQueue -Config $Config
        Expand-ZipArchive `
            -ArchivePath $backup.FullName `
            -Destination $Config.SpoolerPath `
            -Extensions $Config.Extensions
        Write-Host 'Print queue restored.' -ForegroundColor Green
    }
    finally {
        if ($wasRunning) {
            Start-Service -Name $Config.ServiceName -ErrorAction Stop
        }
    }
}


# ==================================================
# PRINTER MANAGEMENT FUNCTIONS
# ==================================================

function Remove-Printers {
    param(
        [Parameter(Mandatory = $true)]
        [string[]]$PrinterNames
    )
    $installedPrinters = @(Get-Printer -ErrorAction Stop)
    foreach ($name in $PrinterNames) {
        if ($name -notin $installedPrinters.Name) {
            throw "Printer not found: $name"
        }
    }
    foreach ($name in $PrinterNames) {
        $printer = $installedPrinters |
            Where-Object { $_.Name -eq $name }
        Remove-Printer `
            -InputObject $printer `
            -Confirm:$false `
            -ErrorAction Stop
        Write-Host "Printer removed: $name" -ForegroundColor Green
    }
    $remaining = @(Get-PrinterNames |
        Where-Object { $_ -in $PrinterNames })
    if ($remaining.Count -gt 0) {
        throw 'Not all selected printer queues could be removed.'
    }
    Write-Host "Printers removed: $($PrinterNames.Count)" -ForegroundColor Green
}


function Remove-AllPrinters {
    $printers = @(Get-PrinterNames)
    if ($printers.Count -eq 0) {
        Write-Host 'No installed printers found.' -ForegroundColor Cyan
        return
    }
    Remove-Printers -PrinterNames $printers
    $remaining = @(Get-PrinterNames)
    if ($remaining.Count -gt 0) {
        throw 'Not all printer queues could be removed.'
    }
}


function Remove-UnusedPrinterDrivers {
    $printers = @(Get-Printer -ErrorAction Stop)
    $usedDrivers = @($printers | ForEach-Object { $_.DriverName })
    $drivers = @(Get-PrinterDriver -ErrorAction Stop |
        Where-Object { $_.Name -notin $usedDrivers })
    $removed = 0
    $failed = @()
    foreach ($driver in $drivers) {
        try {
            Remove-PrinterDriver `
                -Name $driver.Name `
                -Confirm:$false `
                -ErrorAction Stop
            $removed++
            Write-Host "Driver removed: $($driver.Name)" -ForegroundColor Green
        }
        catch {
            $failed += $driver.Name
            Write-Warning "Driver retained: $($driver.Name). $($_.Exception.Message)"
        }
    }
    Write-Host "Drivers removed: $removed" -ForegroundColor Green
    if ($failed.Count -gt 0) {
        Write-Warning "Drivers retained: $($failed.Count)"
    }
}


# ==================================================
# CONFIGURATION BACKUP FUNCTIONS
# ==================================================

function Backup-PrinterConfiguration {
    param(
        [hashtable]$Config
    )
    if (-not (Test-Path -LiteralPath $Config.PrintBrmPath -PathType Leaf)) {
        throw "Printer migration utility not found: $($Config.PrintBrmPath)"
    }
    $service = Get-Service -Name $Config.ServiceName -ErrorAction Stop
    if ($service.Status -ne 'Running') {
        throw 'The Print Spooler must be running to back up printer configuration.'
    }
    $backup = Get-TimestampedFilePath `
        -Path $Config.BackupPath `
        -Prefix $Config.ConfigurationBackupPrefix `
        -Extension $Config.ConfigurationBackupExtension `
        -TimestampFormat $Config.TimestampFormat
    & $Config.PrintBrmPath -B -F $backup | Out-Host
    $exitCode = $LASTEXITCODE
    if ($exitCode -ne 0) {
        throw "Printer configuration backup failed. Exit code: $exitCode"
    }
    if (-not (Test-Path -LiteralPath $backup -PathType Leaf)) {
        throw 'Printer configuration backup was not created.'
    }
    if ((Get-Item -LiteralPath $backup -ErrorAction Stop).Length -eq 0) {
        throw 'Printer configuration backup is empty.'
    }
    Write-Host "Printer configuration backup created: $backup" -ForegroundColor Green
}


function Restore-PrinterConfiguration {
    param(
        [hashtable]$Config
    )
    if (-not (Test-Path -LiteralPath $Config.PrintBrmPath -PathType Leaf)) {
        throw "Printer migration utility not found: $($Config.PrintBrmPath)"
    }
    $service = Get-Service -Name $Config.ServiceName -ErrorAction Stop
    if ($service.Status -ne 'Running') {
        throw 'The Print Spooler must be running to restore printer configuration.'
    }
    $backups = @(Get-BackupFiles `
        -Path $Config.BackupPath `
        -Filter $Config.ConfigurationBackupFilter `
        -Prefixes @($Config.ConfigurationBackupPrefix))
    if ($backups.Count -eq 0) {
        Write-Host 'No printer configuration backups found.' -ForegroundColor Yellow
        return
    }
    $backup = Select-Item `
        -Items $backups `
        -DisplayProperty 'Name' `
        -Prompt $Config.RestorePrompt `
        -CancelLabel $Config.CancelLabel
    if ($null -eq $backup) {
        return
    }
    if (-not (Confirm-Operation `
        -Message $Config.ConfigurationRestoreConfirm `
        -Prompt $Config.ConfirmPrompt `
        -Response $Config.ConfirmResponse)) {
        return
    }
    Backup-PrinterConfiguration -Config $Config
    & $Config.PrintBrmPath -R -F $backup.FullName | Out-Host
    $exitCode = $LASTEXITCODE
    if ($exitCode -ne 0) {
        throw "Printer configuration restore failed. Exit code: $exitCode"
    }
    Write-Host 'Printer configuration import completed.' -ForegroundColor Green
}


# ==================================================
# MODULE EXPORTS
# ==================================================

Export-ModuleMember -Function @(
    'Get-QueueFiles'
    'Get-PrinterNames'
    'Get-PrinterStatus'
    'Show-PrinterStatus'
    'Get-AllPrintJobs'
    'Reset-PrinterQueues'
    'Backup-PrintQueue'
    'Clear-PrintQueue'
    'Restore-PrintQueue'
    'Remove-Printers'
    'Remove-AllPrinters'
    'Remove-UnusedPrinterDrivers'
    'Backup-PrinterConfiguration'
    'Restore-PrinterConfiguration'
)
