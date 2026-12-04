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
            'Name' = 'Enable Windows SmartScreen'
            'Color' = 'Green'
            'Confirm' = 'Enable Windows SmartScreen?'
            'ExecuteState' = 'ENABLE_WINDOWS_SMARTSCREEN'
        }
        '6' = @{
            'Name' = 'Enable Edge SmartScreen'
            'Color' = 'Green'
            'Confirm' = 'Enable Edge SmartScreen?'
            'ExecuteState' = 'ENABLE_EDGE_SMARTSCREEN'
        }
        '7' = @{
            'Name' = 'Enable ALL basic protections'
            'Color' = 'Green'
            'Confirm' = 'Back up current settings and enable all basic protections?'
            'ExecuteState' = 'ENABLE_ALL'
        }
        '8' = @{
            'Name' = 'Disable real-time protection'
            'Color' = 'Red'
            'Confirm' = 'Disable real-time protection?'
            'ExecuteState' = 'DISABLE_REALTIME'
        }
        '9' = @{
            'Name' = 'Disable behaviour monitoring'
            'Color' = 'Red'
            'Confirm' = 'Disable behaviour monitoring?'
            'ExecuteState' = 'DISABLE_BEHAVIOUR'
        }
        '10' = @{
            'Name' = 'Disable Windows SmartScreen'
            'Color' = 'Red'
            'Confirm' = 'Disable Windows SmartScreen?'
            'ExecuteState' = 'DISABLE_WINDOWS_SMARTSCREEN'
        }
        '11' = @{
            'Name' = 'Disable Edge SmartScreen'
            'Color' = 'Red'
            'Confirm' = 'Disable Edge SmartScreen?'
            'ExecuteState' = 'DISABLE_EDGE_SMARTSCREEN'
        }
        '12' = @{
            'Name' = 'Disable ALL basic protections'
            'Color' = 'Red'
            'Confirm' = 'Back up current settings and disable all basic protections?'
            'ExecuteState' = 'DISABLE_ALL'
        }
        '13' = @{
            'Name' = 'Manage Windows Security protections'
            'Color' = 'Yellow'
            'Confirm' = $null
            'ExecuteState' = 'SETTINGS'
        }
        '14' = @{
            'Name' = 'Back up security configuration'
            'Color' = 'White'
            'Confirm' = $null
            'ExecuteState' = 'BACKUP'
        }
        '15' = @{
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

        # --------------------------------------------------
        # COMBINED PROTECTION PIPELINES
        # --------------------------------------------------

        'ENABLE_ALL' = @(
            'BACKUP_CONFIGURATION'
            'ENABLE_REALTIME'
            'ENABLE_BEHAVIOUR'
            'ENABLE_WINDOWS_SMARTSCREEN'
            'ENABLE_EDGE_SMARTSCREEN'
            'SHOW_DEFENDER'
            'SHOW_SMARTSCREEN'
            'SHOW_POLICY_VALUES'
            'SHOW_POLICY_WARNING'
        )
        'DISABLE_ALL' = @(
            'BACKUP_CONFIGURATION'
            'DISABLE_REALTIME'
            'DISABLE_BEHAVIOUR'
            'DISABLE_WINDOWS_SMARTSCREEN'
            'DISABLE_EDGE_SMARTSCREEN'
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