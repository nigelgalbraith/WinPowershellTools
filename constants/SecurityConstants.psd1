@{
    # ==================================================
    # TOOL DEFINITION
    # ==================================================

    'TOOL_TYPE' = 'WINDOWS SECURITY CONFIGURATION'
    'DESCRIPTION' = 'Inspect, configure and manage Microsoft Defender and SmartScreen protections.'
    'CONFIG_PATH' = 'config/SecurityConfig.json'
    'CONFIG_DOC' = 'doc/SecurityDoc.json'
    'REQUIRES_ADMIN' = $true
    'MODULE' = 'modules/SecurityUtils.psm1'


    # ==================================================
    # VALIDATION CONFIGURATION
    # ==================================================

    'VALIDATION_CONFIG' = @{
        'backup_folder' = @{
            'Type' = 'FolderName'
            'Target' = 'BackupFolder'
        }
        'menu_width' = @{
            'Type' = 'Integer'
            'Minimum' = 40
            'Maximum' = 160
            'Target' = 'MenuWidth'
        }
    }


    # ==================================================
    # CONFIGURATION CONSTANTS
    # ==================================================

    'CONFIG' = @{
        'ConfirmPrompt' = 'Type Y to continue'
        'ConfirmResponse' = 'Y'
        'RestorePrompt' = 'Select a backup'
        'CancelLabel' = 'Cancel'
        'TimestampFormat' = 'yyyy-MM-dd_HH-mm-ss-fff'
        'WindowsPath' = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'
        'EdgePath' = 'HKLM:\SOFTWARE\Policies\Microsoft\Edge'
        'SecuritySettings' = 'windowsdefender:'
        'DefenderSettings' = @{
            'DisableRealtimeMonitoring' = $false
            'DisableBehaviorMonitoring' = $false
            'DisableIOAVProtection' = $false
            'DisableScriptScanning' = $false
            'DisableBlockAtFirstSeen' = $false
            'DisableArchiveScanning' = $false
            'MAPSReporting' = 2
            'SubmitSamplesConsent' = 1
            'PUAProtection' = 1
        }
        'DisableDefenderSettings' = @{
            'DisableRealtimeMonitoring' = $true
            'DisableBehaviorMonitoring' = $true
            'DisableIOAVProtection' = $true
            'DisableScriptScanning' = $true
            'DisableBlockAtFirstSeen' = $true
            'DisableArchiveScanning' = $true
            'MAPSReporting' = 0
            'SubmitSamplesConsent' = 2
            'PUAProtection' = 0
        }
        'RegistryProperties' = @{
            'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System' = @(
                'EnableSmartScreen'
            )
            'HKLM:\SOFTWARE\Policies\Microsoft\Edge' = @(
                'SmartScreenEnabled'
                'SmartScreenPuaEnabled'
            )
        }
        'PolicyEnabled' = 1
        'PolicyDisabled' = 0
        'PolicyType' = 'DWord'
        'BackupPrefix' = 'WindowsSecurityState'
        'BackupExtension' = '.json'
        'BackupFilter' = '*.json'
        'MAPSStates' = @{
            '0' = 'Disabled'
            '1' = 'Basic'
            '2' = 'Advanced'
        }
        'SampleStates' = @{
            '0' = 'Prompt'
            '1' = 'Send safe samples'
            '2' = 'Never send'
            '3' = 'Send all samples'
        }
        'PUAStates' = @{
            '0' = 'Disabled'
            '1' = 'Enabled'
            '2' = 'Audit mode'
        }
    }


    # ==================================================
    # DEPENDENCIES
    # ==================================================

    'DEPENDENCIES' = @(
        'Get-MpPreference'
        'Get-MpComputerStatus'
        'Set-MpPreference'
    )


    # ==================================================
    # STATUS FUNCTION CONFIGURATION
    # ==================================================

    'STATUS_FN_CONFIG' = @{
        'Command' = 'Get-SecurityMenuStatus'
        'Args' = @{
            'Config' = '@config'
        }
    }


    # ==================================================
    # MENU ACTIONS
    # ==================================================

    'ACTIONS' = @{
        '1' = @{
            'Name' = 'View Microsoft Defender status'
            'Color' = 'White'
            'Confirm' = $null
            'ExecuteState' = 'DEFENDER'
        }
        '2' = @{
            'Name' = 'View SmartScreen status'
            'Color' = 'White'
            'Confirm' = $null
            'ExecuteState' = 'SMARTSCREEN'
        }
        '3' = @{
            'Name' = 'Enable real-time protection'
            'Color' = 'Green'
            'Confirm' = 'Enable real-time protection?'
            'ExecuteState' = 'ENABLE_REALTIME'
        }
        '4' = @{
            'Name' = 'Enable behaviour monitoring'
            'Color' = 'Green'
            'Confirm' = 'Enable behaviour monitoring?'
            'ExecuteState' = 'ENABLE_BEHAVIOUR'
        }
        '5' = @{
            'Name' = 'Enable downloaded file scanning'
            'Color' = 'Green'
            'Confirm' = 'Enable downloaded file scanning?'
            'ExecuteState' = 'ENABLE_IOAV'
        }
        '6' = @{
            'Name' = 'Enable script scanning'
            'Color' = 'Green'
            'Confirm' = 'Enable script scanning?'
            'ExecuteState' = 'ENABLE_SCRIPT'
        }
        '7' = @{
            'Name' = 'Enable block at first sight'
            'Color' = 'Green'
            'Confirm' = 'Enable block at first sight?'
            'ExecuteState' = 'ENABLE_FIRSTSEEN'
        }
        '8' = @{
            'Name' = 'Enable archive scanning'
            'Color' = 'Green'
            'Confirm' = 'Enable archive scanning?'
            'ExecuteState' = 'ENABLE_ARCHIVE'
        }
        '9' = @{
            'Name' = 'Enable cloud-delivered protection'
            'Color' = 'Green'
            'Confirm' = 'Enable cloud-delivered protection?'
            'ExecuteState' = 'ENABLE_MAPS'
        }
        '10' = @{
            'Name' = 'Enable automatic sample submission'
            'Color' = 'Green'
            'Confirm' = 'Enable automatic submission of safe samples?'
            'ExecuteState' = 'ENABLE_SAMPLES'
        }
        '11' = @{
            'Name' = 'Enable potentially unwanted application protection'
            'Color' = 'Green'
            'Confirm' = 'Enable potentially unwanted application protection?'
            'ExecuteState' = 'ENABLE_PUA'
        }
        '12' = @{
            'Name' = 'Enable Windows SmartScreen'
            'Color' = 'Green'
            'Confirm' = 'Enable Windows SmartScreen?'
            'ExecuteState' = 'ENABLE_WINDOWS_SMARTSCREEN'
        }
        '13' = @{
            'Name' = 'Enable Edge SmartScreen'
            'Color' = 'Green'
            'Confirm' = 'Enable Edge SmartScreen?'
            'ExecuteState' = 'ENABLE_EDGE_SMARTSCREEN'
        }
        '14' = @{
            'Name' = 'Enable Edge PUA protection'
            'Color' = 'Green'
            'Confirm' = 'Enable Edge PUA protection?'
            'ExecuteState' = 'ENABLE_EDGE_PUA'
        }
        '15' = @{
            'Name' = 'Enable ALL security protections'
            'Color' = 'Green'
            'Confirm' = 'Back up current settings and enable all configured security protections?'
            'ExecuteState' = 'ENABLE_ALL'
        }
        '16' = @{
            'Name' = 'Disable real-time protection'
            'Color' = 'Red'
            'Confirm' = 'Disable real-time protection?'
            'ExecuteState' = 'DISABLE_REALTIME'
        }
        '17' = @{
            'Name' = 'Disable behaviour monitoring'
            'Color' = 'Red'
            'Confirm' = 'Disable behaviour monitoring?'
            'ExecuteState' = 'DISABLE_BEHAVIOUR'
        }
        '18' = @{
            'Name' = 'Disable downloaded file scanning'
            'Color' = 'Red'
            'Confirm' = 'Disable downloaded file scanning?'
            'ExecuteState' = 'DISABLE_IOAV'
        }
        '19' = @{
            'Name' = 'Disable script scanning'
            'Color' = 'Red'
            'Confirm' = 'Disable script scanning?'
            'ExecuteState' = 'DISABLE_SCRIPT'
        }
        '20' = @{
            'Name' = 'Disable block at first sight'
            'Color' = 'Red'
            'Confirm' = 'Disable block at first sight?'
            'ExecuteState' = 'DISABLE_FIRSTSEEN'
        }
        '21' = @{
            'Name' = 'Disable archive scanning'
            'Color' = 'Red'
            'Confirm' = 'Disable archive scanning?'
            'ExecuteState' = 'DISABLE_ARCHIVE'
        }
        '22' = @{
            'Name' = 'Disable cloud-delivered protection'
            'Color' = 'Red'
            'Confirm' = 'Disable cloud-delivered protection?'
            'ExecuteState' = 'DISABLE_MAPS'
        }
        '23' = @{
            'Name' = 'Disable automatic sample submission'
            'Color' = 'Red'
            'Confirm' = 'Disable automatic submission of safe samples?'
            'ExecuteState' = 'DISABLE_SAMPLES'
        }
        '24' = @{
            'Name' = 'Disable potentially unwanted application protection'
            'Color' = 'Red'
            'Confirm' = 'Disable potentially unwanted application protection?'
            'ExecuteState' = 'DISABLE_PUA'
        }
        '25' = @{
            'Name' = 'Disable Windows SmartScreen'
            'Color' = 'Red'
            'Confirm' = 'Disable Windows SmartScreen?'
            'ExecuteState' = 'DISABLE_WINDOWS_SMARTSCREEN'
        }
        '26' = @{
            'Name' = 'Disable Edge SmartScreen'
            'Color' = 'Red'
            'Confirm' = 'Disable Edge SmartScreen?'
            'ExecuteState' = 'DISABLE_EDGE_SMARTSCREEN'
        }
        '27' = @{
            'Name' = 'Disable Edge PUA protection'
            'Color' = 'Red'
            'Confirm' = 'Disable Edge PUA protection?'
            'ExecuteState' = 'DISABLE_EDGE_PUA'
        }
        '28' = @{
            'Name' = 'Disable ALL security protections'
            'Color' = 'Red'
            'Confirm' = 'Back up current settings and disable all configured security protections?'
            'ExecuteState' = 'DISABLE_ALL'
        }
        '29' = @{
            'Name' = 'Manage Windows Security protections'
            'Color' = 'Yellow'
            'Confirm' = $null
            'ExecuteState' = 'SETTINGS'
        }
        '30' = @{
            'Name' = 'Back up security configuration'
            'Color' = 'White'
            'Confirm' = $null
            'ExecuteState' = 'BACKUP'
        }
        '31' = @{
            'Name' = 'Open backup folder'
            'Color' = 'White'
            'Confirm' = $null
            'ExecuteState' = 'FOLDER'
        }
        '0' = @{
            'Name' = 'Return to tool selection'
            'Color' = 'Red'
            'Confirm' = $null
            'ExecuteState' = $null
        }
    }


    # ==================================================
    # REUSABLE PIPELINE STEPS
    # ==================================================

    'PIPELINE_STEPS' = @{

        # --------------------------------------------------
        # STATUS STEPS
        # --------------------------------------------------

        'SHOW_DEFENDER' = @{
            'Command' = 'Get-DefenderStatus'
            'Args' = @{
                'Config' = '@config'
            }
            'Output' = 'List'
        }
        'SHOW_SMARTSCREEN' = @{
            'Command' = 'Get-SmartScreenStatus'
            'Args' = @{
                'Config' = '@config'
            }
            'Output' = 'List'
        }
        'SHOW_POLICY_VALUES' = @{
            'Command' = 'Write-Host'
            'Args' = @{
                'Object' = 'Policy values: 1 = Enabled, 0 = Disabled, blank = Not configured.'
                'ForegroundColor' = 'Cyan'
            }
            'Output' = 'Host'
        }
        'SHOW_POLICY_WARNING' = @{
            'Command' = 'Write-Host'
            'Args' = @{
                'Object' = 'Policy values do not necessarily represent effective protection.'
                'ForegroundColor' = 'Cyan'
            }
            'Output' = 'Host'
        }

        # --------------------------------------------------
        # DEFENDER PROTECTION STEPS
        # --------------------------------------------------

        'ENABLE_REALTIME' = @{
            'Command' = 'Enable-SecuritySetting'
            'Args' = @{
                'Config' = '@config'
                'Setting' = 'DisableRealtimeMonitoring'
            }
            'Output' = 'Host'
        }
        'ENABLE_BEHAVIOUR' = @{
            'Command' = 'Enable-SecuritySetting'
            'Args' = @{
                'Config' = '@config'
                'Setting' = 'DisableBehaviorMonitoring'
            }
            'Output' = 'Host'
        }
        'ENABLE_IOAV' = @{
            'Command' = 'Enable-SecuritySetting'
            'Args' = @{
                'Config' = '@config'
                'Setting' = 'DisableIOAVProtection'
            }
            'Output' = 'Host'
        }
        'ENABLE_SCRIPT' = @{
            'Command' = 'Enable-SecuritySetting'
            'Args' = @{
                'Config' = '@config'
                'Setting' = 'DisableScriptScanning'
            }
            'Output' = 'Host'
        }
        'ENABLE_FIRSTSEEN' = @{
            'Command' = 'Enable-SecuritySetting'
            'Args' = @{
                'Config' = '@config'
                'Setting' = 'DisableBlockAtFirstSeen'
            }
            'Output' = 'Host'
        }
        'ENABLE_ARCHIVE' = @{
            'Command' = 'Enable-SecuritySetting'
            'Args' = @{
                'Config' = '@config'
                'Setting' = 'DisableArchiveScanning'
            }
            'Output' = 'Host'
        }
        'ENABLE_MAPS' = @{
            'Command' = 'Enable-SecuritySetting'
            'Args' = @{
                'Config' = '@config'
                'Setting' = 'MAPSReporting'
            }
            'Output' = 'Host'
        }
        'ENABLE_SAMPLES' = @{
            'Command' = 'Enable-SecuritySetting'
            'Args' = @{
                'Config' = '@config'
                'Setting' = 'SubmitSamplesConsent'
            }
            'Output' = 'Host'
        }
        'ENABLE_PUA' = @{
            'Command' = 'Enable-SecuritySetting'
            'Args' = @{
                'Config' = '@config'
                'Setting' = 'PUAProtection'
            }
            'Output' = 'Host'
        }

        # --------------------------------------------------
        # DISABLE DEFENDER PROTECTION STEPS
        # --------------------------------------------------

        'DISABLE_REALTIME' = @{
            'Command' = 'Disable-SecuritySetting'
            'Args' = @{
                'Config' = '@config'
                'Setting' = 'DisableRealtimeMonitoring'
            }
            'Output' = 'Host'
        }
        'DISABLE_BEHAVIOUR' = @{
            'Command' = 'Disable-SecuritySetting'
            'Args' = @{
                'Config' = '@config'
                'Setting' = 'DisableBehaviorMonitoring'
            }
            'Output' = 'Host'
        }
        'DISABLE_IOAV' = @{
            'Command' = 'Disable-SecuritySetting'
            'Args' = @{
                'Config' = '@config'
                'Setting' = 'DisableIOAVProtection'
            }
            'Output' = 'Host'
        }
        'DISABLE_SCRIPT' = @{
            'Command' = 'Disable-SecuritySetting'
            'Args' = @{
                'Config' = '@config'
                'Setting' = 'DisableScriptScanning'
            }
            'Output' = 'Host'
        }
        'DISABLE_FIRSTSEEN' = @{
            'Command' = 'Disable-SecuritySetting'
            'Args' = @{
                'Config' = '@config'
                'Setting' = 'DisableBlockAtFirstSeen'
            }
            'Output' = 'Host'
        }
        'DISABLE_ARCHIVE' = @{
            'Command' = 'Disable-SecuritySetting'
            'Args' = @{
                'Config' = '@config'
                'Setting' = 'DisableArchiveScanning'
            }
            'Output' = 'Host'
        }
        'DISABLE_MAPS' = @{
            'Command' = 'Disable-SecuritySetting'
            'Args' = @{
                'Config' = '@config'
                'Setting' = 'MAPSReporting'
            }
            'Output' = 'Host'
        }
        'DISABLE_SAMPLES' = @{
            'Command' = 'Disable-SecuritySetting'
            'Args' = @{
                'Config' = '@config'
                'Setting' = 'SubmitSamplesConsent'
            }
            'Output' = 'Host'
        }
        'DISABLE_PUA' = @{
            'Command' = 'Disable-SecuritySetting'
            'Args' = @{
                'Config' = '@config'
                'Setting' = 'PUAProtection'
            }
            'Output' = 'Host'
        }

        # --------------------------------------------------
        # SMARTSCREEN PROTECTION STEPS
        # --------------------------------------------------

        'ENABLE_WINDOWS_SMARTSCREEN' = @{
            'Command' = 'Enable-SecuritySetting'
            'Args' = @{
                'Config' = '@config'
                'Setting' = 'EnableSmartScreen'
            }
            'Output' = 'Host'
        }
        'ENABLE_EDGE_SMARTSCREEN' = @{
            'Command' = 'Enable-SecuritySetting'
            'Args' = @{
                'Config' = '@config'
                'Setting' = 'SmartScreenEnabled'
            }
            'Output' = 'Host'
        }
        'ENABLE_EDGE_PUA' = @{
            'Command' = 'Enable-SecuritySetting'
            'Args' = @{
                'Config' = '@config'
                'Setting' = 'SmartScreenPuaEnabled'
            }
            'Output' = 'Host'
        }

        # --------------------------------------------------
        # DISABLE SMARTSCREEN PROTECTION STEPS
        # --------------------------------------------------

        'DISABLE_WINDOWS_SMARTSCREEN' = @{
            'Command' = 'Disable-SecuritySetting'
            'Args' = @{
                'Config' = '@config'
                'Setting' = 'EnableSmartScreen'
            }
            'Output' = 'Host'
        }
        'DISABLE_EDGE_SMARTSCREEN' = @{
            'Command' = 'Disable-SecuritySetting'
            'Args' = @{
                'Config' = '@config'
                'Setting' = 'SmartScreenEnabled'
            }
            'Output' = 'Host'
        }
        'DISABLE_EDGE_PUA' = @{
            'Command' = 'Disable-SecuritySetting'
            'Args' = @{
                'Config' = '@config'
                'Setting' = 'SmartScreenPuaEnabled'
            }
            'Output' = 'Host'
        }

        # --------------------------------------------------
        # CONFIGURATION BACKUP STEPS
        # --------------------------------------------------

        'BACKUP_CONFIGURATION' = @{
            'Command' = 'Backup-SecurityConfiguration'
            'Args' = @{
                'Config' = '@config'
            }
            'Output' = 'Host'
        }

        # --------------------------------------------------
        # SYSTEM SETTINGS STEPS
        # --------------------------------------------------

        'OPEN_SECURITY_SETTINGS' = @{
            'Command' = 'Start-Process'
            'Args' = @{
                'FilePath' = '@config.SecuritySettings'
            }
            'Output' = 'Host'
        }

        # --------------------------------------------------
        # FILE MANAGEMENT STEPS
        # --------------------------------------------------

        'OPEN_BACKUP_FOLDER' = @{
            'Command' = 'Invoke-Item'
            'Args' = @{
                'LiteralPath' = '@config.BackupPath'
            }
            'Output' = 'Host'
        }
    }


    # ==================================================
    # PIPELINE STATES
    # ==================================================

    'PIPELINE_STATES' = @{

        # --------------------------------------------------
        # STATUS PIPELINES
        # --------------------------------------------------

        'DEFENDER' = @(
            'SHOW_DEFENDER'
        )
        'SMARTSCREEN' = @(
            'SHOW_SMARTSCREEN'
            'SHOW_POLICY_VALUES'
            'SHOW_POLICY_WARNING'
        )

        # --------------------------------------------------
        # DEFENDER PROTECTION PIPELINES
        # --------------------------------------------------

        'ENABLE_REALTIME' = @(
            'BACKUP_CONFIGURATION'
            'ENABLE_REALTIME'
            'SHOW_DEFENDER'
        )
        'ENABLE_BEHAVIOUR' = @(
            'BACKUP_CONFIGURATION'
            'ENABLE_BEHAVIOUR'
            'SHOW_DEFENDER'
        )
        'ENABLE_IOAV' = @(
            'BACKUP_CONFIGURATION'
            'ENABLE_IOAV'
            'SHOW_DEFENDER'
        )
        'ENABLE_SCRIPT' = @(
            'BACKUP_CONFIGURATION'
            'ENABLE_SCRIPT'
            'SHOW_DEFENDER'
        )
        'ENABLE_FIRSTSEEN' = @(
            'BACKUP_CONFIGURATION'
            'ENABLE_FIRSTSEEN'
            'SHOW_DEFENDER'
        )
        'ENABLE_ARCHIVE' = @(
            'BACKUP_CONFIGURATION'
            'ENABLE_ARCHIVE'
            'SHOW_DEFENDER'
        )
        'ENABLE_MAPS' = @(
            'BACKUP_CONFIGURATION'
            'ENABLE_MAPS'
            'SHOW_DEFENDER'
        )
        'ENABLE_SAMPLES' = @(
            'BACKUP_CONFIGURATION'
            'ENABLE_SAMPLES'
            'SHOW_DEFENDER'
        )
        'ENABLE_PUA' = @(
            'BACKUP_CONFIGURATION'
            'ENABLE_PUA'
            'SHOW_DEFENDER'
        )

        # --------------------------------------------------
        # DISABLE DEFENDER PROTECTION PIPELINES
        # --------------------------------------------------

        'DISABLE_REALTIME' = @(
            'BACKUP_CONFIGURATION'
            'DISABLE_REALTIME'
            'SHOW_DEFENDER'
        )
        'DISABLE_BEHAVIOUR' = @(
            'BACKUP_CONFIGURATION'
            'DISABLE_BEHAVIOUR'
            'SHOW_DEFENDER'
        )
        'DISABLE_IOAV' = @(
            'BACKUP_CONFIGURATION'
            'DISABLE_IOAV'
            'SHOW_DEFENDER'
        )
        'DISABLE_SCRIPT' = @(
            'BACKUP_CONFIGURATION'
            'DISABLE_SCRIPT'
            'SHOW_DEFENDER'
        )
        'DISABLE_FIRSTSEEN' = @(
            'BACKUP_CONFIGURATION'
            'DISABLE_FIRSTSEEN'
            'SHOW_DEFENDER'
        )
        'DISABLE_ARCHIVE' = @(
            'BACKUP_CONFIGURATION'
            'DISABLE_ARCHIVE'
            'SHOW_DEFENDER'
        )
        'DISABLE_MAPS' = @(
            'BACKUP_CONFIGURATION'
            'DISABLE_MAPS'
            'SHOW_DEFENDER'
        )
        'DISABLE_SAMPLES' = @(
            'BACKUP_CONFIGURATION'
            'DISABLE_SAMPLES'
            'SHOW_DEFENDER'
        )
        'DISABLE_PUA' = @(
            'BACKUP_CONFIGURATION'
            'DISABLE_PUA'
            'SHOW_DEFENDER'
        )

        # --------------------------------------------------
        # SMARTSCREEN PROTECTION PIPELINES
        # --------------------------------------------------

        'ENABLE_WINDOWS_SMARTSCREEN' = @(
            'BACKUP_CONFIGURATION'
            'ENABLE_WINDOWS_SMARTSCREEN'
            'SHOW_SMARTSCREEN'
        )
        'ENABLE_EDGE_SMARTSCREEN' = @(
            'BACKUP_CONFIGURATION'
            'ENABLE_EDGE_SMARTSCREEN'
            'SHOW_SMARTSCREEN'
        )
        'ENABLE_EDGE_PUA' = @(
            'BACKUP_CONFIGURATION'
            'ENABLE_EDGE_PUA'
            'SHOW_SMARTSCREEN'
        )

        # --------------------------------------------------
        # DISABLE SMARTSCREEN PROTECTION PIPELINES
        # --------------------------------------------------

        'DISABLE_WINDOWS_SMARTSCREEN' = @(
            'BACKUP_CONFIGURATION'
            'DISABLE_WINDOWS_SMARTSCREEN'
            'SHOW_SMARTSCREEN'
        )
        'DISABLE_EDGE_SMARTSCREEN' = @(
            'BACKUP_CONFIGURATION'
            'DISABLE_EDGE_SMARTSCREEN'
            'SHOW_SMARTSCREEN'
        )
        'DISABLE_EDGE_PUA' = @(
            'BACKUP_CONFIGURATION'
            'DISABLE_EDGE_PUA'
            'SHOW_SMARTSCREEN'
        )

        # --------------------------------------------------
        # COMBINED PROTECTION PIPELINES
        # --------------------------------------------------

        'ENABLE_ALL' = @(
            'BACKUP_CONFIGURATION'
            'ENABLE_MAPS'
            'ENABLE_SAMPLES'
            'ENABLE_REALTIME'
            'ENABLE_BEHAVIOUR'
            'ENABLE_IOAV'
            'ENABLE_SCRIPT'
            'ENABLE_FIRSTSEEN'
            'ENABLE_ARCHIVE'
            'ENABLE_PUA'
            'ENABLE_WINDOWS_SMARTSCREEN'
            'ENABLE_EDGE_SMARTSCREEN'
            'ENABLE_EDGE_PUA'
            'SHOW_DEFENDER'
            'SHOW_SMARTSCREEN'
            'SHOW_POLICY_VALUES'
            'SHOW_POLICY_WARNING'
        )
        'DISABLE_ALL' = @(
            'BACKUP_CONFIGURATION'
            'DISABLE_MAPS'
            'DISABLE_SAMPLES'
            'DISABLE_REALTIME'
            'DISABLE_BEHAVIOUR'
            'DISABLE_IOAV'
            'DISABLE_SCRIPT'
            'DISABLE_FIRSTSEEN'
            'DISABLE_ARCHIVE'
            'DISABLE_PUA'
            'DISABLE_WINDOWS_SMARTSCREEN'
            'DISABLE_EDGE_SMARTSCREEN'
            'DISABLE_EDGE_PUA'
            'SHOW_DEFENDER'
            'SHOW_SMARTSCREEN'
            'SHOW_POLICY_VALUES'
            'SHOW_POLICY_WARNING'
        )

        # --------------------------------------------------
        # CONFIGURATION BACKUP PIPELINES
        # --------------------------------------------------

        'BACKUP' = @(
            'BACKUP_CONFIGURATION'
        )

        # --------------------------------------------------
        # SYSTEM SETTINGS PIPELINES
        # --------------------------------------------------

        'SETTINGS' = @(
            'OPEN_SECURITY_SETTINGS'
        )

        # --------------------------------------------------
        # FILE MANAGEMENT PIPELINES
        # --------------------------------------------------

        'FOLDER' = @(
            'OPEN_BACKUP_FOLDER'
        )
    }
}