@{
    # ==================================================
    # TOOL DEFINITION
    # ==================================================

    'TOOL_TYPE' = 'APPLICATION DOWNLOAD AND INSTALLATION'
    'DESCRIPTION' = 'Search, download, install and manage application lists using WinGet.'
    'CONFIG_PATH' = 'config/DownloadsConfig.json'
    'CONFIG_DOC' = 'doc/DownloadsDoc.json'
    'REQUIRES_ADMIN' = $true
    'MODULE' = 'modules/DownloadsUtils.psm1'


    # ==================================================
    # VALIDATION CONFIGURATION
    # ==================================================

    'VALIDATION_CONFIG' = @{
        'download_location' = @{
            'Type' = 'DirectoryPath'
            'Target' = 'DownloadLocation'
        }
        'download_folder' = @{
            'Type' = 'FolderName'
            'Target' = 'DownloadFolder'
        }
        'software_list' = @{
            'Type' = 'FilePath'
            'AllowMissing' = $true
            'Target' = 'SoftwareList'
        }
        'menu_width' = @{
            'Type' = 'Integer'
            'Minimum' = 40
            'Maximum' = 160
            'Target' = 'MenuWidth'
        }
        'install' = @{
            'Type' = 'Boolean'
            'Target' = 'Install'
        }
        'silent_install' = @{
            'Type' = 'Boolean'
            'Target' = 'SilentInstall'
        }
    }


    # ==================================================
    # DERIVED PATHS
    # ==================================================

    'DERIVED_PATHS' = @{
        'DownloadPath' = @{
            'Location' = 'DownloadLocation'
            'Folder' = 'DownloadFolder'
        }
    }


    # ==================================================
    # CONFIGURATION CONSTANTS
    # ==================================================

    'CONFIG' = @{
        'ConfirmPrompt' = 'Type Y to continue'
        'ConfirmResponse' = 'Y'
        'WinGetCommand' = 'winget.exe'
        'WinGetSource' = 'winget'
        'GenerateSoftwareListWinGet' = 'applications/GenerateSoftwareListWinGet/GenerateSoftwareListWinGet.bat'
        'GenerateSoftwareListHTML' = 'applications/GenerateSoftwareListHTML/GenerateSoftwareListHTML.bat'
        'SelectedApplications' = @()
        'OperationResults' = @()
    }


    # ==================================================
    # DEPENDENCIES
    # ==================================================

    'DEPENDENCIES' = @(
        'winget.exe'
    )


    # ==================================================
    # STATUS FUNCTION CONFIGURATION
    # ==================================================

    'STATUS_FN_CONFIG' = @{
        'Command' = 'Get-DownloadsStatus'
        'Args' = @{
            'Config' = '@config'
        }
    }


    # ==================================================
    # MENU ACTIONS
    # ==================================================

    'ACTIONS' = @{

        # --------------------------------------------------
        # SOFTWARE LIST GENERATION ACTIONS
        # --------------------------------------------------

        '1' = @{
            'Name' = 'Generate software list from WinGet'
            'Group' = 'GENERATE SOFTWARE LIST'
            'Color' = 'Green'
            'Confirm' = $null
            'ExecuteState' = 'GENERATE_SOFTWARE_LIST_WINGET'
        }
        '2' = @{
            'Name' = 'Generate software list from HTML'
            'Group' = 'GENERATE SOFTWARE LIST'
            'Color' = 'Green'
            'Confirm' = $null
            'ExecuteState' = 'GENERATE_SOFTWARE_LIST_HTML'
        }

        # --------------------------------------------------
        # STATUS ACTIONS
        # --------------------------------------------------

        '3' = @{
            'Name' = 'View WinGet version'
            'Group' = 'STATUS AND INFORMATION'
            'Color' = 'White'
            'Confirm' = $null
            'ExecuteState' = 'WINGET_VERSION'
        }
        '4' = @{
            'Name' = 'View installed applications'
            'Group' = 'STATUS AND INFORMATION'
            'Color' = 'White'
            'Confirm' = $null
            'ExecuteState' = 'INSTALLED_APPLICATIONS'
        }
        '5' = @{
            'Name' = 'View configured applications'
            'Group' = 'STATUS AND INFORMATION'
            'Color' = 'White'
            'Confirm' = $null
            'ExecuteState' = 'CONFIGURED_APPLICATIONS'
        }

        # --------------------------------------------------
        # SEARCH ACTIONS
        # --------------------------------------------------

        '6' = @{
            'Name' = 'Search applications'
            'Group' = 'SEARCH APPLICATIONS'
            'Color' = 'White'
            'Confirm' = $null
            'ExecuteState' = 'SEARCH'
            'TargetSelection' = @{
                'Title' = 'SELECT APPLICATIONS TO SEARCH'
                'Command' = 'Get-ConfiguredApplications'
                'Args' = @{
                    'Path' = '@config.SoftwareList'
                }
                'ConfigKey' = 'SelectedApplications'
                'AllLabel' = 'ALL applications'
            }
        }

        # --------------------------------------------------
        # DOWNLOAD ACTIONS
        # --------------------------------------------------

        '7' = @{
            'Name' = 'Download applications'
            'Group' = 'DOWNLOAD APPLICATIONS'
            'Color' = 'Green'
            'Confirm' = 'Download the selected applications?'
            'ExecuteState' = 'DOWNLOAD'
            'TargetSelection' = @{
                'Title' = 'SELECT APPLICATIONS TO DOWNLOAD'
                'Command' = 'Get-ConfiguredApplications'
                'Args' = @{
                    'Path' = '@config.SoftwareList'
                }
                'ConfigKey' = 'SelectedApplications'
                'AllLabel' = 'ALL applications'
            }
        }
        '8' = @{
            'Name' = 'Open download folder'
            'Group' = 'DOWNLOAD APPLICATIONS'
            'Color' = 'White'
            'Confirm' = $null
            'ExecuteState' = 'FOLDER'
        }

        # --------------------------------------------------
        # INSTALLATION ACTIONS
        # --------------------------------------------------

        '9' = @{
            'Name' = 'Install applications'
            'Group' = 'INSTALL APPLICATIONS'
            'Color' = 'Green'
            'Confirm' = 'Install the selected applications?'
            'ExecuteState' = 'INSTALL'
            'TargetSelection' = @{
                'Title' = 'SELECT APPLICATIONS TO INSTALL'
                'Command' = 'Get-ConfiguredApplications'
                'Args' = @{
                    'Path' = '@config.SoftwareList'
                }
                'ConfigKey' = 'SelectedApplications'
                'AllLabel' = 'ALL applications'
            }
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
        # SOFTWARE LIST GENERATION STEPS
        # --------------------------------------------------

        'OPEN_SOFTWARE_LIST_GENERATOR_WINGET' = @{
            'Command' = 'Start-Process'
            'Args' = @{
                'FilePath' = '@config.GenerateSoftwareListWinGet'
                'WindowStyle' = 'Minimized'
                'Wait' = $true
            }
            'Output' = 'Discard'
        }
        'OPEN_SOFTWARE_LIST_GENERATOR_HTML' = @{
            'Command' = 'Start-Process'
            'Args' = @{
                'FilePath' = '@config.GenerateSoftwareListHTML'
                'WindowStyle' = 'Minimized'
                'Wait' = $true
            }
            'Output' = 'Discard'
        }

        # --------------------------------------------------
        # STATUS STEPS
        # --------------------------------------------------

        'SHOW_WINGET_VERSION' = @{
            'Command' = 'Get-WinGetVersion'
            'Args' = @{
                'Command' = '@config.WinGetCommand'
            }
            'Output' = 'Host'
        }
        'SHOW_INSTALLED_APPLICATIONS' = @{
            'Command' = 'Get-InstalledApplications'
            'Args' = @{
                'Command' = '@config.WinGetCommand'
            }
            'Output' = 'Host'
        }
        'SHOW_CONFIGURED_APPLICATIONS' = @{
            'Command' = 'Get-ConfiguredApplications'
            'Args' = @{
                'Path' = '@config.SoftwareList'
            }
            'Output' = 'Host'
        }

        # --------------------------------------------------
        # SEARCH STEPS
        # --------------------------------------------------

        'SEARCH_APPLICATIONS' = @{
            'Command' = 'Search-WinGetApplications'
            'Args' = @{
                'Command' = '@config.WinGetCommand'
                'Source' = '@config.WinGetSource'
                'Applications' = '@config.SelectedApplications'
            }
            'Output' = 'Store'
            'Result' = 'OperationResults'
        }

        # --------------------------------------------------
        # DOWNLOAD STEPS
        # --------------------------------------------------

        'DOWNLOAD_APPLICATIONS' = @{
            'Command' = 'Download-Applications'
            'Args' = @{
                'Command' = '@config.WinGetCommand'
                'Source' = '@config.WinGetSource'
                'Applications' = '@config.SelectedApplications'
                'Destination' = '@config.DownloadPath'
            }
            'Output' = 'Store'
            'Result' = 'OperationResults'
        }
        'OPEN_DOWNLOAD_FOLDER' = @{
            'Command' = 'Invoke-Item'
            'Args' = @{
                'LiteralPath' = '@config.DownloadPath'
            }
            'Output' = 'Host'
        }

        # --------------------------------------------------
        # INSTALLATION STEPS
        # --------------------------------------------------

        'INSTALL_APPLICATIONS' = @{
            'Command' = 'Install-Applications'
            'Args' = @{
                'Command' = '@config.WinGetCommand'
                'Source' = '@config.WinGetSource'
                'Applications' = '@config.SelectedApplications'
                'Install' = '@config.Install'
                'Silent' = '@config.SilentInstall'
            }
            'Output' = 'Store'
            'Result' = 'OperationResults'
        }

        # --------------------------------------------------
        # OPERATION RESULT STEPS
        # --------------------------------------------------

        'SHOW_OPERATION_RESULTS' = @{
            'Command' = 'Write-Output'
            'Args' = @{
                'InputObject' = '@config.OperationResults'
            }
            'Output' = 'Table'
        }
    }


    # ==================================================
    # PIPELINE STATES
    # ==================================================

    'PIPELINE_STATES' = @{

        # --------------------------------------------------
        # SOFTWARE LIST GENERATION PIPELINES
        # --------------------------------------------------

        'GENERATE_SOFTWARE_LIST_WINGET' = @(
            'OPEN_SOFTWARE_LIST_GENERATOR_WINGET'
        )
        'GENERATE_SOFTWARE_LIST_HTML' = @(
            'OPEN_SOFTWARE_LIST_GENERATOR_HTML'
        )

        # --------------------------------------------------
        # STATUS PIPELINES
        # --------------------------------------------------

        'WINGET_VERSION' = @(
            'SHOW_WINGET_VERSION'
        )
        'INSTALLED_APPLICATIONS' = @(
            'SHOW_INSTALLED_APPLICATIONS'
        )
        'CONFIGURED_APPLICATIONS' = @(
            'SHOW_CONFIGURED_APPLICATIONS'
        )

        # --------------------------------------------------
        # SEARCH PIPELINES
        # --------------------------------------------------

        'SEARCH' = @(
            'SEARCH_APPLICATIONS'
            'SHOW_OPERATION_RESULTS'
        )

        # --------------------------------------------------
        # DOWNLOAD PIPELINES
        # --------------------------------------------------

        'DOWNLOAD' = @(
            'DOWNLOAD_APPLICATIONS'
            'SHOW_OPERATION_RESULTS'
        )
        'FOLDER' = @(
            'OPEN_DOWNLOAD_FOLDER'
        )

        # --------------------------------------------------
        # INSTALLATION PIPELINES
        # --------------------------------------------------

        'INSTALL' = @(
            'INSTALL_APPLICATIONS'
            'SHOW_OPERATION_RESULTS'
        )
    }
}