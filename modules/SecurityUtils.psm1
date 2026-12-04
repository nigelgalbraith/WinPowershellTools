#requires -Version 5.1

# ==================================================
# STATUS FUNCTIONS
# ==================================================

function Get-DefenderStatus {
    param(
        [hashtable]$Config
    )
    $preferences = Get-MpPreference -ErrorAction Stop
    $status = Get-MpComputerStatus -ErrorAction Stop
    return [PSCustomObject]@{
        AntivirusEnabled          = $status.AntivirusEnabled
        AntivirusService          = $status.AMServiceEnabled
        RealtimeProtection        = $status.RealTimeProtectionEnabled
        BehaviorMonitoring        = $status.BehaviorMonitorEnabled
        IOAVProtection            = $status.IoavProtectionEnabled
        ScriptScanningPreference  = if ($null -ne $preferences.DisableScriptScanning) { -not $preferences.DisableScriptScanning } else { 'Unknown' }
        BlockAtFirstSeenPreference = if ($null -ne $preferences.DisableBlockAtFirstSeen) { -not $preferences.DisableBlockAtFirstSeen } else { 'Unknown' }
        ArchiveScanningPreference = if ($null -ne $preferences.DisableArchiveScanning) { -not $preferences.DisableArchiveScanning } else { 'Unknown' }
        TamperProtection          = $status.IsTamperProtected
        MAPSReporting             = $Config.MAPSStates[[string][int]$preferences.MAPSReporting]
        SampleSubmission          = $Config.SampleStates[[string][int]$preferences.SubmitSamplesConsent]
        PUAProtection             = $Config.PUAStates[[string][int]$preferences.PUAProtection]
        SignatureVersion          = $status.AntivirusSignatureVersion
        SignatureLastUpdated      = $status.AntivirusSignatureLastUpdated
        SignaturesOutOfDate       = $status.DefenderSignaturesOutOfDate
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
        'Antivirus'                  = $defender.AntivirusEnabled
        'Real-time'                  = $defender.RealTimeProtectionEnabled
        'Behaviour monitoring'       = $defender.BehaviorMonitorEnabled
        'IOAV protection'            = $defender.IoavProtectionEnabled
        'Tamper protection'          = $defender.IsTamperProtected
        'Windows SmartScreen policy' = $smartScreen.WindowsSmartScreen
        'Edge SmartScreen policy'    = $smartScreen.EdgeSmartScreen
        'Edge PUA policy'            = $smartScreen.EdgePUABlocking
        'Backups found'              = $backups.Count
        'Backup folder'              = $Config.BackupPath
    }
}


# ==================================================
# SECURITY PROTECTION FUNCTIONS
# ==================================================

function Enable-SecuritySetting {
    param(
        [Parameter(Mandatory)]
        [hashtable]$Config,
        [Parameter(Mandatory)]
        [string]$Setting
    )
    foreach ($path in $Config.RegistryProperties.Keys) {
        if ($Config.RegistryProperties[$path] -notcontains $Setting) {
            continue
        }
        Set-RegistryValue `
            -Path $path `
            -Name $Setting `
            -Value $Config.PolicyEnabled `
            -Type $Config.PolicyType
        $actual = Get-RegistrySnapshot `
            -Path $path `
            -Properties @($Setting)
        if (-not $actual.Present -or
            $actual.Value -ne $Config.PolicyEnabled -or
            $actual.Type -ne $Config.PolicyType) {
            throw "SmartScreen policy could not be verified: $Setting"
        }
        Write-Host "SmartScreen policy configured: $Setting" -ForegroundColor Green
        return
    }
    throw "Unknown security setting: $Setting"
}


function Disable-SecuritySetting {
    param(
        [Parameter(Mandatory)]
        [hashtable]$Config,
        [Parameter(Mandatory)]
        [string]$Setting
    )
    foreach ($path in $Config.RegistryProperties.Keys) {
        if ($Config.RegistryProperties[$path] -notcontains $Setting) {
            continue
        }
        Set-RegistryValue `
            -Path $path `
            -Name $Setting `
            -Value $Config.PolicyDisabled `
            -Type $Config.PolicyType
        $actual = Get-RegistrySnapshot `
            -Path $path `
            -Properties @($Setting)
        if (-not $actual.Present -or
            $actual.Value -ne $Config.PolicyDisabled -or
            $actual.Type -ne $Config.PolicyType) {
            throw "SmartScreen policy could not be verified: $Setting"
        }
        Write-Host "SmartScreen policy configured: $Setting" -ForegroundColor Yellow
        return
    }
    throw "Unknown security setting: $Setting"
}


# ==================================================
# CONFIGURATION BACKUP FUNCTIONS
# ==================================================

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


# ==================================================
# MODULE EXPORTS
# ==================================================

Export-ModuleMember -Function @(
    'Get-DefenderStatus'
    'Get-SmartScreenStatus'
    'Get-SecurityMenuStatus'
    'Enable-SecuritySetting'
    'Disable-SecuritySetting'
    'Backup-SecurityConfiguration'
)