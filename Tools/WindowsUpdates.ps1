#requires -Version 5.1

# ==================================================
# CONSTANTS
# ==================================================

$COMMON_MODULE       = Join-Path $PSScriptRoot "Common\Common.psm1"
$MENU_TITLE          = "WINDOWS UPDATE CONFIGURATION"
$MENU_WIDTH          = 60
$ADMIN_ROLE          = [Security.Principal.WindowsBuiltInRole]::Administrator
$COMPUTER_NAME       = $env:COMPUTERNAME
$UPDATE_SERVICE      = "wuauserv"
$UPDATE_UX           = "HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings"
$UPDATE_AU           = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU"
$SERVICE_REGISTRY    = "HKLM:\SYSTEM\CurrentControlSet\Services\wuauserv"
$SERVICE_CONTROL     = Join-Path $env:SystemRoot "System32\sc.exe"
$SERVICE_TIMEOUT     = 30
$SERVICE_MANUAL      = "demand"
$WINDOWS_VERSION     = "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion"
$UPDATE_SETTINGS     = "ms-settings:windowsupdate"
$DESKTOP_PATH        = [Environment]::GetFolderPath("Desktop")
$BACKUP_PATH         = Join-Path $DESKTOP_PATH "WindowsUpdateBackups"
$BACKUP_PREFIX       = "WindowsUpdateState"
$BACKUP_EXTENSION    = ".json"
$BACKUP_FILTER       = "*.json"
$TIMESTAMP_FORMAT    = "yyyy-MM-dd_HH-mm-ss-fff"
$CONFIRM_PROMPT      = "Type Y to continue"
$CONFIRM_RESPONSE    = "Y"
$RETURN_PROMPT       = "Press Enter to return to the menu"
$SELECTION_PROMPT    = "Select an option"
$RESTORE_PROMPT      = "Select a backup"
$RESTORE_CONFIRM     = "Restore the selected trusted local Windows Update backup?"
$SERVICE_CONFIRM     = "Change the disabled update service to Manual startup?"
$CANCEL_LABEL        = "Cancel"
$EXIT_PROMPT         = "Press Enter to exit"
$EXIT_OPTION         = "0"
$ERROR_DELAY         = 2

$UX_PROPERTIES = @(
    "FlightSettingsMaxPauseDays",
    "PauseFeatureUpdatesStartTime",
    "PauseFeatureUpdatesEndTime",
    "PauseQualityUpdatesStartTime",
    "PauseQualityUpdatesEndTime",
    "PauseUpdatesExpiryTime"
)

$AU_PROPERTIES = @(
    "NoAutoUpdate",
    "NoAutoRebootWithLoggedOnUsers"
)

$REQUIRED_BACKUP_PROPERTIES = @(
    "Computer",
    "Created",
    "Registry",
    "Service"
)

$STARTUP_LABELS = @{
    "auto"         = "Automatic"
    "delayed-auto" = "Automatic (Delayed)"
    "demand"       = "Manual"
    "disabled"     = "Disabled"
}


# ==================================================
# MENU DEFINITIONS
# ==================================================

$MENU_ITEMS = [ordered]@{
    "1" = @{
        Name    = "View Windows Update status"
        Color   = "White"
        Confirm = $null
        Action  = {
            param($Config)
            Get-WindowsUpdateStatus -Config $Config |
                Format-List | Out-Host
        }
    }
    "2" = @{
        Name    = "Pause Windows Updates in Settings"
        Color   = "Yellow"
        Confirm = "Open Windows Settings to temporarily pause updates?"
        Action  = {
            param($Config)
            Write-Host "Select a temporary pause period in Windows Settings." -ForegroundColor Cyan
            Open-SystemSettings -URI $Config.UpdateSettings
        }
    }
    "3" = @{
        Name    = "Enable Windows Updates and remove legacy overrides"
        Color   = "Green"
        Confirm = "Back up and remove legacy update overrides? Only proceed on a computer you manage."
        Action  = {
            param($Config)
            Enable-WindowsUpdates -Config $Config
        }
    }
    "4" = @{
        Name    = "View Windows build information"
        Color   = "White"
        Confirm = $null
        Action  = {
            param($Config)
            Get-WindowsBuild -VersionPath $Config.WindowsVersion |
                Format-List | Out-Host
        }
    }
    "5" = @{
        Name    = "View PowerShell execution policy"
        Color   = "White"
        Confirm = $null
        Action  = {
            param($Config)
            Get-ExecutionPolicy -List |
                Format-Table -AutoSize | Out-Host
            Write-Host "Effective execution policy: $(Get-ExecutionPolicy)" -ForegroundColor Cyan
        }
    }
    "6" = @{
        Name    = "Back up Windows Update configuration"
        Color   = "Green"
        Confirm = $null
        Action  = {
            param($Config)
            Backup-WindowsUpdateConfiguration -Config $Config
        }
    }
    "7" = @{
        Name    = "Restore Windows Update configuration"
        Color   = "Yellow"
        Confirm = $null
        Action  = {
            param($Config)
            Restore-WindowsUpdateBackup -Config $Config
        }
    }
    "8" = @{
        Name    = "Open backup folder"
        Color   = "White"
        Confirm = $null
        Action  = {
            param($Config)
            Invoke-Item -LiteralPath $Config.BackupPath -ErrorAction Stop
        }
    }
    "0" = @{
        Name    = "Exit"
        Color   = "Red"
        Confirm = $null
        Action  = $null
    }
}


# ==================================================
# WINDOWS UPDATE FUNCTIONS
# ==================================================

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
        Service  = Get-ServiceConfiguration @($Config.ServiceParameters)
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
    Open-SystemSettings -URI $Config.UpdateSettings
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


# ==================================================
# MAIN
# ==================================================

function Main {
    try {
        Import-Module -Name $COMMON_MODULE -DisableNameChecking -ErrorAction Stop
        if (-not (Test-Administrator -Role $ADMIN_ROLE)) {
            throw "Administrator privileges are required."
        }
        Initialize-Directory -Path $BACKUP_PATH
        $registryProperties = [ordered]@{}
        $registryProperties[$UPDATE_UX] = $UX_PROPERTIES
        $registryProperties[$UPDATE_AU] = $AU_PROPERTIES
        $config = @{
            ComputerName             = $COMPUTER_NAME
            ServiceName              = $UPDATE_SERVICE
            ServiceRegistry          = $SERVICE_REGISTRY
            ServiceControl           = $SERVICE_CONTROL
            ServiceTimeout           = $SERVICE_TIMEOUT
            ManualMode               = $SERVICE_MANUAL
            UXPath                   = $UPDATE_UX
            AUPath                   = $UPDATE_AU
            WindowsVersion           = $WINDOWS_VERSION
            UpdateSettings           = $UPDATE_SETTINGS
            RegistryProperties       = $registryProperties
            StartupLabels            = $STARTUP_LABELS
            BackupPath               = $BACKUP_PATH
            BackupPrefix             = $BACKUP_PREFIX
            BackupExtension          = $BACKUP_EXTENSION
            BackupFilter             = $BACKUP_FILTER
            TimestampFormat          = $TIMESTAMP_FORMAT
            RequiredBackupProperties = $REQUIRED_BACKUP_PROPERTIES
            ConfirmPrompt            = $CONFIRM_PROMPT
            ConfirmResponse          = $CONFIRM_RESPONSE
            RestorePrompt            = $RESTORE_PROMPT
            RestoreConfirm           = $RESTORE_CONFIRM
            ServiceConfirm           = $SERVICE_CONFIRM
            CancelLabel              = $CANCEL_LABEL
            ServiceParameters        = @{
                Name         = $UPDATE_SERVICE
                RegistryPath = $SERVICE_REGISTRY
                ComputerName = $COMPUTER_NAME
            }
        }
        Invoke-Menu `
            -Title $MENU_TITLE `
            -Width $MENU_WIDTH `
            -Items $MENU_ITEMS `
            -Config $config `
            -StatusAction { param($Config) Get-WindowsUpdateMenuStatus -Config $Config } `
            -SelectionPrompt $SELECTION_PROMPT `
            -ConfirmPrompt $CONFIRM_PROMPT `
            -ConfirmResponse $CONFIRM_RESPONSE `
            -ReturnPrompt $RETURN_PROMPT `
            -ExitOption $EXIT_OPTION `
            -ErrorDelay $ERROR_DELAY
    }
    catch {
        Write-Host "`nINITIALIZATION FAILED" -ForegroundColor Red
        Write-Host $_.Exception.Message -ForegroundColor Red
        [void](Read-Host $EXIT_PROMPT)
        exit 1
    }
    Write-Host "Windows Update configuration closed." -ForegroundColor Cyan
}


# ==================================================
# EXECUTION
# ==================================================

Main