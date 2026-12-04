#requires -Version 5.1

$DEFAULT_SERVICE_TIMEOUT  = 30


function Get-ServiceStatus {
    param(
        [string]$Name
    )
    return (Get-Service -Name $Name -ErrorAction Stop).Status.ToString()
}


function Get-ServiceStartupStatus {
    param(
        [string]$Name
    )
    $service = Get-Service -Name $Name -ErrorAction Stop
    return $service.StartType.ToString()
}


function Assert-ServiceStatus {
    param(
        [string]$Name,
        [string]$Status
    )
    if ((Get-ServiceStatus -Name $Name) -ne $Status) {
        throw "Service $Name is not $Status."
    }
}


function Stop-SystemService {
    param(
        [string]$Name,
        [int]$Timeout = $DEFAULT_SERVICE_TIMEOUT
    )
    $service = Get-Service -Name $Name -ErrorAction Stop
    if ($service.Status -ne "Stopped") {
        Stop-Service -Name $Name -ErrorAction Stop
        $service.WaitForStatus(
            [ServiceProcess.ServiceControllerStatus]::Stopped,
            [TimeSpan]::FromSeconds($Timeout)
        )
    }
    Assert-ServiceStatus -Name $Name -Status "Stopped"
}


function Start-SystemService {
    param(
        [string]$Name,
        [int]$Timeout = $DEFAULT_SERVICE_TIMEOUT
    )
    $service = Get-Service -Name $Name -ErrorAction Stop
    if ($service.Status -ne "Running") {
        if ($service.StartType -eq "Disabled") {
            throw "Service startup is disabled: $Name"
        }
        Start-Service -Name $Name -ErrorAction Stop
        $service.WaitForStatus(
            [ServiceProcess.ServiceControllerStatus]::Running,
            [TimeSpan]::FromSeconds($Timeout)
        )
    }
    Assert-ServiceStatus -Name $Name -Status "Running"
}


function Restart-SystemService {
    param(
        [string]$Name,
        [int]$Timeout = $DEFAULT_SERVICE_TIMEOUT
    )
    Assert-ServiceStatus -Name $Name -Status "Running"
    if ((Get-ServiceStartupStatus -Name $Name) -eq "Disabled") {
        throw "Cannot restart a disabled service: $Name"
    }
    try {
        Stop-SystemService -Name $Name -Timeout $Timeout
    }
    finally {
        Start-SystemService -Name $Name -Timeout $Timeout
    }
}


function Get-ServiceConfiguration {
    param(
        [string]$Name,
        [string]$RegistryPath,
        [string]$ComputerName,
        [bool]$RequireStable = $true
    )
    $status = Get-ServiceStatus -Name $Name
    $registry = Get-ItemProperty -LiteralPath $RegistryPath -ErrorAction Stop
    if ($RequireStable -and $status -notin @("Running", "Stopped")) {
        throw "Service is not in a stable state: $Name"
    }
    if ($registry.Start -notin @(2, 3, 4)) {
        throw "Unsupported service startup type: $Name"
    }
    return [PSCustomObject]@{
        Computer    = $ComputerName
        ServiceName = $Name
        Start       = [int]$registry.Start
        Delayed     = [int]$registry.DelayedAutoStart
        Running     = ($status -eq "Running")
        Status      = $status
    }
}


function Get-ServiceStartupMode {
    param(
        [int]$Start,
        [int]$Delayed
    )
    switch ($Start) {
        2 {
            if ($Delayed -eq 1) {
                return "delayed-auto"
            }
            return "auto"
        }
        3 {
            return "demand"
        }
        4 {
            return "disabled"
        }
        default {
            throw "Unsupported service startup mode: $Start"
        }
    }
}


function Test-ServiceConfiguration {
    param(
        [object]$Configuration,
        [string]$Name,
        [string]$ComputerName
    )
    if ($null -eq $Configuration) {
        return $false
    }
    if ($Configuration.Computer -ne $ComputerName) {
        return $false
    }
    if ($Configuration.ServiceName -ne $Name) {
        return $false
    }
    if ($Configuration.Start -notin @(2, 3, 4)) {
        return $false
    }
    if ($Configuration.Delayed -notin @(0, 1)) {
        return $false
    }
    if ($Configuration.Running -isnot [bool]) {
        return $false
    }
    return $true
}


function Compare-ServiceConfigurations {
    param(
        [object]$Expected,
        [object]$Actual
    )
    if ($null -eq $Expected -or $null -eq $Actual) {
        return $false
    }
    return (
        $Expected.Computer -eq $Actual.Computer -and
        $Expected.ServiceName -eq $Actual.ServiceName -and
        $Expected.Start -eq $Actual.Start -and
        $Expected.Running -eq $Actual.Running -and
        ($Expected.Start -ne 2 -or $Expected.Delayed -eq $Actual.Delayed)
    )
}


function Set-ServiceStartupMode {
    param(
        [string]$Name,
        [string]$ServiceControlPath,
        [ValidateSet("auto", "delayed-auto", "demand", "disabled")]
        [string]$Mode
    )
    $output = & $ServiceControlPath config $Name "start=" $Mode
    if ($LASTEXITCODE -ne 0) {
        throw ("Unable to configure service {0}: {1}" -f $Name, ($output -join " "))
    }
}


function Restore-ServiceConfiguration {
    param(
        [object]$Configuration,
        [string]$Name,
        [string]$RegistryPath,
        [string]$ComputerName,
        [string]$ServiceControlPath,
        [int]$Timeout = $DEFAULT_SERVICE_TIMEOUT
    )
    if (-not (Test-ServiceConfiguration -Configuration $Configuration -Name $Name -ComputerName $ComputerName)) {
        throw "Invalid saved service configuration."
    }
    $current = Get-ServiceConfiguration -Name $Name -RegistryPath $RegistryPath -ComputerName $ComputerName
    if (Compare-ServiceConfigurations -Expected $Configuration -Actual $current) {
        return
    }
    $mode = Get-ServiceStartupMode -Start $Configuration.Start -Delayed $Configuration.Delayed
    if (-not $Configuration.Running -and $current.Running) {
        Stop-SystemService -Name $Name -Timeout $Timeout
    }
    if ($Configuration.Running -and $mode -eq "disabled") {
        if ((Get-ServiceStatus -Name $Name) -ne "Running") {
            Set-ServiceStartupMode -Name $Name -ServiceControlPath $ServiceControlPath -Mode "demand"
            try {
                Start-SystemService -Name $Name -Timeout $Timeout
            }
            finally {
                Set-ServiceStartupMode -Name $Name -ServiceControlPath $ServiceControlPath -Mode $mode
            }
        }
        else {
            Set-ServiceStartupMode -Name $Name -ServiceControlPath $ServiceControlPath -Mode $mode
        }
    }
    else {
        Set-ServiceStartupMode -Name $Name -ServiceControlPath $ServiceControlPath -Mode $mode
        if ($Configuration.Running) {
            Start-SystemService -Name $Name -Timeout $Timeout
        }
    }
    $actual = Get-ServiceConfiguration -Name $Name -RegistryPath $RegistryPath -ComputerName $ComputerName
    if (-not (Compare-ServiceConfigurations -Expected $Configuration -Actual $actual)) {
        throw "Service configuration verification failed: $Name"
    }
}


Export-ModuleMember -Function @(
    "Get-ServiceStatus",
    "Get-ServiceStartupStatus",
    "Assert-ServiceStatus",
    "Stop-SystemService",
    "Start-SystemService",
    "Restart-SystemService",
    "Get-ServiceConfiguration",
    "Get-ServiceStartupMode",
    "Test-ServiceConfiguration",
    "Compare-ServiceConfigurations",
    "Set-ServiceStartupMode",
    "Restore-ServiceConfiguration"
)
