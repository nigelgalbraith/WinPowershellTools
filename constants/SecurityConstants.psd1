@{
    'TOOL_TYPE' = 'WINDOWS SECURITY CONFIGURATION'
    'DESCRIPTION' = 'Inspect and enable Microsoft Defender and SmartScreen protections.'
    'CONFIG_PATH' = 'config/SecurityConfig.json'
    'CONFIG_DOC' = 'doc/SecurityDoc.json'
    'REQUIRES_ADMIN' = $true
    'MODULE' = 'modules/SecurityUtils.psm1'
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
    'DEPENDENCIES' = @(
        'Get-MpPreference'
        'Get-MpComputerStatus'
        'Set-MpPreference'
    )
    'STATUS_FN_CONFIG' = @{
        'Command' = 'Get-SecurityMenuStatus'
        'Args' = @{
            'Config' = '@config'
        }
    }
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
            'Name' = 'Enable security protections'
            'Color' = 'Green'
            'Confirm' = 'Back up current settings and enable security protections?'
            'ExecuteState' = 'ENABLE'
        }
        '4' = @{
            'Name' = 'Open Windows Security settings'
            'Color' = 'Yellow'
            'Confirm' = $null
            'ExecuteState' = 'SETTINGS'
        }
        '5' = @{
            'Name' = 'Back up security configuration'
            'Color' = 'Green'
            'Confirm' = $null
            'ExecuteState' = 'BACKUP'
        }
        '6' = @{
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
    'PIPELINE_STATES' = @{
        'DEFENDER' = @(
            @{
                'Command' = 'Get-DefenderStatus'
                'Args' = @{
                    'Config' = '@config'
                }
                'Output' = 'List'
            }
        )
        'SMARTSCREEN' = @(
            @{
                'Command' = 'Get-SmartScreenStatus'
                'Args' = @{
                    'Config' = '@config'
                }
                'Output' = 'List'
            }
            @{
                'Command' = 'Write-Host'
                'Args' = @{
                    'Object' = 'Policy values: 1 = Enabled, 0 = Disabled, blank = Not configured.'
                    'ForegroundColor' = 'Cyan'
                }
                'Output' = 'Host'
            }
            @{
                'Command' = 'Write-Host'
                'Args' = @{
                    'Object' = 'Policy values do not necessarily represent effective protection.'
                    'ForegroundColor' = 'Cyan'
                }
                'Output' = 'Host'
            }
        )
        'ENABLE' = @(
            @{
                'Command' = 'Backup-SecurityConfiguration'
                'Args' = @{
                    'Config' = '@config'
                }
                'Output' = 'Host'
            }
            @{
                'Command' = 'Enable-SecurityProtection'
                'Args' = @{
                    'Config' = '@config'
                }
                'Output' = 'Host'
            }
            @{
                'Command' = 'Get-DefenderStatus'
                'Args' = @{
                    'Config' = '@config'
                }
                'Output' = 'List'
            }
            @{
                'Command' = 'Get-SmartScreenStatus'
                'Args' = @{
                    'Config' = '@config'
                }
                'Output' = 'List'
            }
        )
        'SETTINGS' = @(
            @{
                'Command' = 'Start-Process'
                'Args' = @{
                    'FilePath' = '@config.SecuritySettings'
                }
                'Output' = 'Host'
            }
        )
        'BACKUP' = @(
            @{
                'Command' = 'Backup-SecurityConfiguration'
                'Args' = @{
                    'Config' = '@config'
                }
                'Output' = 'Host'
            }
        )
        'FOLDER' = @(
            @{
                'Command' = 'Invoke-Item'
                'Args' = @{
                    'LiteralPath' = '@config.BackupPath'
                }
                'Output' = 'Host'
            }
        )
    }
}
