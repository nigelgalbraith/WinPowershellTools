#requires -Version 5.1

# ==================================================
# CONSTANTS
# ==================================================

$ROOT                 = $PSScriptRoot
$COMMON_MODULE        = Join-Path $ROOT "Tools\Common\Common.psm1"
$POWERSHELL_PATH       = Join-Path $PSHOME "powershell.exe"
$POWERSHELL_ARGUMENTS  = '-NoProfile -File "{0}"'
$ADMIN_ROLE           = [Security.Principal.WindowsBuiltInRole]::Administrator
$ADMIN_VERB           = "RunAs"
$MENU_TITLE           = "WINDOWS TOOLS LOADER"
$MENU_WIDTH           = 60
$CONFIRM_PROMPT       = "Run this script? Type Y to continue"
$CONFIRM_RESPONSE     = "Y"
$RETURN_PROMPT        = "Press Enter to return to the menu"
$SELECTION_PROMPT     = "Select a script number"
$EXIT_PROMPT          = "Press Enter to exit"
$EXIT_LABEL           = "Exit"
$EXIT_NUMBER          = 0
$ERROR_DELAY          = 2
$AVAILABLE_COLOR      = "Green"
$MISSING_COLOR        = "Red"
$EXIT_COLOR           = "Red"
$MISSING_LABEL        = "[MISSING]"
$ADMIN_LABEL          = "Administrator required"


# ==================================================
# SCRIPT DEFINITIONS
# ==================================================

$SCRIPTS = [ordered]@{
    "WindowsSecurity" = @{
        Name          = "Windows Security"
        Path          = "Tools\Security.ps1"
        Description   = "Manage Microsoft Defender and SmartScreen settings."
        RequiresAdmin = $true
    }
    "WindowsUpdates" = @{
        Name          = "Windows Updates"
        Path          = "Tools\WindowsUpdates.ps1"
        Description   = "Manage Windows Update settings. WARNING: Can prevent important security updates."
        RequiresAdmin = $true
    }
    "Printers" = @{
        Name          = "Printers"
        Path          = "Tools\Printers.ps1"
        Description   = "Manage printers, print spooler, print queues, backups and restoration."
        RequiresAdmin = $true
    }
}


# ==================================================
# FUNCTIONS
# ==================================================

function Get-RegisteredScripts {
    param(
        [string]$Root,
        [System.Collections.IDictionary]$Scripts
    )
    foreach ($key in $Scripts.Keys) {
        $definition = $Scripts[$key]
        $fullPath = Join-Path -Path $Root -ChildPath $definition.Path
        [PSCustomObject]@{
            Key           = $key
            Name          = $definition.Name
            Path          = $definition.Path
            FullPath      = $fullPath
            Description   = $definition.Description
            RequiresAdmin = [bool]$definition.RequiresAdmin
            Exists        = Test-Path -LiteralPath $fullPath -PathType Leaf
        }
    }
}


function Start-SelectedScript {
    param(
        [PSCustomObject]$Tool,
        [string]$PowerShellPath,
        [string]$ArgumentFormat,
        [Security.Principal.WindowsBuiltInRole]$AdminRole,
        [string]$AdminVerb
    )
    Assert-RegularFile -Path $PowerShellPath
    Assert-RegularFile -Path $Tool.FullPath
    $parameters = @{
        FilePath         = $PowerShellPath
        ArgumentList     = ($ArgumentFormat -f $Tool.FullPath)
        WorkingDirectory = Split-Path -Parent $Tool.FullPath
        Wait             = $true
        PassThru         = $true
        ErrorAction      = "Stop"
    }
    if ($Tool.RequiresAdmin -and -not (Test-Administrator -Role $AdminRole)) {
        $parameters["Verb"] = $AdminVerb
    }
    $process = Start-Process @parameters
    try {
        return $process.ExitCode
    }
    finally {
        $process.Dispose()
    }
}


# ==================================================
# MAIN
# ==================================================

function Main {
    try {
        if (-not (Test-Path -LiteralPath $COMMON_MODULE -PathType Leaf)) {
            throw "Common module not found: $COMMON_MODULE"
        }
        Import-Module -Name $COMMON_MODULE -DisableNameChecking -ErrorAction Stop
        Assert-RegularFile -Path $POWERSHELL_PATH
    }
    catch {
        Write-Host "LOADER INITIALIZATION FAILED" -ForegroundColor Red
        Write-Host $_.Exception.Message -ForegroundColor Red
        [void](Read-Host $EXIT_PROMPT)
        exit 1
    }
    while ($true) {
        try {
            $registeredScripts = @(Get-RegisteredScripts -Root $ROOT -Scripts $SCRIPTS)
            $menuOptions = [ordered]@{}
            $menuColors = @{}
            $menuDescriptions = @{}
            $menuStatus = [ordered]@{
                "Tools folder" = $ROOT
                "Registered"   = $registeredScripts.Count
                "Available"    = @($registeredScripts | Where-Object { $_.Exists }).Count
                "Missing"      = @($registeredScripts | Where-Object { -not $_.Exists }).Count
                "Administrator" = Test-Administrator -Role $ADMIN_ROLE
            }
            for ($i = 0; $i -lt $registeredScripts.Count; $i++) {
                $tool = $registeredScripts[$i]
                $number = [string]($i + 1)
                $description = $tool.Description
                if ($tool.Exists) {
                    $menuOptions[$number] = $tool.Name
                    $menuColors[$number] = $AVAILABLE_COLOR
                }
                else {
                    $menuOptions[$number] = "{0} {1}" -f $tool.Name, $MISSING_LABEL
                    $menuColors[$number] = $MISSING_COLOR
                    $description += " File not found: $($tool.Path)"
                }
                if ($tool.RequiresAdmin) {
                    $description += " [$ADMIN_LABEL]"
                }
                $menuDescriptions[$number] = $description
            }
            $exitKey = [string]$EXIT_NUMBER
            $menuOptions[$exitKey] = $EXIT_LABEL
            $menuColors[$exitKey] = $EXIT_COLOR
            Show-Menu `
                -Title $MENU_TITLE `
                -Width $MENU_WIDTH `
                -Options $menuOptions `
                -Status $menuStatus `
                -Colors $menuColors `
                -Descriptions $menuDescriptions
            $choice = Read-Host $SELECTION_PROMPT
            $selectedNumber = 0
            if (-not [int]::TryParse($choice, [ref]$selectedNumber)) {
                Write-Host "Enter a valid menu number." -ForegroundColor Yellow
                Start-Sleep -Seconds $ERROR_DELAY
                continue
            }
            if ($selectedNumber -eq $EXIT_NUMBER) {
                break
            }
            if ($selectedNumber -lt 1 -or $selectedNumber -gt $registeredScripts.Count) {
                Write-Host "That selection is not in the menu." -ForegroundColor Yellow
                Start-Sleep -Seconds $ERROR_DELAY
                continue
            }
            $selectedScript = $registeredScripts[$selectedNumber - 1]
            if (-not $selectedScript.Exists) {
                throw "Script file not found: $($selectedScript.FullPath)"
            }
            Write-Host ""
            Write-Host "Selected: $($selectedScript.Name)" -ForegroundColor Cyan
            Write-Host "Script:   $($selectedScript.Path)" -ForegroundColor Gray
            if (-not (Confirm-Operation `
                -Message $selectedScript.Description `
                -Prompt $CONFIRM_PROMPT `
                -Response $CONFIRM_RESPONSE)) {
                Write-Host "Cancelled." -ForegroundColor Yellow
                Start-Sleep -Seconds $ERROR_DELAY
                continue
            }
            if ($selectedScript.RequiresAdmin -and -not (Test-Administrator -Role $ADMIN_ROLE)) {
                Write-Host "Requesting administrator permission..." -ForegroundColor Yellow
            }
            $exitCode = Start-SelectedScript `
                -Tool $selectedScript `
                -PowerShellPath $POWERSHELL_PATH `
                -ArgumentFormat $POWERSHELL_ARGUMENTS `
                -AdminRole $ADMIN_ROLE `
                -AdminVerb $ADMIN_VERB
            Write-Host ""
            if ($exitCode -eq 0) {
                Write-Host "Script finished successfully." -ForegroundColor Green
            }
            else {
                Write-Host "Script finished with exit code $exitCode." -ForegroundColor Red
            }
        }
        catch {
            Write-Host ""
            Write-Host "OPERATION FAILED" -ForegroundColor Red
            Write-Host $_.Exception.Message -ForegroundColor Red
        }
        Write-Host ""
        [void](Read-Host $RETURN_PROMPT)
    }
    Write-Host ""
    Write-Host "Loader closed." -ForegroundColor Cyan
}


# ==================================================
# EXECUTION
# ==================================================

Main