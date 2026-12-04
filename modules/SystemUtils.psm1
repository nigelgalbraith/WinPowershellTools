#requires -Version 5.1

$DEFAULT_ADMIN_ROLE       = [Security.Principal.WindowsBuiltInRole]::Administrator


function Test-Administrator {
    param(
        [Security.Principal.WindowsBuiltInRole]$Role = $DEFAULT_ADMIN_ROLE
    )
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    try {
        $principal = [Security.Principal.WindowsPrincipal]::new($identity)
        return $principal.IsInRole($Role)
    }
    finally {
        $identity.Dispose()
    }
}


function Get-WindowsBuild {
    param(
        [string]$VersionPath
    )
    $os = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop
    $version = Get-ItemProperty -LiteralPath $VersionPath -ErrorAction Stop
    return [PSCustomObject]@{
        ProductName    = $os.Caption
        Edition        = $version.EditionID
        DisplayVersion = $version.DisplayVersion
        BuildNumber    = $version.CurrentBuild
        UBR            = $version.UBR
        Architecture   = $os.OSArchitecture
    }
}


function Open-SystemSettings {
    param(
        [string]$URI
    )
    Start-Process -FilePath $URI -ErrorAction Stop
}


function Initialize-Assemblies {
    param(
        [string[]]$Assemblies
    )
    foreach ($assembly in $Assemblies) {
        Add-Type -AssemblyName $assembly -ErrorAction Stop
    }
}


Export-ModuleMember -Function @(
    "Test-Administrator",
    "Get-WindowsBuild",
    "Open-SystemSettings",
    "Initialize-Assemblies"
)
