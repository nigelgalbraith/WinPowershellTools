#requires -Version 5.1

# ==================================================
# CONSTANTS
# ==================================================

$COMMON_MODULE             = Join-Path $PSScriptRoot "Common\Common.psm1"
$MENU_TITLE                = "WINDOWS SECURITY CONFIGURATION"
$MENU_WIDTH                = 60
$ADMIN_ROLE                = [Security.Principal.WindowsBuiltInRole]::Administrator
$COMPUTER_NAME              = $env:COMPUTERNAME
$WINDOWS_SMARTSCREEN_PATH  = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\System"
$EDGE_SMARTSCREEN_PATH     = "HKLM:\SOFTWARE\Policies\Microsoft\Edge"
$SECURITY_SETTINGS         = "windowsdefender:"
$DESKTOP_PATH              = [Environment]::GetFolderPath("Desktop")
$BACKUP_PATH               = Join-Path $DESKTOP_PATH "SecurityBackups"
$BACKUP_PREFIX             = "WindowsSecurityState"
$BACKUP_EXTENSION          = ".json"
$BACKUP_FILTER             = "*.json"
$TIMESTAMP_FORMAT          = "yyyy-MM-dd_HH-mm-ss-fff"
$CONFIRM_PROMPT            = "Type Y to continue"
$CONFIRM_RESPONSE          = "Y"
$RETURN_PROMPT             = "Press Enter to return to the menu"
$SELECTION_PROMPT          = "Select an option"
$EXIT_PROMPT               = "Press Enter to exit"
$EXIT_OPTION               = "0"
$ERROR_DELAY               = 2
$POLICY_ENABLED            = 1
$POLICY_TYPE               = "DWord"

$DEFENDER_SETTINGS = @{
    DisableRealtimeMonitoring = $false
    DisableBehaviorMonitoring = $false
    DisableIOAVProtection     = $false
    DisableScriptScanning     = $false
    DisableBlockAtFirstSeen    = $false
    DisableArchiveScanning    = $false
    MAPSReporting             = 2
    SubmitSamplesConsent      = 1
    PUAProtection             = 1
}

$WINDOWS_SMARTSCREEN_PROPERTIES = @(
    "EnableSmartScreen"
)

$EDGE_SMARTSCREEN_PROPERTIES = @(
    "SmartScreenEnabled",
    "SmartScreenPuaEnabled"
)

$MAPS_STATES = @{
    0 = "Disabled"
    1 = "Basic"
    2 = "Advanced"
}

$SAMPLE_STATES = @{
    0 = "Prompt"
    1 = "Send safe samples"
    2 = "Never send"
    3 = "Send all samples"
}

$PUA_STATES = @{
    0 = "Disabled"
    1 = "Enabled"
    2 = "Audit mode"
}


# ==================================================
# MENU DEFINITIONS
# ==================================================

$MENU_ITEMS = [ordered]@{
    "1" = @{
        Name    = "View Microsoft Defender status"
        Color   = "White"
        Confirm = $null
        Action  = {
            param($Config)
            Get-DefenderStatus -Config $Config |
                Format-List | Out-Host
        }
    }
    "2" = @{
        Name    = "View SmartScreen status"
        Color   = "White"
        Confirm = $null
        Action  = {
            param($Config)
            Get-SmartScreenStatus -Config $Config |
                Format-List | Out-Host
            Write-Host "Policy values: 1 = Enabled, 0 = Disabled, blank = Not configured."
            Write-Host "Policy values do not necessarily represent effective protection."
        }
    }
    "3" = @{
        Name    = "Enable security protections"
        Color   = "Green"
        Confirm = "Back up current settings and enable security protections?"
        Action  = {
            param($Config)
            Backup-SecurityConfiguration -Config $Config
            Enable-SecurityProtection -Config $Config
            Get-DefenderStatus -Config $Config |
                Format-List | Out-Host
            Get-SmartScreenStatus -Config $Config |
                Format-List | Out-Host
        }
    }
    "4" = @{
        Name    = "Open Windows Security settings"
        Color   = "Yellow"
        Confirm = $null
        Action  = {
            param($Config)
            Start-Process -FilePath $Config.SecuritySettings -ErrorAction Stop
        }
    }
    "5" = @{
        Name    = "Back up security configuration"
        Color   = "Green"
        Confirm = $null
        Action  = {
            param($Config)
            Backup-SecurityConfiguration -Config $Config
        }
    }
    "6" = @{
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
# SECURITY FUNCTIONS
# ==================================================

function Get-DefenderStatus {
    param(
        [hashtable]$Config
    )
    $preferences = Get-MpPreference -ErrorAction Stop
    $status = Get-MpComputerStatus -ErrorAction Stop
    return [PSCustomObject]@{
        AntivirusEnabled           = $status.AntivirusEnabled
        AntivirusService           = $status.AMServiceEnabled
        RealtimeProtection         = $status.RealTimeProtectionEnabled
        BehaviorMonitoring         = $status.BehaviorMonitorEnabled
        IOAVProtection             = $status.IoavProtectionEnabled
        ScriptScanningPreference   = if ($null -ne $preferences.DisableScriptScanning) { -not $preferences.DisableScriptScanning } else { "Unknown" }
        BlockAtFirstSeenPreference  = if ($null -ne $preferences.DisableBlockAtFirstSeen) { -not $preferences.DisableBlockAtFirstSeen } else { "Unknown" }
        ArchiveScanningPreference   = if ($null -ne $preferences.DisableArchiveScanning) { -not $preferences.DisableArchiveScanning } else { "Unknown" }
        TamperProtection            = $status.IsTamperProtected
        MAPSReporting               = $Config.MAPSStates[[int]$preferences.MAPSReporting]
        SampleSubmission            = $Config.SampleStates[[int]$preferences.SubmitSamplesConsent]
        PUAProtection               = $Config.PUAStates[[int]$preferences.PUAProtection]
        SignatureVersion            = $status.AntivirusSignatureVersion
        SignatureLastUpdated        = $status.AntivirusSignatureLastUpdated
        SignaturesOutOfDate         = $status.DefenderSignaturesOutOfDate
    }
}


function Get-SmartScreenStatus {
    param(
        [hashtable]$Config
    )
    $windows = Get-RegistryProperties -Path $Config.WindowsPath
    $edge = Get-RegistryProperties -Path $Config.EdgePath
    return [PSCustomObject]@{
        WindowsSmartScreen = $windows.EnableSmartScreen
        EdgeSmartScreen    = $edge.SmartScreenEnabled
        EdgePUABlocking    = $edge.SmartScreenPuaEnabled
    }
}


function Backup-SecurityConfiguration {
    param(
        [hashtable]$Config
    )
    $preferences = Get-MpPreference -ErrorAction Stop
    $defender = [ordered]@{}
    foreach ($property in $Config.DefenderSettings.Keys) {
        if ($null -eq $preferences.PSObject.Properties[$property] -or
            $null -eq $preferences.$property) {
            throw "Defender preference unavailable: $property"
        }
        $defender[$property] = $preferences.$property
    }
    $data = [ordered]@{
        Defender = $defender
        Registry = @(Get-RegistryConfiguration -RegistryProperties $Config.RegistryProperties)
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


function Enable-SecurityProtection {
    param(
        [hashtable]$Config
    )
    $settings = $Config.DefenderSettings
    Set-MpPreference @settings -ErrorAction Stop
    $preferences = Get-MpPreference -ErrorAction Stop
    foreach ($property in $settings.Keys) {
        if ($null -eq $preferences.PSObject.Properties[$property] -or
            $null -eq $preferences.$property -or
            $preferences.$property -ne $settings[$property]) {
            throw "Defender preference could not be verified: $property"
        }
    }
    foreach ($path in $Config.RegistryProperties.Keys) {
        foreach ($property in $Config.RegistryProperties[$path]) {
            Set-RegistryValue `
                -Path $path `
                -Name $property `
                -Value $Config.PolicyEnabled `
                -Type $Config.PolicyType
            $actual = Get-RegistrySnapshot -Path $path -Properties @($property)
            if (-not $actual.Present -or
                $actual.Value -ne $Config.PolicyEnabled -or
                $actual.Type -ne $Config.PolicyType) {
                throw "SmartScreen policy could not be verified: $property"
            }
        }
    }
    $status = Get-MpComputerStatus -ErrorAction Stop
    if (-not $status.AntivirusEnabled -or -not $status.RealTimeProtectionEnabled) {
        throw "Active antivirus or real-time protection could not be confirmed."
    }
    Write-Host "Security protections configured and verified." -ForegroundColor Green
}


function Get-SecurityMenuStatus {
    param(
        [hashtable]$Config
    )
    $defender = Get-MpComputerStatus -ErrorAction Stop
    $smartScreen = Get-SmartScreenStatus -Config $Config
    $backups = @(Get-BackupFiles `
        -Path $Config.BackupPath `
        -Filter $Config.BackupFilter `
        -Prefixes @($Config.BackupPrefix))
    return [ordered]@{
        "Antivirus"                  = $defender.AntivirusEnabled
        "Real-time"                  = $defender.RealTimeProtectionEnabled
        "Tamper protection"          = $defender.IsTamperProtected
        "Windows SmartScreen policy" = $smartScreen.WindowsSmartScreen
        "Edge SmartScreen policy"    = $smartScreen.EdgeSmartScreen
        "Backups found"              = $backups.Count
        "Backup folder"              = $Config.BackupPath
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
        $registryProperties[$WINDOWS_SMARTSCREEN_PATH] = $WINDOWS_SMARTSCREEN_PROPERTIES
        $registryProperties[$EDGE_SMARTSCREEN_PATH] = $EDGE_SMARTSCREEN_PROPERTIES
        $config = @{
            ComputerName       = $COMPUTER_NAME
            WindowsPath        = $WINDOWS_SMARTSCREEN_PATH
            EdgePath           = $EDGE_SMARTSCREEN_PATH
            SecuritySettings   = $SECURITY_SETTINGS
            DefenderSettings   = $DEFENDER_SETTINGS
            RegistryProperties = $registryProperties
            PolicyEnabled      = $POLICY_ENABLED
            PolicyType         = $POLICY_TYPE
            BackupPath         = $BACKUP_PATH
            BackupPrefix       = $BACKUP_PREFIX
            BackupExtension    = $BACKUP_EXTENSION
            BackupFilter       = $BACKUP_FILTER
            TimestampFormat    = $TIMESTAMP_FORMAT
            MAPSStates         = $MAPS_STATES
            SampleStates       = $SAMPLE_STATES
            PUAStates          = $PUA_STATES
        }
        Invoke-Menu `
            -Title $MENU_TITLE `
            -Width $MENU_WIDTH `
            -Items $MENU_ITEMS `
            -Config $config `
            -StatusAction { param($Config) Get-SecurityMenuStatus -Config $Config } `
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
    Write-Host "Windows Security configuration closed." -ForegroundColor Cyan
}


# ==================================================
# EXECUTION
# ==================================================

Main