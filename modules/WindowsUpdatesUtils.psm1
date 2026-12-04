#requires -Version 5.1

function Get-WindowsUpdateStatus {
    param(
        [hashtable]$Config
    )
    $ux = Get-RegistryProperties -Path $Config.UXPath
    $au = Get-RegistryProperties -Path $Config.AUPath
    $service = Get-ServiceConfiguration `
        -Name $Config.ServiceName `
        -RegistryPath $Config.ServiceRegistry `
        -ComputerName $Config.ComputerName `
        -RequireStable $false
    $pauseExpiry = [DateTimeOffset]::MinValue
    $isPaused = [DateTimeOffset]::TryParse(
        [string]$ux.PauseUpdatesExpiryTime,
        [ref]$pauseExpiry
    ) -and $pauseExpiry -gt [DateTimeOffset]::UtcNow
    $configuration = if ($au.NoAutoUpdate -eq 1) {
        "Automatic updates disabled by registry policy"
    }
    elseif ($service.Start -eq 4) {
        "Windows Update service disabled"
    }
    elseif ($isPaused) {
        "Active pause expiry detected"
    }
    else {
        "No detected pause or disabling override"
    }
    $startupMode = Get-ServiceStartupMode `
        -Start $service.Start `
        -Delayed $service.Delayed
    return [PSCustomObject]@{
        Configuration    = $configuration
        FeaturePauseEnd  = $ux.PauseFeatureUpdatesEndTime
        QualityPauseEnd  = $ux.PauseQualityUpdatesEndTime
        PauseExpiry      = $ux.PauseUpdatesExpiryTime
        MaxPauseDays     = $ux.FlightSettingsMaxPauseDays
        NoAutoUpdate     = $au.NoAutoUpdate
        NoAutoReboot     = $au.NoAutoRebootWithLoggedOnUsers
        ServiceStatus    = $service.Status
        ServiceStartMode = $Config.StartupLabels[$startupMode]
    }
}


function Backup-WindowsUpdateConfiguration {
    param(
        [hashtable]$Config
    )
    $data = [ordered]@{
        Registry = @(Get-RegistryConfiguration -RegistryProperties $Config.RegistryProperties)
        Service  = Get-ServiceConfiguration -Name $Config.ServiceName -RegistryPath $Config.ServiceRegistry -ComputerName $Config.ComputerName
    }
    $backupFile = Get-TimestampedFilePath `
        -Path $Config.BackupPath `
        -Prefix $Config.BackupPrefix `
        -Extension $Config.BackupExtension `
        -TimestampFormat $Config.TimestampFormat
    $backup = New-ConfigurationBackup `
        -ComputerName $Config.ComputerName `
        -Configuration $data `
        -Destination $backupFile
    Write-Host "Configuration backup: $backup" -ForegroundColor Cyan
}


function Enable-WindowsUpdates {
    param(
        [hashtable]$Config
    )
    $service = Get-Service -Name $Config.ServiceName -ErrorAction Stop
    if ($service.StartType -eq "Disabled") {
        if (-not (Confirm-Operation `
            -Message $Config.ServiceConfirm `
            -Prompt $Config.ConfirmPrompt `
            -Response $Config.ConfirmResponse)) {
            return
        }
    }
    Write-Warning "Group Policy may reapply managed settings."
    Backup-WindowsUpdateConfiguration -Config $Config
    foreach ($path in $Config.RegistryProperties.Keys) {
        Remove-RegistryProperties `
            -Path $path `
            -Properties $Config.RegistryProperties[$path]
        if (-not (Test-RegistryPropertiesRemoved `
            -Path $path `
            -Properties $Config.RegistryProperties[$path])) {
            throw "Registry removal verification failed: $path"
        }
    }
    if ($service.StartType -eq "Disabled") {
        Set-ServiceStartupMode `
            -Name $Config.ServiceName `
            -ServiceControlPath $Config.ServiceControl `
            -Mode $Config.ManualMode
    }
    if ((Get-ServiceStatus -Name $Config.ServiceName) -eq "Running") {
        Restart-SystemService -Name $Config.ServiceName -Timeout $Config.ServiceTimeout
    }
    else {
        Start-SystemService -Name $Config.ServiceName -Timeout $Config.ServiceTimeout
    }
    if ((Get-ServiceStartupStatus -Name $Config.ServiceName) -eq "Disabled") {
        throw "Windows Update service remains disabled."
    }
    Write-Host "Windows Update configuration changes applied." -ForegroundColor Green
    Get-WindowsUpdateStatus -Config $Config |
        Format-List | Out-Host
    Write-Host "Select Resume updates or Check for updates in Windows Settings."
    try {
        Open-SystemSettings -URI $Config.UpdateSettings
    }
    catch {
        Write-Warning "Configuration changed, but Settings could not be opened: $($_.Exception.Message)"
    }
}


function Restore-WindowsUpdateBackup {
    param(
        [hashtable]$Config
    )
    $backups = @(Get-BackupFiles `
        -Path $Config.BackupPath `
        -Filter $Config.BackupFilter `
        -Prefixes @($Config.BackupPrefix))
    if ($backups.Count -eq 0) {
        Write-Host "No configuration backups found." -ForegroundColor Yellow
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
    $configuration = Read-ConfigurationBackup `
        -Path $backup.FullName `
        -ComputerName $Config.ComputerName `
        -RequiredProperties $Config.RequiredBackupProperties
    if (-not (Test-ServiceConfiguration `
        -Configuration $configuration.Service `
        -Name $Config.ServiceName `
        -ComputerName $Config.ComputerName)) {
        throw "Invalid service configuration."
    }
    if (-not (Test-RegistrySnapshotStructure `
        -Snapshot $configuration.Registry `
        -RegistryProperties $Config.RegistryProperties)) {
        throw "Invalid registry configuration."
    }
    Write-Host "Selected backup: $($backup.Name)" -ForegroundColor Cyan
    Write-Host "Backup created: $($configuration.Created)"
    Write-Warning "Restoring may reinstate previous update restrictions."
    if (-not (Confirm-Operation `
        -Message $Config.RestoreConfirm `
        -Prompt $Config.ConfirmPrompt `
        -Response $Config.ConfirmResponse)) {
        return
    }
    Backup-WindowsUpdateConfiguration -Config $Config
    Restore-RegistrySnapshot `
        -Snapshot $configuration.Registry `
        -RegistryProperties $Config.RegistryProperties
    Restore-ServiceConfiguration `
        -Configuration $configuration.Service `
        -Name $Config.ServiceName `
        -RegistryPath $Config.ServiceRegistry `
        -ComputerName $Config.ComputerName `
        -ServiceControlPath $Config.ServiceControl `
        -Timeout $Config.ServiceTimeout
    if (-not (Test-RegistrySnapshot -Snapshot $configuration.Registry)) {
        throw "Registry restoration verification failed."
    }
    Write-Host "Windows Update configuration restored." -ForegroundColor Green
    Get-WindowsUpdateStatus -Config $Config |
        Format-List | Out-Host
}


function Get-WindowsUpdateMenuStatus {
    param(
        [hashtable]$Config
    )
    $backups = @(Get-BackupFiles `
        -Path $Config.BackupPath `
        -Filter $Config.BackupFilter `
        -Prefixes @($Config.BackupPrefix))
    $status = Get-WindowsUpdateStatus -Config $Config
    return [ordered]@{
        "Configuration" = $status.Configuration
        "Service"       = $status.ServiceStatus
        "Startup type"  = $status.ServiceStartMode
        "Backups found" = $backups.Count
        "Backup folder" = $Config.BackupPath
    }
}


Export-ModuleMember -Function @(
    "Get-WindowsUpdateStatus",
    "Backup-WindowsUpdateConfiguration",
    "Enable-WindowsUpdates",
    "Restore-WindowsUpdateBackup",
    "Get-WindowsUpdateMenuStatus"
)
