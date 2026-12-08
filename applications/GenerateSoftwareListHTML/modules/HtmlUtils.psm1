#requires -Version 5.1

# ==================================================
# HTML APPLICATION EXTRACTION
# ==================================================

function Get-HtmlApplications {
    param(
        [Parameter(Mandatory)]
        [string]$Path,
        [Parameter(Mandatory)]
        [string]$Pattern
    )
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf -ErrorAction Stop)) {
        throw "HTML file does not exist: $Path"
    }
    if ([string]::IsNullOrWhiteSpace($Pattern)) {
        throw 'HTML extraction pattern has not been configured.'
    }
    $html = Get-Content -LiteralPath $Path -Raw -ErrorAction Stop
    $regex = [regex]::new(
        $Pattern,
        [System.Text.RegularExpressions.RegexOptions]::IgnoreCase,
        [TimeSpan]::FromSeconds(30)
    )
    if ('name' -notin $regex.GetGroupNames()) {
        throw 'HTML extraction pattern must contain a named capture group called name.'
    }
    $matches = $regex.Matches($html)
    $applications = foreach ($match in $matches) {
        $name = $match.Groups['name'].Value
        $name = [System.Net.WebUtility]::HtmlDecode($name)
        $name = $name.Trim()
        if (-not [string]::IsNullOrWhiteSpace($name)) {
            $name
        }
    }
    return $applications | Sort-Object -Unique
}


# ==================================================
# MODULE EXPORTS
# ==================================================

Export-ModuleMember -Function @(
    'Get-HtmlApplications'
)