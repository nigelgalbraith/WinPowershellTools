#requires -Version 5.1

# ==================================================
# CONFIGURATION
# ==================================================

function Get-ToolDefinitions {
    param(
        [string]$Root
    )
    $path = Join-Path $Root 'constants'
    foreach ($file in (Get-ChildItem -LiteralPath $path -Filter '*Constants.psd1' -File -ErrorAction Stop | Sort-Object Name)) {
        $definition = Import-PowerShellDataFile -LiteralPath $file.FullName -ErrorAction Stop
        foreach ($key in @('TOOL_TYPE', 'DESCRIPTION', 'CONFIG_PATH', 'CONFIG_DOC', 'REQUIRES_ADMIN', 'MODULE', 'CONFIG', 'VALIDATION_CONFIG', 'DEPENDENCIES', 'STATUS_FN_CONFIG', 'ACTIONS', 'PIPELINE_STATES')) {
            if (-not $definition.ContainsKey($key)) {
                throw "Missing definition field $key in $($file.Name)."
            }
        }
        [PSCustomObject]@{
            Name       = $file.BaseName -replace 'Constants$', ''
            Definition = $definition
        }
    }
}


function Read-ToolConfig {
    param(
        [string]$Root,
        [hashtable]$Definition,
        [string]$ComputerName
    )
    $data = Read-JsonFile -Path (Join-Path $Root $Definition.CONFIG_PATH)
    if ($null -eq $data -or $data -isnot [PSCustomObject] -or @($data.PSObject.Properties.Name).Count -ne 1 -or $null -eq $data.general -or $data.general -isnot [PSCustomObject]) {
        throw 'Configuration must contain a single general object.'
    }
    $schema = $Definition.VALIDATION_CONFIG
    $config = $Definition.CONFIG.Clone()
    foreach ($key in @($config.Keys)) {
        if ($config[$key] -is [string]) {
            $config[$key] = [Environment]::ExpandEnvironmentVariables($config[$key])
        }
    }
    foreach ($key in $data.general.PSObject.Properties.Name) {
        if (-not $schema.ContainsKey($key)) {
            throw "Unknown configuration field: general.$key"
        }
    }
    foreach ($key in $schema.Keys) {
        $property = $data.general.PSObject.Properties[$key]
        if ($null -eq $property -or $null -eq $property.Value) {
            throw "Missing configuration field: general.$key"
        }
        $rule = $schema[$key]
        $value = $property.Value
        switch ($rule.Type) {
            'DirectoryPath' {
                if ($value -isnot [string] -or [string]::IsNullOrWhiteSpace($value)) {
                    throw "general.$key must be a non-empty directory path."
                }
                $value = [Environment]::ExpandEnvironmentVariables($value)
                if ($value -match '%[^%]+%') {
                    throw "Unresolved environment variable: general.$key"
                }
                if ($value -notmatch '^(?:[A-Za-z]:[\\/]|\\\\[^\\]+\\[^\\]+)') {
                    throw "general.$key must be an absolute filesystem path."
                }
                $value = Get-FullFileSystemPath -Path $value
                Assert-SafePath -Path $value -AllowMissing $true
                if (Test-Path -LiteralPath $value -ErrorAction Stop) {
                    Assert-Directory -Path $value
                }
            }
            'FolderName' {
                if ($value -isnot [string]) {
                    throw "general.$key must be a string."
                }
                Assert-SafeFileName -Name $value
            }
            'Integer' {
                if (($value -isnot [int] -and $value -isnot [long]) -or $value -lt $rule.Minimum -or $value -gt $rule.Maximum) {
                    throw "general.$key must be an integer between $($rule.Minimum) and $($rule.Maximum)."
                }
            }
            default {
                throw "Unsupported validation type: $($rule.Type)"
            }
        }
        $config[$rule.Target] = $value
    }
    $config.ComputerName = $ComputerName
    $config.BackupPath = Join-Path $config.BackupLocation $config.BackupFolder
    Assert-SafePath -Path $config.BackupPath -AllowMissing $true
    if (Test-Path -LiteralPath $config.BackupPath -ErrorAction Stop) {
        Assert-Directory -Path $config.BackupPath
    }
    return $config
}


function Show-ToolConfigDoc {
    param(
        [string]$Root,
        [hashtable]$Definition
    )
    $doc = Read-JsonFile -Path (Join-Path $Root $Definition.CONFIG_DOC)
    Write-Host "Configuration: $($Definition.CONFIG_PATH)" -ForegroundColor Cyan
    foreach ($property in $doc.DESCRIPTION.PSObject.Properties) {
        Write-Host ('{0}: {1}' -f $property.Name, $property.Value)
    }
    Write-Host "`nExample:" -ForegroundColor Cyan
    ConvertTo-Json -InputObject $doc.EXAMPLE -Depth 10 | Out-Host
}


# ==================================================
# PIPELINE EXECUTION
# ==================================================

function Resolve-ToolArguments {
    param(
        [hashtable]$Arguments,
        [hashtable]$Config
    )
    $resolved = @{}
    foreach ($key in $Arguments.Keys) {
        $value = $Arguments[$key]
        if ($value -is [string] -and $value -eq '@config') {
            $value = $Config
        }
        elseif ($value -is [string] -and $value.StartsWith('@config.')) {
            $name = $value.Substring(8)
            if (-not $Config.ContainsKey($name)) {
                throw "Unknown configuration reference: $value"
            }
            $value = $Config[$name]
        }
        $resolved[$key] = $value
    }
    return $resolved
}


function Resolve-PipelineSteps {
    param(
        [hashtable]$Definition,
        [string]$State
    )
    if (-not $Definition.PIPELINE_STATES.ContainsKey($State)) {
        throw "Unknown pipeline state: $State"
    }
    foreach ($reference in @($Definition.PIPELINE_STATES[$State])) {
        if ($reference -is [string]) {
            if (-not $Definition.ContainsKey('PIPELINE_STEPS')) {
                throw "Pipeline step dictionary missing: $State"
            }
            if ($Definition.PIPELINE_STEPS -isnot [hashtable]) {
                throw 'PIPELINE_STEPS must be a hashtable.'
            }
            if (-not $Definition.PIPELINE_STEPS.ContainsKey($reference)) {
                throw "Unknown pipeline step: $reference in $State"
            }
            $step = $Definition.PIPELINE_STEPS[$reference]
        }
        elseif ($reference -is [hashtable]) {
            $step = $reference
        }
        else {
            throw "Invalid pipeline step in $State"
        }
        if ($step -isnot [hashtable]) {
            throw "Invalid pipeline step definition in $State"
        }
        $step
    }
}


function Test-ToolDefinition {
    param(
        [hashtable]$Definition,
        [hashtable]$Config
    )
    foreach ($name in $Definition.DEPENDENCIES) {
        $null = Get-Command -Name $name -ErrorAction Stop
    }
    if (-not $Definition.ACTIONS.ContainsKey('0') -or $null -ne $Definition.ACTIONS['0'].ExecuteState) {
        throw 'Tool must define option 0 as Return.'
    }
    foreach ($key in $Definition.ACTIONS.Keys) {
        $action = $Definition.ACTIONS[$key]
        if ($action -isnot [hashtable]) {
            throw "Invalid action definition: $key"
        }
        if ($action.ContainsKey('Group')) {
            if ($null -ne $action.Group -and $action.Group -isnot [string]) {
                throw "Invalid menu group for action $key."
            }
        }
        if ($key -eq '0') {
            continue
        }
        if ($key -notmatch '^[1-9][0-9]*$') {
            throw "Invalid menu option: $key"
        }
        $state = $action.ExecuteState
        if (-not $state -or -not $Definition.PIPELINE_STATES.ContainsKey($state)) {
            throw "Missing pipeline for action $key."
        }
    }
    $steps = @()
    if ($Definition.ContainsKey('PIPELINE_STEPS')) {
        if ($Definition.PIPELINE_STEPS -isnot [hashtable]) {
            throw 'PIPELINE_STEPS must be a hashtable.'
        }
        $steps += @($Definition.PIPELINE_STEPS.Values)
    }
    foreach ($state in $Definition.PIPELINE_STATES.Keys) {
        $pipeline = @(Resolve-PipelineSteps `
            -Definition $Definition `
            -State $state)
        if ($pipeline.Count -eq 0) {
            throw "Empty pipeline: $state"
        }
        $steps += $pipeline
    }
    foreach ($step in $steps) {
        if ($step -isnot [hashtable]) {
            throw 'Pipeline step must be a hashtable.'
        }
        if (-not $step.Command) {
            throw 'Pipeline step command is missing.'
        }
        if ($step.Args -isnot [hashtable]) {
            throw "Invalid arguments for pipeline command: $($step.Command)"
        }
        $null = Get-Command -Name $step.Command -ErrorAction Stop
        $null = Resolve-ToolArguments -Arguments $step.Args -Config $Config
        if ($step.Output -notin @('Host', 'List', 'Table', 'Discard')) {
            throw "Unsupported pipeline output: $($step.Output)"
        }
    }
    $null = Get-Command -Name $Definition.STATUS_FN_CONFIG.Command -ErrorAction Stop
    $null = Resolve-ToolArguments -Arguments $Definition.STATUS_FN_CONFIG.Args -Config $Config
}


function Invoke-ToolPipeline {
    param(
        [object[]]$Steps,
        [hashtable]$Config
    )
    $ErrorActionPreference = 'Stop'
    foreach ($step in $Steps) {
        $command = $step.Command
        $arguments = Resolve-ToolArguments `
            -Arguments $step.Args `
            -Config $Config
        try {
            switch ($step.Output) {
                'List' {
                    & $command @arguments | Format-List | Out-Host
                }
                'Table' {
                    & $command @arguments | Format-Table -AutoSize | Out-Host
                }
                'Discard' {
                    & $command @arguments | Out-Null
                }
                'Host' {
                    & $command @arguments | Out-Host
                }
                default {
                    throw "Unsupported pipeline output: $($step.Output)"
                }
            }
        }
        catch {
            throw "Pipeline command $command failed: $($_.Exception.Message). Earlier changes may remain applied."
        }
    }
}


# ==================================================
# MENU EXECUTION
# ==================================================

function Invoke-ToolMenu {
    param(
        [string]$Root,
        [hashtable]$Definition,
        [hashtable]$Config,
        [string]$SelectionPrompt,
        [string]$ReturnPrompt,
        [int]$ErrorDelay
    )
    $actionKeys = @($Definition.ACTIONS.Keys | Where-Object { $_ -ne '0' } | Sort-Object { [int]$_ })
    $groups = [ordered]@{}
    $hasGroups = $false
    foreach ($key in $actionKeys) {
        if (-not [string]::IsNullOrWhiteSpace($Definition.ACTIONS[$key].Group)) {
            $hasGroups = $true
            break
        }
    }
    if ($hasGroups) {
        foreach ($key in $actionKeys) {
            $group = [string]$Definition.ACTIONS[$key].Group
            if ([string]::IsNullOrWhiteSpace($group)) {
                $group = 'GENERAL OPERATIONS'
            }
            if (-not $groups.Contains($group)) {
                $groups[$group] = @()
            }
            $groups[$group] += $key
        }
    }
    $currentGroup = $null
    while ($true) {
        $options = [ordered]@{}
        $colors = @{}
        $actionMap = @{}
        $groupMap = @{}
        $title = $Definition.TOOL_TYPE
        $number = 1
        if ($hasGroups -and $null -eq $currentGroup) {
            foreach ($group in $groups.Keys) {
                $option = [string]$number
                $options[$option] = $group
                $colors[$option] = 'White'
                $groupMap[$option] = $group
                $number++
            }
        }
        elseif ($hasGroups) {
            $title = $currentGroup
            foreach ($key in $groups[$currentGroup]) {
                $option = [string]$number
                $options[$option] = $Definition.ACTIONS[$key].Name
                $colors[$option] = $Definition.ACTIONS[$key].Color
                $actionMap[$option] = $key
                $number++
            }
        }
        else {
            foreach ($key in $actionKeys) {
                $options[$key] = $Definition.ACTIONS[$key].Name
                $colors[$key] = $Definition.ACTIONS[$key].Color
                $actionMap[$key] = $key
            }
        }
        if ($null -eq $currentGroup) {
            $options['H'] = 'View configuration help'
            $colors['H'] = 'Cyan'
            $options['0'] = $Definition.ACTIONS['0'].Name
        }
        else {
            $options['0'] = 'Return to group selection'
        }
        $colors['0'] = $Definition.ACTIONS['0'].Color
        $status = [ordered]@{}
        try {
            $statusCommand = $Definition.STATUS_FN_CONFIG.Command
            $arguments = Resolve-ToolArguments `
                -Arguments $Definition.STATUS_FN_CONFIG.Args `
                -Config $Config
            $status = & $statusCommand @arguments
            if ($status -isnot [System.Collections.IDictionary]) {
                throw 'Status command must return a dictionary.'
            }
        }
        catch {
            $status = [ordered]@{
                'Status error' = $_.Exception.Message
                'Backup folder' = $Config.BackupPath
            }
        }
        Show-Menu `
            -Title $title `
            -Width $Config.MenuWidth `
            -Options $options `
            -Colors $colors `
            -Status $status
        $choice = ([string](Read-Host $SelectionPrompt)).Trim()
        if ($choice -eq '0') {
            if ($null -ne $currentGroup) {
                $currentGroup = $null
                continue
            }
            return
        }
        if ($groupMap.ContainsKey($choice)) {
            $currentGroup = $groupMap[$choice]
            continue
        }
        try {
            if ($choice -eq 'H' -and $null -eq $currentGroup) {
                Show-ToolConfigDoc `
                    -Root $Root `
                    -Definition $Definition
            }
            elseif ($actionMap.ContainsKey($choice)) {
                $action = $Definition.ACTIONS[$actionMap[$choice]]
                if ($action.Confirm -and -not (Confirm-Operation -Message $action.Confirm -Prompt $Config.ConfirmPrompt -Response $Config.ConfirmResponse)) {
                    continue
                }
                $steps = @(Resolve-PipelineSteps `
                    -Definition $Definition `
                    -State $action.ExecuteState)
                Invoke-ToolPipeline `
                    -Steps $steps `
                    -Config $Config
            }
            else {
                Write-Host 'Invalid selection.' -ForegroundColor Yellow
                Start-Sleep -Seconds $ErrorDelay
                continue
            }
        }
        catch {
            Write-Host "`nOPERATION FAILED" -ForegroundColor Red
            Write-Host $_.Exception.Message -ForegroundColor Red
        }
        [void](Read-Host $ReturnPrompt)
    }
}


# ==================================================
# MODULE EXPORTS
# ==================================================

Export-ModuleMember -Function @(
    'Get-ToolDefinitions'
    'Read-ToolConfig'
    'Show-ToolConfigDoc'
    'Resolve-ToolArguments'
    'Resolve-PipelineSteps'
    'Test-ToolDefinition'
    'Invoke-ToolPipeline'
    'Invoke-ToolMenu'
)