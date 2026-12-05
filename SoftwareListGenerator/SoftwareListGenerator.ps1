#requires -Version 5.1

# ==================================================
# APPLICATION CONSTANTS
# ==================================================

$ROOT = $PSScriptRoot
$CONFIG_PATH = Join-Path $ROOT 'config/SoftwareListConfig.json'

$MODULES = @(
    'modules/CatalogueUtils.psm1'
    'modules/SoftwareListUtils.psm1'
    'modules/GuiUtils.psm1'
)

$ASSEMBLIES = @(
    'System.Windows.Forms'
    'System.Drawing'
)

$LABELS = @{
    'Search' = 'Search applications:'
    'Catalogue' = 'Available applications'
    'Selected' = 'Selected applications'
    'SelectedOnly' = 'Selected only'
    'ApplicationName' = 'Application Name'
    'PackageId' = 'WinGet Package ID'
    'Version' = 'Version'
}

$BUTTONS = @{
    'Refresh' = 'Refresh Catalogue'
    'ClearSearch' = 'Clear Search'
    'Load' = 'Load List'
    'Save' = 'Save List'
    'Remove' = 'Remove Selected'
    'ClearAll' = 'Clear All'
    'Exit' = 'Exit'
}

$MESSAGES = @{
    'Ready' = 'Ready'
    'Loading' = 'Loading application catalogue...'
    'Refreshing' = 'Refreshing application catalogue...'
    'CatalogueLoaded' = 'Application catalogue loaded.'
    'CatalogueError' = 'Unable to load application catalogue.'
    'ListLoaded' = 'Software list loaded.'
    'ListSaved' = 'Software list saved.'
    'LoadError' = 'Unable to load software list.'
    'SaveError' = 'Unable to save software list.'
    'ClearAll' = 'Clear all selected applications?'
    'EmptyList' = 'No applications selected. Save an empty software list?'
    'UnsavedChanges' = 'Discard unsaved changes?'
}

$FILE_FILTER = 'Text files (*.txt)|*.txt'
$FILE_EXTENSION = 'txt'


# ==================================================
# CONFIGURATION
# ==================================================

function Read-ApplicationConfig {
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )
    $config = Get-Content -LiteralPath $Path -Raw -Encoding UTF8 -ErrorAction Stop |
        ConvertFrom-Json -ErrorAction Stop
    foreach ($section in @(
        'catalogue'
        'software_list'
        'window'
        'fonts'
        'colours'
        'layout'
        'search'
    )) {
        if ($null -eq $config.$section) {
            throw "Missing configuration section: $section"
        }
    }
    return $config
}


function Test-ApplicationConfig {
    param(
        [Parameter(Mandatory)]
        [PSCustomObject]$Config
    )
    if ($Config.window.width -lt $Config.window.minimum_width -or
        $Config.window.height -lt $Config.window.minimum_height -or
        $Config.window.minimum_width -le 0 -or
        $Config.window.minimum_height -le 0) {
        throw 'Invalid window dimensions.'
    }
    if ($Config.fonts.normal_size -le 0 -or
        $Config.fonts.heading_size -le 0 -or
        [string]::IsNullOrWhiteSpace($Config.fonts.family)) {
        throw 'Invalid font configuration.'
    }
    if ($Config.layout.padding -lt 0 -or $Config.layout.spacing -lt 0) {
        throw 'Invalid layout spacing.'
    }
    $percentages = @{
        'Window rows' = @(
            $Config.layout.search_height_percent
            $Config.layout.content_height_percent
            $Config.layout.actions_height_percent
            $Config.layout.status_height_percent
        )
        'Content columns' = @(
            $Config.layout.catalogue_width_percent
            $Config.layout.selected_width_percent
        )
        'Catalogue columns' = @(
            $Config.layout.columns.name_width_percent
            $Config.layout.columns.id_width_percent
            $Config.layout.columns.version_width_percent
        )
    }
    foreach ($name in $percentages.Keys) {
        $values = $percentages[$name]
        foreach ($value in $values) {
            if ($null -eq $value -or $value -le 0 -or $value -gt 100) {
                throw "Invalid layout percentage: $name"
            }
        }
        $total = ($values | Measure-Object -Sum).Sum
        if ($total -ne 100) {
            throw "$name must total 100 percent."
        }
    }
    if ($Config.catalogue.timeout -lt 1 -or $Config.catalogue.timeout -gt 600) {
        throw 'Invalid catalogue timeout.'
    }
    if ($Config.search.delay_ms -lt 1) {
        throw 'Invalid search delay.'
    }
    $uri = $null
    if (-not [System.Uri]::TryCreate(
        [string]$Config.catalogue.url,
        [System.UriKind]::Absolute,
        [ref]$uri
    ) -or $uri.Scheme -ne 'https') {
        throw 'Catalogue URL must be a valid HTTPS URL.'
    }
    foreach ($filename in @(
        $Config.catalogue.cache_file
        $Config.software_list.filename
    )) {
        if ([string]::IsNullOrWhiteSpace($filename) -or
            $filename -in @('.', '..') -or
            $filename.IndexOfAny([System.IO.Path]::GetInvalidFileNameChars()) -ge 0) {
            throw "Invalid filename: $filename"
        }
    }
    foreach ($property in $Config.colours.PSObject.Properties) {
        if ($property.Value -notmatch '^#[0-9A-Fa-f]{6}$') {
            throw "Invalid colour: $($property.Name)"
        }
    }
}


function Resolve-ApplicationPath {
    param(
        [Parameter(Mandatory)]
        [string]$Path,
        [Parameter(Mandatory)]
        [string]$Root
    )
    $expandedPath = [Environment]::ExpandEnvironmentVariables($Path)
    if ($expandedPath -match '%[^%]+%') {
        throw "Unresolved environment variable: $Path"
    }
    if (-not [System.IO.Path]::IsPathRooted($expandedPath)) {
        $expandedPath = Join-Path $Root $expandedPath
    }
    return [System.IO.Path]::GetFullPath($expandedPath)
}


# ==================================================
# CATALOGUE OPERATIONS
# ==================================================

function Update-ApplicationCatalogue {
    param(
        [hashtable]$Context,
        [switch]$Refresh
    )
    $gui = $Context.Gui
    $config = $Context.Config
    $gui.Form.UseWaitCursor = $true
    $gui.Form.Enabled = $false
    $temporaryFile = $null
    try {
        $message = if ($Refresh) {
            $Context.Messages.Refreshing
        }
        else {
            $Context.Messages.Loading
        }
        Set-GuiStatus `
            -Label $gui.StatusLabel `
            -Message $message `
            -Colour $gui.Colours.foreground
        $cache = Get-CatalogueCacheStatus -Path $Context.CacheFile
        $applications = @()
        $loaded = $false
        if (-not $Refresh -and $cache.Exists) {
            try {
                $applications = @(Read-Catalogue -Path $Context.CacheFile)
                $loaded = $true
            }
            catch {
                $loaded = $false
            }
        }
        if (-not $loaded) {
            $temporaryFile = [System.IO.Path]::GetTempFileName()
            Download-Catalogue `
                -Url $config.catalogue.url `
                -Destination $temporaryFile `
                -Timeout $config.catalogue.timeout
            $applications = @(Read-Catalogue -Path $temporaryFile)
            Save-CatalogueCache `
                -Source $temporaryFile `
                -Destination $Context.CacheFile
        }
        $Context.Catalogue = $applications
        Update-CatalogueDisplay -Context $Context
        Set-GuiStatus `
            -Label $gui.StatusLabel `
            -Message "$($Context.Messages.CatalogueLoaded) $($applications.Count) applications." `
            -Colour $gui.Colours.success
    }
    catch {
        Set-GuiStatus `
            -Label $gui.StatusLabel `
            -Message $Context.Messages.CatalogueError `
            -Colour $gui.Colours.error
        Show-GuiMessage `
            -Owner $gui.Form `
            -Title $Context.Title `
            -Message $_.Exception.Message `
            -Icon Error
    }
    finally {
        if ($temporaryFile -and [System.IO.File]::Exists($temporaryFile)) {
            [System.IO.File]::Delete($temporaryFile)
        }
        $gui.Form.Enabled = $true
        $gui.Form.UseWaitCursor = $false
    }
}


# ==================================================
# DISPLAY ORCHESTRATION
# ==================================================

function Update-CatalogueDisplay {
    param(
        [hashtable]$Context
    )
    $gui = $Context.Gui
    $applications = @(Find-CatalogueApplications `
        -Applications $Context.Catalogue `
        -Query $gui.SearchBox.Text `
        -SelectedApplications @($Context.SelectedApplications.Keys) `
        -SelectedOnly $gui.SelectedOnly.Checked)
    $Context.UpdatingDisplay = $true
    try {
        Show-GuiCatalogue `
            -List $gui.ApplicationList `
            -Applications $applications `
            -SelectedApplications @($Context.SelectedApplications.Keys)
        $gui.CatalogueLabel.Text = "$($Context.Labels.Catalogue): $($applications.Count) of $($Context.Catalogue.Count)"
    }
    finally {
        $Context.UpdatingDisplay = $false
    }
}


function Update-SelectionDisplay {
    param(
        [hashtable]$Context
    )
    $gui = $Context.Gui
    Show-GuiSelectedApplications `
        -List $gui.SelectedList `
        -Applications @($Context.SelectedApplications.Keys)
    $gui.SelectedLabel.Text = "$($Context.Labels.Selected): $($Context.SelectedApplications.Count)"
}


function Update-ApplicationColumns {
    param(
        [hashtable]$Context
    )
    $columns = $Context.Config.layout.columns
    Set-GuiColumnWidths `
        -List $Context.Gui.ApplicationList `
        -Percentages @(
            $columns.name_width_percent
            $columns.id_width_percent
            $columns.version_width_percent
        )
}


# ==================================================
# SELECTION OPERATIONS
# ==================================================

function Test-UnsavedChanges {
    param(
        [hashtable]$Context
    )
    $current = @($Context.SelectedApplications.Keys | Sort-Object) -join "`n"
    return ($current -cne $Context.SavedSelection)
}


function Confirm-DiscardChanges {
    param(
        [hashtable]$Context
    )
    if (-not (Test-UnsavedChanges -Context $Context)) {
        return $true
    }
    return Confirm-GuiOperation `
        -Owner $Context.Gui.Form `
        -Title $Context.Title `
        -Message $Context.Messages.UnsavedChanges
}


# ==================================================
# SOFTWARE LIST OPERATIONS
# ==================================================

function Import-ApplicationList {
    param(
        [hashtable]$Context,
        [string]$Path
    )
    $gui = $Context.Gui
    try {
        $lines = @(Read-SoftwareList -Path $Path)
        $applications = @(ConvertTo-SoftwareList -Applications $lines)
        $Context.SelectedApplications.Clear()
        foreach ($application in $applications) {
            $Context.SelectedApplications[$application] = $true
        }
        $Context.SoftwareListPath = $Path
        $Context.SavedSelection = @($applications | Sort-Object) -join "`n"
        Update-SelectionDisplay -Context $Context
        Update-CatalogueDisplay -Context $Context
        Set-GuiStatus `
            -Label $gui.StatusLabel `
            -Message "$($Context.Messages.ListLoaded) $($applications.Count) applications." `
            -Colour $gui.Colours.success
    }
    catch {
        Set-GuiStatus `
            -Label $gui.StatusLabel `
            -Message $Context.Messages.LoadError `
            -Colour $gui.Colours.error
        Show-GuiMessage `
            -Owner $gui.Form `
            -Title $Context.Title `
            -Message $_.Exception.Message `
            -Icon Error
    }
}


function Export-ApplicationList {
    param(
        [hashtable]$Context,
        [string]$Path
    )
    $gui = $Context.Gui
    try {
        $applications = @(ConvertTo-SoftwareList `
            -Applications @($Context.SelectedApplications.Keys))
        $file = Save-SoftwareList `
            -Path $Path `
            -Applications $applications
        $Context.SoftwareListPath = $file.FullName
        $Context.SavedSelection = @($applications | Sort-Object) -join "`n"
        Set-GuiStatus `
            -Label $gui.StatusLabel `
            -Message "$($Context.Messages.ListSaved) $($file.FullName)" `
            -Colour $gui.Colours.success
        Show-GuiMessage `
            -Owner $gui.Form `
            -Title $Context.Title `
            -Message "Saved $($applications.Count) applications.`n`n$($file.FullName)" `
            -Icon Information
    }
    catch {
        Set-GuiStatus `
            -Label $gui.StatusLabel `
            -Message $Context.Messages.SaveError `
            -Colour $gui.Colours.error
        Show-GuiMessage `
            -Owner $gui.Form `
            -Title $Context.Title `
            -Message $_.Exception.Message `
            -Icon Error
    }
}


# ==================================================
# EVENT REGISTRATION
# ==================================================

function Register-ApplicationEvents {
    param(
        [hashtable]$Context
    )
    $gui = $Context.Gui
    $gui.Form.Tag = $Context
    $Context.SearchTimer.Tag = $Context
    $gui.Form.Add_Shown({
        param($sender, $eventArgs)
        $context = $sender.Tag
        if (Test-Path -LiteralPath $context.SoftwareListPath -PathType Leaf) {
            Import-ApplicationList `
                -Context $context `
                -Path $context.SoftwareListPath
        }
        Update-ApplicationCatalogue -Context $context
        Update-ApplicationColumns -Context $context
        $context.Gui.SearchBox.Focus() | Out-Null
    })
    $gui.ApplicationList.Add_Resize({
        param($sender, $eventArgs)
        $context = $sender.FindForm().Tag
        if ($context) {
            Update-ApplicationColumns -Context $context
        }
    })
    $gui.SearchBox.Add_TextChanged({
        param($sender, $eventArgs)
        $context = $sender.FindForm().Tag
        $context.SearchTimer.Stop()
        $context.SearchTimer.Start()
    })
    $Context.SearchTimer.Add_Tick({
        param($sender, $eventArgs)
        $sender.Stop()
        Update-CatalogueDisplay -Context $sender.Tag
    })
    $gui.ClearSearchButton.Add_Click({
        param($sender, $eventArgs)
        $context = $sender.FindForm().Tag
        $context.Gui.SearchBox.Clear()
        $context.Gui.SearchBox.Focus() | Out-Null
    })
    $gui.SelectedOnly.Add_CheckedChanged({
        param($sender, $eventArgs)
        $context = $sender.FindForm().Tag
        Update-CatalogueDisplay -Context $context
    })
    $gui.RefreshButton.Add_Click({
        param($sender, $eventArgs)
        $context = $sender.FindForm().Tag
        Update-ApplicationCatalogue -Context $context -Refresh
    })
    $gui.ApplicationList.Add_ItemChecked({
        param($sender, $eventArgs)
        $context = $sender.FindForm().Tag
        if ($context.UpdatingDisplay) {
            return
        }
        $packageId = [string]$eventArgs.Item.Tag
        if ([string]::IsNullOrWhiteSpace($packageId)) {
            return
        }
        if ($eventArgs.Item.Checked) {
            $context.SelectedApplications[$packageId] = $true
        }
        else {
            $context.SelectedApplications.Remove($packageId)
        }
        Update-SelectionDisplay -Context $context
        if ($context.Gui.SelectedOnly.Checked) {
            $context.SearchTimer.Stop()
            $context.SearchTimer.Start()
        }
    })
    $gui.RemoveButton.Add_Click({
        param($sender, $eventArgs)
        $context = $sender.FindForm().Tag
        $applications = @($context.Gui.SelectedList.SelectedItems)
        foreach ($application in $applications) {
            $context.SelectedApplications.Remove([string]$application)
        }
        Update-SelectionDisplay -Context $context
        Update-CatalogueDisplay -Context $context
    })
    $gui.ClearAllButton.Add_Click({
        param($sender, $eventArgs)
        $context = $sender.FindForm().Tag
        if ($context.SelectedApplications.Count -eq 0) {
            return
        }
        $confirmed = Confirm-GuiOperation `
            -Owner $context.Gui.Form `
            -Title $context.Title `
            -Message $context.Messages.ClearAll
        if ($confirmed) {
            $context.SelectedApplications.Clear()
            Update-SelectionDisplay -Context $context
            Update-CatalogueDisplay -Context $context
        }
    })
    $gui.LoadButton.Add_Click({
        param($sender, $eventArgs)
        $context = $sender.FindForm().Tag
        if (-not (Confirm-DiscardChanges -Context $context)) {
            return
        }
        $path = Show-GuiOpenFileDialog `
            -Owner $context.Gui.Form `
            -Title $context.Buttons.Load `
            -Directory (Split-Path -Parent $context.SoftwareListPath) `
            -Filename (Split-Path -Leaf $context.SoftwareListPath) `
            -Filter $context.FileFilter
        if ($path) {
            Import-ApplicationList -Context $context -Path $path
        }
    })
    $gui.SaveButton.Add_Click({
        param($sender, $eventArgs)
        $context = $sender.FindForm().Tag
        if ($context.SelectedApplications.Count -eq 0) {
            $confirmed = Confirm-GuiOperation `
                -Owner $context.Gui.Form `
                -Title $context.Title `
                -Message $context.Messages.EmptyList
            if (-not $confirmed) {
                return
            }
        }
        $path = Show-GuiSaveFileDialog `
            -Owner $context.Gui.Form `
            -Title $context.Buttons.Save `
            -Directory (Split-Path -Parent $context.SoftwareListPath) `
            -Filename (Split-Path -Leaf $context.SoftwareListPath) `
            -Filter $context.FileFilter `
            -Extension $context.FileExtension
        if ($path) {
            Export-ApplicationList -Context $context -Path $path
        }
    })
    $gui.ExitButton.Add_Click({
        param($sender, $eventArgs)
        $sender.FindForm().Close()
    })
    $gui.Form.Add_FormClosing({
        param($sender, $eventArgs)
        $context = $sender.Tag
        if (-not (Confirm-DiscardChanges -Context $context)) {
            $eventArgs.Cancel = $true
            return
        }
        $context.SearchTimer.Stop()
    })
}


# ==================================================
# MAIN
# ==================================================

function Main {
    $ErrorActionPreference = 'Stop'
    $gui = $null
    $timer = $null
    try {
        foreach ($assembly in $ASSEMBLIES) {
            Add-Type -AssemblyName $assembly
        }
        [System.Windows.Forms.Application]::EnableVisualStyles()
        foreach ($module in $MODULES) {
            Import-Module `
                -Name (Join-Path $ROOT $module) `
                -DisableNameChecking `
                -ErrorAction Stop
        }
        $config = Read-ApplicationConfig -Path $CONFIG_PATH
        Test-ApplicationConfig -Config $config
        $cacheDirectory = Resolve-ApplicationPath `
            -Path $config.catalogue.cache_location `
            -Root $ROOT
        $softwareListDirectory = Resolve-ApplicationPath `
            -Path $config.software_list.location `
            -Root $ROOT
        $gui = New-SoftwareListWindow `
            -Config $config `
            -Labels $LABELS `
            -Buttons $BUTTONS
        $timer = New-Object System.Windows.Forms.Timer
        $timer.Interval = [int]$config.search.delay_ms
        $context = @{
            Config = $config
            Gui = $gui
            Title = $config.window.title
            Labels = $LABELS
            Buttons = $BUTTONS
            Messages = $MESSAGES
            FileFilter = $FILE_FILTER
            FileExtension = $FILE_EXTENSION
            CacheFile = Join-Path $cacheDirectory $config.catalogue.cache_file
            SoftwareListPath = Join-Path $softwareListDirectory $config.software_list.filename
            Catalogue = @()
            SelectedApplications = @{}
            SavedSelection = ''
            UpdatingDisplay = $false
            SearchTimer = $timer
        }
        Register-ApplicationEvents -Context $context
        Set-GuiStatus `
            -Label $gui.StatusLabel `
            -Message $MESSAGES.Ready `
            -Colour $gui.Colours.foreground
        [void]$gui.Form.ShowDialog()
    }
    catch {
        $message = $_.Exception.Message
        if ('System.Windows.Forms.MessageBox' -as [type]) {
            [void][System.Windows.Forms.MessageBox]::Show(
                $message,
                'Application Error',
                'OK',
                'Error'
            )
        }
        else {
            Write-Error $message
        }
    }
    finally {
        if ($timer) {
            $timer.Stop()
            $timer.Tag = $null
            $timer.Dispose()
        }
        if ($gui) {
            $gui.Form.Tag = $null
            $gui.Form.Dispose()
            foreach ($font in $gui.Fonts.Values) {
                $font.Dispose()
            }
        }
    }
}


# ==================================================
# EXECUTION
# ==================================================

Main