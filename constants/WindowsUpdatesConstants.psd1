@{
    'TOOL_TYPE' = 'WINDOWS UPDATE CONFIGURATION'
    'DESCRIPTION' = 'Inspect, resume and back up Windows Update configuration.'
    'CONFIG_PATH' = 'config/WindowsUpdatesConfig.json'
    'CONFIG_DOC' = 'doc/WindowsUpdatesDoc.json'
    'REQUIRES_ADMIN' = $true
    'MODULE' = 'modules/WindowsUpdatesUtils.psm1'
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
        'service_timeout' = @{
            'Type' = 'Integer'
            'Minimum' = 1
            'Maximum' = 300
            'Target' = 'ServiceTimeout'
        }
    }
    'CONFIG' = @{
        'ConfirmPrompt' = 'Type Y to continue'
        'ConfirmResponse' = 'Y'
        'RestorePrompt' = 'Select a backup'
        'CancelLabel' = 'Cancel'
        'TimestampFormat' = 'yyyy-MM-dd_HH-mm-ss-fff'
        'ServiceName' = 'wuauserv'
        'ServiceRegistry' = 'HKLM:\SYSTEM\CurrentControlSet\Services\wuauserv'
        'ServiceControl' = '%SystemRoot%\System32\sc.exe'
        'ManualMode' = 'demand'
        'UXPath' = 'HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings'
        'AUPath' = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU'
        'WindowsVersion' = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
        'UpdateSettings' = 'ms-settings:windowsupdate'
        'RegistryProperties' = @{
            'HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings' = @(
                'FlightSettingsMaxPauseDays'
                'PauseFeatureUpdatesStartTime'
                'PauseFeatureUpdatesEndTime'
                'PauseQualityUpdatesStartTime'
                'PauseQualityUpdatesEndTime'
                'PauseUpdatesExpiryTime'
            )
            'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU' = @(
                'NoAutoUpdate'
                'NoAutoRebootWithLoggedOnUsers'
            )
        }
        'StartupLabels' = @{
            'auto' = 'Automatic'
            'delayed-auto' = 'Automatic (Delayed)'
            'demand' = 'Manual'
            'disabled' = 'Disabled'
        }
        'BackupPrefix' = 'WindowsUpdateState'
        'BackupExtension' = '.json'
        'BackupFilter' = '*.json'
        'RequiredBackupProperties' = @(
            'Computer'
            'Created'
            'Registry'
            'Service'
        )
        'RestoreConfirm' = 'Restore the selected trusted local Windows Update backup?'
        'ServiceConfirm' = 'Change the disabled update service to Manual startup?'
    }
    'DEPENDENCIES' = @(
        'Get-Service'
        'Set-Service'
        'Start-Service'
        'Stop-Service'
        'Get-CimInstance'
        'Get-ExecutionPolicy'
    )
    'STATUS_FN_CONFIG' = @{
        'Command' = 'Get-WindowsUpdateMenuStatus'
        'Args' = @{
            'Config' = '@config'
        }
    }
    'ACTIONS' = @{
        '1' = @{
            'Name' = 'View Windows Update status'
            'Color' = 'White'
            'Confirm' = $null
            'ExecuteState' = 'VIEW'
        }
        '2' = @{
            'Name' = 'Pause Windows Updates in Settings'
            'Color' = 'Yellow'
            'Confirm' = 'Open Windows Settings to temporarily pause updates?'
            'ExecuteState' = 'PAUSE'
        }
        '3' = @{
            'Name' = 'Enable Windows Updates and remove legacy overrides'
            'Color' = 'Green'
            'Confirm' = 'Back up and remove legacy update overrides? Only proceed on a computer you manage.'
            'ExecuteState' = 'ENABLE'
        }
        '4' = @{
            'Name' = 'View Windows build information'
            'Color' = 'White'
            'Confirm' = $null
            'ExecuteState' = 'BUILD'
        }
        '5' = @{
            'Name' = 'View PowerShell execution policy'
            'Color' = 'White'
            'Confirm' = $null
            'ExecuteState' = 'POLICY'
        }
        '6' = @{
            'Name' = 'Back up Windows Update configuration'
            'Color' = 'Green'
            'Confirm' = $null
            'ExecuteState' = 'BACKUP'
        }
        '7' = @{
            'Name' = 'Restore Windows Update configuration'
            'Color' = 'Yellow'
            'Confirm' = $null
            'ExecuteState' = 'RESTORE'
        }
        '8' = @{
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
        'VIEW' = @(
            @{
                'Command' = 'Get-WindowsUpdateStatus'
                'Args' = @{
                    'Config' = '@config'
                }
                'Output' = 'List'
            }
        )
        'PAUSE' = @(
            @{
                'Command' = 'Write-Host'
                'Args' = @{
                    'Object' = 'Select a temporary pause period in Windows Settings.'
                    'ForegroundColor' = 'Cyan'
                }
                'Output' = 'Host'
            }
            @{
                'Command' = 'Open-SystemSettings'
                'Args' = @{
                    'URI' = '@config.UpdateSettings'
                }
                'Output' = 'Host'
            }
        )
        'ENABLE' = @(
            @{
                'Command' = 'Enable-WindowsUpdates'
                'Args' = @{
                    'Config' = '@config'
                }
                'Output' = 'Host'
            }
        )
        'BUILD' = @(
            @{
                'Command' = 'Get-WindowsBuild'
                'Args' = @{
                    'VersionPath' = '@config.WindowsVersion'
                }
                'Output' = 'List'
            }
        )
        'POLICY' = @(
            @{
                'Command' = 'Get-ExecutionPolicy'
                'Args' = @{
                    'List' = $true
                }
                'Output' = 'Table'
            }
            @{
                'Command' = 'Write-Host'
                'Args' = @{
                    'Object' = 'Effective execution policy:'
                    'ForegroundColor' = 'Cyan'
                }
                'Output' = 'Host'
            }
            @{
                'Command' = 'Get-ExecutionPolicy'
                'Args' = @{
                }
                'Output' = 'Host'
            }
        )
        'BACKUP' = @(
            @{
                'Command' = 'Backup-WindowsUpdateConfiguration'
                'Args' = @{
                    'Config' = '@config'
                }
                'Output' = 'Host'
            }
        )
        'RESTORE' = @(
            @{
                'Command' = 'Restore-WindowsUpdateBackup'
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
