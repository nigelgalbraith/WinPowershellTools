@{
    'TOOL_TYPE' = 'PRINTER MANAGEMENT UTILITY'
    'DESCRIPTION' = 'Manage the Print Spooler, print queues and backups.'
    'CONFIG_PATH' = 'config/PrintersConfig.json'
    'CONFIG_DOC' = 'doc/PrintersDoc.json'
    'REQUIRES_ADMIN' = $true
    'MODULE' = 'modules/PrintersUtils.psm1'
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
        'ServiceName' = 'Spooler'
        'SpoolerPath' = '%SystemRoot%\System32\spool\PRINTERS'
        'BackupPrefix' = 'PrinterSpoolBackup'
        'RestorePrefix' = 'PreRestoreBackup'
        'BackupFilter' = '*.zip'
        'BackupExtension' = '.zip'
        'Extensions' = @(
            '.spl'
            '.shd'
        )
        'StartupEnabled' = 'Automatic'
        'StartupDisabled' = 'Disabled'
        'RestoreConfirm' = 'Restore this trusted backup? Pending jobs may print again.'
    }
    'DEPENDENCIES' = @(
        'Get-Printer'
        'Get-Service'
        'Set-Service'
        'Start-Service'
        'Stop-Service'
        'Restart-Service'
    )
    'STATUS_FN_CONFIG' = @{
        'Command' = 'Get-PrinterStatus'
        'Args' = @{
            'Config' = '@config'
        }
    }
    'ACTIONS' = @{
        '1' = @{
            'Name' = 'View printer status'
            'Color' = 'White'
            'Confirm' = $null
            'ExecuteState' = 'VIEW'
        }
        '2' = @{
            'Name' = 'Disable Print Spooler'
            'Color' = 'Yellow'
            'Confirm' = 'Disable the Print Spooler?'
            'ExecuteState' = 'DISABLE'
        }
        '3' = @{
            'Name' = 'Enable Print Spooler'
            'Color' = 'Green'
            'Confirm' = 'Enable the Print Spooler?'
            'ExecuteState' = 'ENABLE'
        }
        '4' = @{
            'Name' = 'Reset print queue (backup and clear)'
            'Color' = 'Yellow'
            'Confirm' = 'Back up and clear all pending print jobs?'
            'ExecuteState' = 'RESET'
        }
        '5' = @{
            'Name' = 'Restore print queue'
            'Color' = 'Green'
            'Confirm' = $null
            'ExecuteState' = 'RESTORE'
        }
        '6' = @{
            'Name' = 'Restart Print Spooler'
            'Color' = 'White'
            'Confirm' = 'Restart the Print Spooler?'
            'ExecuteState' = 'RESTART'
        }
        '7' = @{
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
                'Command' = 'Show-PrinterStatus'
                'Args' = @{
                    'Config' = '@config'
                }
                'Output' = 'Host'
            }
        )
        'DISABLE' = @(
            @{
                'Command' = 'Stop-Service'
                'Args' = @{
                    'Name' = '@config.ServiceName'
                }
                'Output' = 'Host'
            }
            @{
                'Command' = 'Set-Service'
                'Args' = @{
                    'Name' = '@config.ServiceName'
                    'StartupType' = '@config.StartupDisabled'
                }
                'Output' = 'Host'
            }
            @{
                'Command' = 'Write-Host'
                'Args' = @{
                    'Object' = 'Print Spooler disabled.'
                    'ForegroundColor' = 'Green'
                }
                'Output' = 'Host'
            }
        )
        'ENABLE' = @(
            @{
                'Command' = 'Set-Service'
                'Args' = @{
                    'Name' = '@config.ServiceName'
                    'StartupType' = '@config.StartupEnabled'
                }
                'Output' = 'Host'
            }
            @{
                'Command' = 'Start-Service'
                'Args' = @{
                    'Name' = '@config.ServiceName'
                }
                'Output' = 'Host'
            }
            @{
                'Command' = 'Write-Host'
                'Args' = @{
                    'Object' = 'Print Spooler enabled.'
                    'ForegroundColor' = 'Green'
                }
                'Output' = 'Host'
            }
        )
        'RESET' = @(
            @{
                'Command' = 'Reset-PrintQueue'
                'Args' = @{
                    'Config' = '@config'
                }
                'Output' = 'Host'
            }
        )
        'RESTORE' = @(
            @{
                'Command' = 'Restore-PrintQueue'
                'Args' = @{
                    'Config' = '@config'
                }
                'Output' = 'Host'
            }
        )
        'RESTART' = @(
            @{
                'Command' = 'Restart-Service'
                'Args' = @{
                    'Name' = '@config.ServiceName'
                }
                'Output' = 'Host'
            }
            @{
                'Command' = 'Write-Host'
                'Args' = @{
                    'Object' = 'Print Spooler restarted.'
                    'ForegroundColor' = 'Green'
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
