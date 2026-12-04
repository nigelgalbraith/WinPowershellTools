@{
    # ==================================================
    # TOOL DEFINITION
    # ==================================================

    'TOOL_TYPE' = 'PRINTER MANAGEMENT UTILITY'
    'DESCRIPTION' = 'Manage printers, printer drivers, print queues, spooler services and printing system resets.'
    'CONFIG_PATH' = 'config/PrintersConfig.json'
    'CONFIG_DOC' = 'doc/PrintersDoc.json'
    'REQUIRES_ADMIN' = $true
    'MODULE' = 'modules/PrintersUtils.psm1'


    # ==================================================
    # VALIDATION CONFIGURATION
    # ==================================================

    'VALIDATION_CONFIG' = @{
        'backup_location' = @{
            'Type' = 'DirectoryPath'
            'Target' = 'BackupLocation'
        }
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
        'ServiceName' = 'Spooler'
        'SpoolerPath' = '%SystemRoot%\System32\spool\PRINTERS'
        'PrintBrmPath' = '%SystemRoot%\System32\spool\tools\PrintBrm.exe'
        'BackupPrefix' = 'PrinterSpoolBackup'
        'RestorePrefix' = 'PreRestoreBackup'
        'ConfigurationBackupPrefix' = 'PrinterConfigurationBackup'
        'ConfigurationBackupExtension' = '.printerExport'
        'ConfigurationBackupFilter' = '*.printerExport'
        'BackupFilter' = '*.zip'
        'BackupExtension' = '.zip'
        'Extensions' = @(
            '.spl'
            '.shd'
        )
        'StartupEnabled' = 'Automatic'
        'StartupDisabled' = 'Disabled'
        'RestoreConfirm' = 'Restore this trusted backup? Pending jobs may print again.'
        'ConfigurationRestoreConfirm' = 'Restore the selected printer configuration backup?'
    }


    # ==================================================
    # DEPENDENCIES
    # ==================================================

    'DEPENDENCIES' = @(
        'Get-Printer'
        'Get-PrinterDriver'
        'Get-PrintJob'
        'Remove-Printer'
        'Remove-PrinterDriver'
        'Get-Service'
        'Set-Service'
        'Start-Service'
        'Stop-Service'
        'Restart-Service'
    )


    # ==================================================
    # STATUS FUNCTION CONFIGURATION
    # ==================================================

    'STATUS_FN_CONFIG' = @{
        'Command' = 'Get-PrinterStatus'
        'Args' = @{
            'Config' = '@config'
        }
    }


    # ==================================================
    # MENU ACTIONS
    # ==================================================

    'ACTIONS' = @{

        # --------------------------------------------------
        # STATUS ACTIONS
        # --------------------------------------------------

        '1' = @{
            'Name' = 'View Print Spooler status'
            'Group' = 'STATUS AND INFORMATION'
            'Color' = 'White'
            'Confirm' = $null
            'ExecuteState' = 'VIEW'
        }
        '2' = @{
            'Name' = 'View installed printers'
            'Group' = 'STATUS AND INFORMATION'
            'Color' = 'White'
            'Confirm' = $null
            'ExecuteState' = 'VIEW_PRINTERS'
        }
        '3' = @{
            'Name' = 'View installed printer drivers'
            'Group' = 'STATUS AND INFORMATION'
            'Color' = 'White'
            'Confirm' = $null
            'ExecuteState' = 'VIEW_DRIVERS'
        }
        '4' = @{
            'Name' = 'View pending print jobs'
            'Group' = 'STATUS AND INFORMATION'
            'Color' = 'White'
            'Confirm' = $null
            'ExecuteState' = 'VIEW_JOBS'
        }

        # --------------------------------------------------
        # SERVICE ACTIONS
        # --------------------------------------------------

        '5' = @{
            'Name' = 'Enable Print Spooler'
            'Group' = 'SERVICE MANAGEMENT'
            'Color' = 'Green'
            'Confirm' = 'Enable and start the Print Spooler?'
            'ExecuteState' = 'ENABLE'
        }
        '6' = @{
            'Name' = 'Disable Print Spooler'
            'Group' = 'SERVICE MANAGEMENT'
            'Color' = 'Yellow'
            'Confirm' = 'Stop and disable the Print Spooler?'
            'ExecuteState' = 'DISABLE'
        }
        '7' = @{
            'Name' = 'Start Print Spooler'
            'Group' = 'SERVICE MANAGEMENT'
            'Color' = 'Green'
            'Confirm' = 'Start the Print Spooler?'
            'ExecuteState' = 'START'
        }
        '8' = @{
            'Name' = 'Stop Print Spooler'
            'Group' = 'SERVICE MANAGEMENT'
            'Color' = 'Yellow'
            'Confirm' = 'Stop the Print Spooler?'
            'ExecuteState' = 'STOP'
        }
        '9' = @{
            'Name' = 'Restart Print Spooler'
            'Group' = 'SERVICE MANAGEMENT'
            'Color' = 'Green'
            'Confirm' = 'Restart the Print Spooler?'
            'ExecuteState' = 'RESTART'
        }

        # --------------------------------------------------
        # PRINT QUEUE ACTIONS
        # --------------------------------------------------

        '10' = @{
            'Name' = 'Back up print queue'
            'Group' = 'PRINT QUEUE MANAGEMENT'
            'Color' = 'Green'
            'Confirm' = 'Back up the current print queue?'
            'ExecuteState' = 'BACKUP_QUEUE'
        }
        '11' = @{
            'Name' = 'Restore print queue'
            'Group' = 'PRINT QUEUE MANAGEMENT'
            'Color' = 'Green'
            'Confirm' = $null
            'ExecuteState' = 'RESTORE_QUEUE'
        }
        '12' = @{
            'Name' = 'Clear print queue'
            'Group' = 'PRINT QUEUE MANAGEMENT'
            'Color' = 'Yellow'
            'Confirm' = 'Back up and clear all pending print jobs?'
            'ExecuteState' = 'CLEAR_QUEUE'
        }

        # --------------------------------------------------
        # CONFIGURATION BACKUP ACTIONS
        # --------------------------------------------------

        '13' = @{
            'Name' = 'Back up printer configuration'
            'Group' = 'CONFIGURATION BACKUP'
            'Color' = 'Green'
            'Confirm' = 'Back up installed printers, drivers and ports?'
            'ExecuteState' = 'BACKUP_CONFIGURATION'
        }
        '14' = @{
            'Name' = 'Restore printer configuration'
            'Group' = 'CONFIGURATION BACKUP'
            'Color' = 'Green'
            'Confirm' = $null
            'ExecuteState' = 'RESTORE_CONFIGURATION'
        }

        # --------------------------------------------------
        # PRINTER MANAGEMENT ACTIONS
        # --------------------------------------------------

        '15' = @{
            'Name' = 'Remove all printers'
            'Group' = 'PRINTER MANAGEMENT'
            'Color' = 'Red'
            'Confirm' = 'Back up the printer configuration and remove all installed printers?'
            'ExecuteState' = 'REMOVE_PRINTERS'
        }
        '16' = @{
            'Name' = 'Remove unused printer drivers'
            'Group' = 'PRINTER MANAGEMENT'
            'Color' = 'Yellow'
            'Confirm' = 'Back up the printer configuration and remove unused printer drivers?'
            'ExecuteState' = 'REMOVE_DRIVERS'
        }

        # --------------------------------------------------
        # COMBINED RESET ACTIONS
        # --------------------------------------------------

        '17' = @{
            'Name' = 'Run All - Reset Printing System'
            'Group' = 'COMBINED OPERATIONS'
            'Color' = 'Yellow'
            'Confirm' = 'Back up and clear pending jobs, enable and start the Print Spooler?'
            'ExecuteState' = 'RESET_SYSTEM'
        }
        '18' = @{
            'Name' = 'Full Printer Reset - Remove Printers and Drivers'
            'Group' = 'COMBINED OPERATIONS'
            'Color' = 'Red'
            'Confirm' = 'Back up the printing system and remove installed printers, pending jobs and removable drivers?'
            'ExecuteState' = 'FULL_RESET'
        }

        # --------------------------------------------------
        # FILE MANAGEMENT ACTIONS
        # --------------------------------------------------

        '19' = @{
            'Name' = 'Open backup folder'
            'Group' = 'GENERAL OPERATIONS'
            'Color' = 'White'
            'Confirm' = $null
            'ExecuteState' = 'FOLDER'
        }

        # --------------------------------------------------
        # NAVIGATION ACTIONS
        # --------------------------------------------------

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

        'SHOW_STATUS' = @{
            'Command' = 'Show-PrinterStatus'
            'Args' = @{
                'Config' = '@config'
            }
            'Output' = 'Host'
        }
        'SHOW_SERVICE' = @{
            'Command' = 'Get-Service'
            'Args' = @{
                'Name' = '@config.ServiceName'
            }
            'Output' = 'Table'
        }
        'SHOW_PRINTERS' = @{
            'Command' = 'Get-Printer'
            'Args' = @{}
            'Output' = 'Table'
        }
        'SHOW_DRIVERS' = @{
            'Command' = 'Get-PrinterDriver'
            'Args' = @{}
            'Output' = 'Table'
        }
        'SHOW_JOBS' = @{
            'Command' = 'Get-AllPrintJobs'
            'Args' = @{}
            'Output' = 'Table'
        }

        # --------------------------------------------------
        # SERVICE STEPS
        # --------------------------------------------------

        'ENABLE_SPOOLER' = @{
            'Command' = 'Set-Service'
            'Args' = @{
                'Name' = '@config.ServiceName'
                'StartupType' = '@config.StartupEnabled'
            }
            'Output' = 'Host'
        }
        'DISABLE_SPOOLER' = @{
            'Command' = 'Set-Service'
            'Args' = @{
                'Name' = '@config.ServiceName'
                'StartupType' = '@config.StartupDisabled'
            }
            'Output' = 'Host'
        }
        'START_SPOOLER' = @{
            'Command' = 'Start-Service'
            'Args' = @{
                'Name' = '@config.ServiceName'
            }
            'Output' = 'Host'
        }
        'STOP_SPOOLER' = @{
            'Command' = 'Stop-Service'
            'Args' = @{
                'Name' = '@config.ServiceName'
            }
            'Output' = 'Host'
        }
        'RESTART_SPOOLER' = @{
            'Command' = 'Restart-Service'
            'Args' = @{
                'Name' = '@config.ServiceName'
            }
            'Output' = 'Host'
        }

        # --------------------------------------------------
        # PRINT QUEUE STEPS
        # --------------------------------------------------

        'BACKUP_QUEUE' = @{
            'Command' = 'Backup-PrintQueue'
            'Args' = @{
                'Config' = '@config'
            }
            'Output' = 'Host'
        }
        'CLEAR_QUEUE' = @{
            'Command' = 'Clear-PrintQueue'
            'Args' = @{
                'Config' = '@config'
            }
            'Output' = 'Host'
        }
        'RESTORE_QUEUE' = @{
            'Command' = 'Restore-PrintQueue'
            'Args' = @{
                'Config' = '@config'
            }
            'Output' = 'Host'
        }

        # --------------------------------------------------
        # PRINTER MANAGEMENT STEPS
        # --------------------------------------------------

        'REMOVE_PRINTERS' = @{
            'Command' = 'Remove-AllPrinters'
            'Args' = @{}
            'Output' = 'Host'
        }
        'REMOVE_DRIVERS' = @{
            'Command' = 'Remove-UnusedPrinterDrivers'
            'Args' = @{}
            'Output' = 'Host'
        }

        # --------------------------------------------------
        # CONFIGURATION BACKUP STEPS
        # --------------------------------------------------

        'BACKUP_CONFIGURATION' = @{
            'Command' = 'Backup-PrinterConfiguration'
            'Args' = @{
                'Config' = '@config'
            }
            'Output' = 'Host'
        }
        'RESTORE_CONFIGURATION' = @{
            'Command' = 'Restore-PrinterConfiguration'
            'Args' = @{
                'Config' = '@config'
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

        'VIEW' = @(
            'SHOW_STATUS'
        )
        'VIEW_PRINTERS' = @(
            'SHOW_PRINTERS'
        )
        'VIEW_DRIVERS' = @(
            'SHOW_DRIVERS'
        )
        'VIEW_JOBS' = @(
            'SHOW_JOBS'
        )

        # --------------------------------------------------
        # SERVICE PIPELINES
        # --------------------------------------------------

        'ENABLE' = @(
            'ENABLE_SPOOLER'
            'START_SPOOLER'
            'SHOW_STATUS'
        )
        'DISABLE' = @(
            'STOP_SPOOLER'
            'DISABLE_SPOOLER'
            'SHOW_STATUS'
        )
        'START' = @(
            'START_SPOOLER'
            'SHOW_SERVICE'
        )
        'STOP' = @(
            'STOP_SPOOLER'
            'SHOW_SERVICE'
        )
        'RESTART' = @(
            'RESTART_SPOOLER'
            'SHOW_SERVICE'
        )

        # --------------------------------------------------
        # PRINT QUEUE PIPELINES
        # --------------------------------------------------

        'BACKUP_QUEUE' = @(
            'BACKUP_QUEUE'
        )
        'CLEAR_QUEUE' = @(
            'STOP_SPOOLER'
            'BACKUP_QUEUE'
            'CLEAR_QUEUE'
            'START_SPOOLER'
            'SHOW_STATUS'
        )
        'RESTORE_QUEUE' = @(
            'RESTORE_QUEUE'
            'SHOW_STATUS'
        )

        # --------------------------------------------------
        # PRINTER MANAGEMENT PIPELINES
        # --------------------------------------------------

        'REMOVE_PRINTERS' = @(
            'BACKUP_CONFIGURATION'
            'REMOVE_PRINTERS'
            'SHOW_STATUS'
        )
        'REMOVE_DRIVERS' = @(
            'BACKUP_CONFIGURATION'
            'REMOVE_DRIVERS'
            'SHOW_DRIVERS'
        )

        # --------------------------------------------------
        # CONFIGURATION BACKUP PIPELINES
        # --------------------------------------------------

        'BACKUP_CONFIGURATION' = @(
            'BACKUP_CONFIGURATION'
        )
        'RESTORE_CONFIGURATION' = @(
            'RESTORE_CONFIGURATION'
            'SHOW_STATUS'
        )

        # --------------------------------------------------
        # COMBINED RESET PIPELINES
        # --------------------------------------------------

        'RESET_SYSTEM' = @(
            'STOP_SPOOLER'
            'BACKUP_QUEUE'
            'CLEAR_QUEUE'
            'ENABLE_SPOOLER'
            'START_SPOOLER'
            'SHOW_STATUS'
        )
        'FULL_RESET' = @(
            'ENABLE_SPOOLER'
            'START_SPOOLER'
            'BACKUP_CONFIGURATION'
            'STOP_SPOOLER'
            'BACKUP_QUEUE'
            'CLEAR_QUEUE'
            'START_SPOOLER'
            'REMOVE_PRINTERS'
            'REMOVE_DRIVERS'
            'RESTART_SPOOLER'
            'SHOW_STATUS'
        )

        # --------------------------------------------------
        # FILE MANAGEMENT PIPELINES
        # --------------------------------------------------

        'FOLDER' = @(
            'OPEN_BACKUP_FOLDER'
        )
    }
}