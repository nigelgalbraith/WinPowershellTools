#requires -Version 5.1

param(
    [switch]$ValidateOnly
)


# ==================================================
# CONFIGURATION CONSTANTS
# ==================================================

$ROOT             = $PSScriptRoot
$LOADER_PATH      = $PSCommandPath
$POWERSHELL_PATH  = Join-Path $PSHOME 'powershell.exe'
$ADMIN_ROLE       = [Security.Principal.WindowsBuiltInRole]::Administrator
$COMPUTER_NAME    = $env:COMPUTERNAME
$DESKTOP_PATH     = [Environment]::GetFolderPath('Desktop')
$MENU_TITLE       = 'WINDOWS TOOLS LOADER'
$MENU_WIDTH       = 60
$SELECTION_PROMPT = 'Select an option'
$RETURN_PROMPT    = 'Press Enter to return to the menu'
$EXIT_PROMPT      = 'Press Enter to exit'
$ERROR_DELAY      = 2
$EXIT_OPTION      = '0'
$EXIT_LABEL       = 'Exit'
$TOOL_COLOR       = 'Green'
$EXIT_COLOR       = 'Red'

$SHARED_MODULES = @(
    'modules/SystemUtils.psm1'
    'modules/DisplayUtils.psm1'
    'modules/FileUtils.psm1'
    'modules/JsonUtils.psm1'
    'modules/ZipUtils.psm1'
    'modules/ServiceUtils.psm1'
    'modules/RegistryUtils.psm1'
    'modules/StateMachineUtils.psm1'
)


# ==================================================
# LOADER FUNCTIONS
# ==================================================

function Open-Tool {
    param(
        [string]$Root,
        [hashtable]$Definition,
        [string]$DesktopPath,
        [string]$ComputerName,
        [bool]$IsAdministrator,
        [string]$SelectionPrompt,
        [string]$ReturnPrompt,
        [int]$ErrorDelay,
        [bool]$Validate
    )
    if (-not $Validate -and $Definition.REQUIRES_ADMIN -and -not $IsAdministrator) {
        throw 'Administrator privileges are required.'
    }
    $config = Read-ToolConfig `
        -Root $Root `
        -Definition $Definition `
        -DesktopPath $DesktopPath `
        -ComputerName $ComputerName
    Import-Module `
        -Name (Join-Path $Root $Definition.MODULE) `
        -Global `
        -DisableNameChecking `
        -ErrorAction Stop
    Test-ToolDefinition `
        -Definition $Definition `
        -Config $config
    $null = Read-JsonFile `
        -Path (Join-Path $Root $Definition.CONFIG_DOC)
    if ($Validate) {
        Write-Host "$($Definition.TOOL_TYPE): definitions and configuration validated." -ForegroundColor Green
        return
    }
    Initialize-Directory -Path $config.BackupPath
    Invoke-ToolMenu `
        -Root $Root `
        -Definition $Definition `
        -Config $config `
        -SelectionPrompt $SelectionPrompt `
        -ReturnPrompt $ReturnPrompt `
        -ErrorDelay $ErrorDelay
}


# ==================================================
# MAIN
# ==================================================

function Main {
    param(
        [bool]$Validate
    )
    $ErrorActionPreference = 'Stop'
    try {
        foreach ($module in $SHARED_MODULES) {
            Import-Module `
                -Name (Join-Path $ROOT $module) `
                -Global `
                -DisableNameChecking `
                -ErrorAction Stop
        }
        $tools = @(Get-ToolDefinitions -Root $ROOT)
        if ($tools.Count -eq 0) {
            throw 'No tool definitions found.'
        }
        $admin = Test-Administrator -Role $ADMIN_ROLE
        $requiresAdmin = @($tools | Where-Object {
            $_.Definition.REQUIRES_ADMIN
        }).Count -gt 0
        if (-not $Validate -and -not $admin -and $requiresAdmin) {
            Start-Process `
                -FilePath $POWERSHELL_PATH `
                -ArgumentList ('-NoLogo -NoProfile -File "{0}"' -f $LOADER_PATH) `
                -WorkingDirectory $ROOT `
                -Verb RunAs `
                -ErrorAction Stop
            return
        }
        $parameters = @{
            Root            = $ROOT
            DesktopPath     = $DESKTOP_PATH
            ComputerName    = $COMPUTER_NAME
            IsAdministrator = $admin
            SelectionPrompt = $SELECTION_PROMPT
            ReturnPrompt    = $RETURN_PROMPT
            ErrorDelay      = $ERROR_DELAY
            Validate        = $Validate
        }
        if ($Validate) {
            foreach ($tool in $tools) {
                Open-Tool @parameters -Definition $tool.Definition
            }
            return
        }
        $options = [ordered]@{}
        $descriptions = @{}
        $colors = @{}
        for ($i = 0; $i -lt $tools.Count; $i++) {
            $key = [string]($i + 1)
            $options[$key] = $tools[$i].Definition.TOOL_TYPE
            $descriptions[$key] = $tools[$i].Definition.DESCRIPTION
            $colors[$key] = $TOOL_COLOR
        }
        $options[$EXIT_OPTION] = $EXIT_LABEL
        $colors[$EXIT_OPTION] = $EXIT_COLOR
        while ($true) {
            Show-Menu `
                -Title $MENU_TITLE `
                -Width $MENU_WIDTH `
                -Options $options `
                -Colors $colors `
                -Descriptions $descriptions
            $choice = ([string](Read-Host $SELECTION_PROMPT)).Trim()
            if ($choice -eq $EXIT_OPTION) {
                return
            }
            if (-not $options.Contains($choice)) {
                Write-Host 'Invalid selection.' -ForegroundColor Yellow
                Start-Sleep -Seconds $ERROR_DELAY
                continue
            }
            try {
                Open-Tool `
                    @parameters `
                    -Definition $tools[([int]$choice - 1)].Definition
            }
            catch {
                Write-Host "`nTOOL FAILED: $($_.Exception.Message)" -ForegroundColor Red
                [void](Read-Host $RETURN_PROMPT)
            }
        }
    }
    catch {
        Write-Host "`nINITIALIZATION FAILED: $($_.Exception.Message)" -ForegroundColor Red
        if (-not $Validate) {
            [void](Read-Host $EXIT_PROMPT)
        }
        exit 1
    }
}


# ==================================================
# EXECUTION
# ==================================================

Main -Validate $ValidateOnly.IsPresent