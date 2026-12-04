#requires -Version 5.1

# ==================================================
# CONSTANTS
# ==================================================

$COMMON_MODULE      = Join-Path $PSScriptRoot "Common\Common.psm1"
$MENU_TITLE         = "PRINTER MANAGEMENT UTILITY"
$MENU_WIDTH         = 60
$ADMIN_ROLE         = [Security.Principal.WindowsBuiltInRole]::Administrator
$SERVICE_NAME       = "Spooler"
$SPOOLER_PATH       = Join-Path $env:SystemRoot "System32\spool\PRINTERS"
$DESKTOP_PATH       = [Environment]::GetFolderPath("Desktop")
$BACKUP_PATH        = Join-Path $DESKTOP_PATH "PrinterBackups"
$BACKUP_PREFIX      = "PrinterSpoolBackup"
$RESTORE_PREFIX     = "PreRestoreBackup"
$BACKUP_FILTER      = "*.zip"
$BACKUP_EXTENSION   = ".zip"
$FILE_EXTENSIONS    = @(".spl", ".shd")
$TIMESTAMP_FORMAT   = "yyyy-MM-dd_HH-mm-ss-fff"
$STARTUP_ENABLED    = "Automatic"
$STARTUP_DISABLED   = "Disabled"
$CONFIRM_PROMPT     = "Type Y to continue"
$CONFIRM_RESPONSE   = "Y"
$RESTORE_CONFIRM    = "Restore this trusted backup? Pending jobs may print again."
$SELECTION_PROMPT   = "Select an option"
$RESTORE_PROMPT     = "Select a backup"
$RETURN_PROMPT      = "Press Enter to return to the menu"
$EXIT_PROMPT        = "Press Enter to exit"
$CANCEL_LABEL       = "Cancel"
$EXIT_OPTION        = "0"
$ERROR_DELAY        = 2


# ==================================================
# MENU DEFINITIONS
# ==================================================

$MENU_ITEMS = [ordered]@{
    "1" = @{
        Name    = "View printer status"
        Color   = "White"
        Confirm = $null
        Action  = {
            param($Config)
            if ((Get-Service -Name $Config.ServiceName -ErrorAction Stop).Status -eq "Running") {
                Get-Printer -ErrorAction Stop |
                    Format-Table Name, DriverName, PortName, PrinterStatus -AutoSize |
                    Out-Host
            }
            else {
                Write-Host "Print Spooler is not running." -ForegroundColor Yellow
            }
        }
    }
    "2" = @{
        Name    = "Disable Print Spooler"
        Color   = "Yellow"
        Confirm = "Disable the Print Spooler?"
        Action  = {
            param($Config)
            Stop-Service -Name $Config.ServiceName -ErrorAction Stop
            Set-Service -Name $Config.ServiceName -StartupType $Config.StartupDisabled -ErrorAction Stop
            Write-Host "Print Spooler disabled." -ForegroundColor Green
        }
    }
    "3" = @{
        Name    = "Enable Print Spooler"
        Color   = "Green"
        Confirm = "Enable the Print Spooler?"
        Action  = {
            param($Config)
            Set-Service -Name $Config.ServiceName -StartupType $Config.StartupEnabled -ErrorAction Stop
            Start-Service -Name $Config.ServiceName -ErrorAction Stop
            Write-Host "Print Spooler enabled." -ForegroundColor Green
        }
    }
    "4" = @{
        Name    = "Reset print queue (backup and clear)"
        Color   = "Yellow"
        Confirm = "Back up and clear all pending print jobs?"
        Action  = {
            param($Config)
            Reset-PrintQueue -Config $Config
        }
    }
    "5" = @{
        Name    = "Restore print queue"
        Color   = "Green"
        Confirm = $null
        Action  = {
            param($Config)
            Restore-PrintQueue -Config $Config
        }
    }
    "6" = @{
        Name    = "Restart Print Spooler"
        Color   = "White"
        Confirm = "Restart the Print Spooler?"
        Action  = {
            param($Config)
            Restart-Service -Name $Config.ServiceName -ErrorAction Stop
            Write-Host "Print Spooler restarted." -ForegroundColor Green
        }
    }
    "7" = @{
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
# PRINTER FUNCTIONS
# ==================================================

function Get-QueueFiles {
    param(
        [string]$Path,
        [string[]]$Extensions
    )
    Get-ChildItem -LiteralPath $Path -File -Force -ErrorAction Stop |
        Where-Object { $_.Extension -in $Extensions }
}


function Get-QueueBackups {
    param(
        [string]$Path,
        [string]$Filter,
        [string[]]$Prefixes
    )
    Get-ChildItem -LiteralPath $Path -Filter $Filter -File -ErrorAction Stop |
        Where-Object {
            $name = $_.Name
            @($Prefixes | Where-Object { $name -like "${_}-*" }).Count -gt 0
        } |
        Sort-Object LastWriteTime -Descending
}


function Get-PrinterStatus {
    param(
        [hashtable]$Config
    )
    $service = Get-Service -Name $Config.ServiceName -ErrorAction Stop
    $files = @(Get-QueueFiles `
        -Path $Config.SpoolerPath `
        -Extensions $Config.Extensions)
    $backups = @(Get-QueueBackups `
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
    Compress-Archive `
        -LiteralPath $files.FullName `
        -DestinationPath $backup `
        -ErrorAction Stop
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
    $backups = @(Get-QueueBackups `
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
        Expand-Archive `
            -LiteralPath $backup.FullName `
            -DestinationPath $Config.SpoolerPath `
            -ErrorAction Stop
        Write-Host "Print queue restored." -ForegroundColor Green
    }
    finally {
        if ($wasRunning) {
            Start-Service -Name $Config.ServiceName -ErrorAction Stop
        }
    }
}


# ==================================================
# MENU FUNCTIONS
# ==================================================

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
    foreach ($key in $Items.Keys) {
        $options[$key] = $Items[$key].Name
        $colors[$key] = $Items[$key].Color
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
# MAIN
# ==================================================

function Main {
    try {
        Import-Module -Name $COMMON_MODULE -DisableNameChecking -ErrorAction Stop
        if (-not (Test-Administrator -Role $ADMIN_ROLE)) {
            throw "Administrator privileges are required."
        }
        if (-not (Test-Path -LiteralPath $SPOOLER_PATH -PathType Container)) {
            throw "Spooler folder not found: $SPOOLER_PATH"
        }
        New-Item -Path $BACKUP_PATH -ItemType Directory -Force -ErrorAction Stop | Out-Null
        $config = @{
            ServiceName     = $SERVICE_NAME
            SpoolerPath     = $SPOOLER_PATH
            BackupPath      = $BACKUP_PATH
            BackupPrefix    = $BACKUP_PREFIX
            RestorePrefix   = $RESTORE_PREFIX
            BackupFilter    = $BACKUP_FILTER
            BackupExtension = $BACKUP_EXTENSION
            Extensions      = $FILE_EXTENSIONS
            TimestampFormat = $TIMESTAMP_FORMAT
            StartupEnabled  = $STARTUP_ENABLED
            StartupDisabled = $STARTUP_DISABLED
            RestorePrompt   = $RESTORE_PROMPT
            RestoreConfirm  = $RESTORE_CONFIRM
            ConfirmPrompt   = $CONFIRM_PROMPT
            ConfirmResponse = $CONFIRM_RESPONSE
            CancelLabel     = $CANCEL_LABEL
        }
        Invoke-Menu `
            -Title $MENU_TITLE `
            -Width $MENU_WIDTH `
            -Items $MENU_ITEMS `
            -Config $config `
            -StatusAction { param($Config) Get-PrinterStatus -Config $Config } `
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
    Write-Host "Printer management utility closed." -ForegroundColor Cyan
}


# ==================================================
# EXECUTION
# ==================================================

Main