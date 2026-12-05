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
    'Catalogue' = 'Available applications'
    'Selected' = 'Selected applications'
    'SelectedOnly' = 'Selected only'
    'ApplicationName' = 'Application Name'
    'PackageId' = 'WinGet Package ID'
    'Version' = 'Version'
}

$BUTTON_LABELS = @{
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
# CONFIGURATION READING
# ==================================================

function Read-ApplicationConfig {
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )
    return Get-Content -LiteralPath $Path -Raw -Encoding UTF8 -ErrorAction Stop |
        ConvertFrom-Json -ErrorAction Stop
}


# ==================================================
# CONFIGURATION VALIDATION
# ==================================================

function Test-ApplicationConfig {
    param(
        [Parameter(Mandatory)]
        [PSCustomObject]$Config
    )
    foreach ($section in @(
        'catalogue'
        'software_list'
        'window'
        'fonts'
        'colours'
        'layout'
        'search'
    )) {
        if ($null -eq $Config.$section) {
            throw "Missing configuration section: $section"
        }
    }
    if ($Config.window.minimum_width -le 0 -or
        $Config.window.minimum_height -le 0 -or
        $Config.window.width -lt $Config.window.minimum_width -or
        $Config.window.height -lt $Config.window.minimum_height) {
        throw 'Invalid window dimensions.'
    }
    if ([string]::IsNullOrWhiteSpace($Config.fonts.family) -or
        $Config.fonts.normal_size -le 0 -or
        $Config.fonts.heading_size -le 0) {
        throw 'Invalid font configuration.'
    }
    foreach ($name in @('padding', 'spacing', 'button_padding')) {
        $value = $Config.layout.$name
        if ($null -eq $value -or $value -lt 0) {
            throw "Invalid layout setting: $name"
        }
    }
    foreach ($name in @(
        'button_height'
        'heading_height'
        'search_height'
        'actions_height'
        'status_height'
    )) {
        $value = $Config.layout.$name
        if ($null -eq $value -or $value -le 0) {
            throw "Invalid layout setting: $name"
        }
    }
    $minimumToolbarHeight = $Config.layout.button_height +
        (2 * $Config.layout.spacing)
    if ($Config.layout.search_height -lt $minimumToolbarHeight -or
        $Config.layout.actions_height -lt $minimumToolbarHeight) {
        throw 'Toolbar height is insufficient for the configured buttons.'
    }
    $percentages = @{
        'Search columns' = @(
            $Config.layout.search_width_percent
            $Config.layout.search_actions_width_percent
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
        foreach ($value in $percentages[$name]) {
            if ($null -eq $value -or $value -le 0 -or $value -gt 100) {
                throw "Invalid layout percentage: $name"
            }
        }
        $total = ($percentages[$name] | Measure-Object -Sum).Sum
        if ([Math]::Abs($total - 100) -gt 0.0001) {
            throw "$name must total 100 percent."
        }
    }
    $fixedHeight = $Config.layout.search_height +
        $Config.layout.actions_height +
        $Config.layout.status_height +
        $Config.layout.heading_height +
        (2 * $Config.layout.padding)
    if ($Config.window.minimum_height -le $fixedHeight) {
        throw 'Minimum window height is insufficient for the configured layout.'
    }
    if ($Config.catalogue.timeout -lt 1 -or
        $Config.catalogue.timeout -gt 600) {
        throw 'Invalid catalogue timeout.'
    }
    if ($Config.search.delay_ms -lt 1) {
        throw 'Invalid search delay.'
    }
    $uri = $null
    if (-not [Uri]::TryCreate(
        [string]$Config.catalogue.url,
        [UriKind]::Absolute,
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
            $filename.IndexOfAny([IO.Path]::GetInvalidFileNameChars()) -ge 0) {
            throw "Invalid filename: $filename"
        }
    }
    foreach ($name in @(
        'background'
        'foreground'
        'list_background'
        'list_foreground'
        'button_background'
        'button_foreground'
        'success'
        'warning'
        'error'
    )) {
        if ($Config.colours.$name -notmatch '^#[0-9A-Fa-f]{6}$') {
            throw "Invalid colour: $name"
        }
    }
    return $true
}


# ==================================================
# PATH RESOLUTION
# ==================================================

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
    if (-not [IO.Path]::IsPathRooted($expandedPath)) {
        $expandedPath = Join-Path $Root $expandedPath
    }
    return [IO.Path]::GetFullPath($expandedPath)
}


# ==================================================
# UNSAVED CHANGES
# ==================================================

function Test-UnsavedChanges {
    param(
        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [string[]]$Applications,
        [Parameter(Mandatory)]
        [AllowEmptyString()]
        [string]$SavedSelection
    )
    $current = @($Applications | Sort-Object) -join "`n"
    return ($current -cne $SavedSelection)
}


# ==================================================
# MAIN
# ==================================================

function Main {
    $ErrorActionPreference = 'Stop'
    $form = $null
    $fonts = $null
    $timer = $null
    try {
        # APPLICATION INITIALISATION
        foreach ($assembly in $ASSEMBLIES) {
            Add-Type -AssemblyName $assembly
        }
        [Windows.Forms.Application]::EnableVisualStyles()
        foreach ($module in $MODULES) {
            Import-Module `
                -Name (Join-Path $ROOT $module) `
                -DisableNameChecking `
                -ErrorAction Stop
        }
        # CONFIGURATION
        $config = Read-ApplicationConfig -Path $CONFIG_PATH
        $valid = Test-ApplicationConfig -Config $config
        if (-not $valid) {
            throw 'Invalid application configuration.'
        }
        # APPLICATION PATHS
        $cacheDirectory = Resolve-ApplicationPath `
            -Path $config.catalogue.cache_location `
            -Root $ROOT
        $softwareListDirectory = Resolve-ApplicationPath `
            -Path $config.software_list.location `
            -Root $ROOT
        $cacheFile = Join-Path $cacheDirectory $config.catalogue.cache_file
        $softwareListPath = Join-Path $softwareListDirectory $config.software_list.filename
        # GUI CONFIGURATION
        $fonts = New-GuiFonts -Settings $config.fonts
        $colours = ConvertTo-GuiColours -Settings $config.colours
        $spacing = [int]$config.layout.spacing
        $padding = [int]$config.layout.padding
        # WINDOW CREATION
        $form = New-GuiForm `
            -Settings $config.window `
            -Font $fonts.Normal `
            -Background $colours.background `
            -Foreground $colours.foreground
        $form.SuspendLayout()
        # MAIN LAYOUT
        $mainLayout = New-GuiLayout `
            -Rows @(
                @{ Type = 'Absolute'; Height = $config.layout.search_height }
                @{ Type = 'Percent'; Height = 100 }
                @{ Type = 'Absolute'; Height = $config.layout.actions_height }
                @{ Type = 'Absolute'; Height = $config.layout.status_height }
            ) `
            -ColumnPercentages @(100) `
            -Padding $padding
        # SEARCH LAYOUT
        $searchLayout = New-GuiLayout `
            -Rows @(
                @{ Type = 'Percent'; Height = 100 }
            ) `
            -ColumnPercentages @(
                $config.layout.search_width_percent
                $config.layout.search_actions_width_percent
            )
        $searchActions = New-GuiFlowPanel
        $searchBox = New-GuiTextBox `
            -Font $fonts.Normal `
            -Background $colours.list_background `
            -Foreground $colours.list_foreground `
            -Spacing $spacing
        $selectedOnly = New-GuiCheckBox `
            -Text $LABELS.SelectedOnly `
            -Font $fonts.Normal `
            -Foreground $colours.foreground `
            -Height $config.layout.button_height `
            -Spacing $spacing
        # BUTTON CREATION
        $buttonControls = @{}
        foreach ($name in $BUTTON_LABELS.Keys) {
            $button = New-GuiButton `
                -Text $BUTTON_LABELS[$name] `
                -Font $fonts.Normal `
                -Background $colours.button_background `
                -Foreground $colours.button_foreground `
                -Height $config.layout.button_height `
                -Padding $config.layout.button_padding `
                -Spacing $spacing
            $button.Name = $name
            $buttonControls[$name] = $button
        }
        # SEARCH CONTROLS
        $searchActions.Controls.Add($buttonControls.Refresh)
        $searchActions.Controls.Add($buttonControls.ClearSearch)
        $searchActions.Controls.Add($selectedOnly)
        $searchLayout.Controls.Add($searchBox, 0, 0)
        $searchLayout.Controls.Add($searchActions, 1, 0)
        # CONTENT LAYOUT
        $contentLayout = New-GuiLayout `
            -Rows @(
                @{ Type = 'Percent'; Height = 100 }
            ) `
            -ColumnPercentages @(
                $config.layout.catalogue_width_percent
                $config.layout.selected_width_percent
            )
        # CATALOGUE LAYOUT
        $catalogueLayout = New-GuiLayout `
            -Rows @(
                @{ Type = 'Absolute'; Height = $config.layout.heading_height }
                @{ Type = 'Percent'; Height = 100 }
            ) `
            -ColumnPercentages @(100)
        $catalogueLabel = New-GuiLabel `
            -Text $LABELS.Catalogue `
            -Font $fonts.Heading `
            -Foreground $colours.foreground `
            -Spacing $spacing
        $applicationList = New-GuiCatalogueList `
            -Font $fonts.Normal `
            -Background $colours.list_background `
            -Foreground $colours.list_foreground `
            -Columns @(
                $LABELS.ApplicationName
                $LABELS.PackageId
                $LABELS.Version
            ) `
            -Spacing $spacing
        $catalogueLayout.Controls.Add($catalogueLabel, 0, 0)
        $catalogueLayout.Controls.Add($applicationList, 0, 1)
        # SELECTED APPLICATIONS LAYOUT
        $selectedLayout = New-GuiLayout `
            -Rows @(
                @{ Type = 'Absolute'; Height = $config.layout.heading_height }
                @{ Type = 'Percent'; Height = 100 }
            ) `
            -ColumnPercentages @(100)
        $selectedLabel = New-GuiLabel `
            -Text $LABELS.Selected `
            -Font $fonts.Heading `
            -Foreground $colours.foreground `
            -Spacing $spacing
        $selectedList = New-GuiSelectedList `
            -Font $fonts.Normal `
            -Background $colours.list_background `
            -Foreground $colours.list_foreground `
            -Spacing $spacing
        $selectedLayout.Controls.Add($selectedLabel, 0, 0)
        $selectedLayout.Controls.Add($selectedList, 0, 1)
        $contentLayout.Controls.Add($catalogueLayout, 0, 0)
        $contentLayout.Controls.Add($selectedLayout, 1, 0)
        # ACTION BUTTON LAYOUT
        $actionLayout = New-GuiFlowPanel
        foreach ($name in @('Load', 'Save', 'Remove', 'ClearAll', 'Exit')) {
            $actionLayout.Controls.Add($buttonControls[$name])
        }
        # STATUS DISPLAY
        $statusLabel = New-GuiLabel `
            -Text $MESSAGES.Ready `
            -Font $fonts.Normal `
            -Foreground $colours.foreground `
            -Spacing $spacing
        # ASSEMBLE WINDOW
        $mainLayout.Controls.Add($searchLayout, 0, 0)
        $mainLayout.Controls.Add($contentLayout, 0, 1)
        $mainLayout.Controls.Add($actionLayout, 0, 2)
        $mainLayout.Controls.Add($statusLabel, 0, 3)
        $form.Controls.Add($mainLayout)
        $form.ResumeLayout($true)
        # CALCULATE MINIMUM TOOLBAR WIDTH
        $searchControlsWidth = 0
        foreach ($control in $searchActions.Controls) {
            $searchControlsWidth += $control.Width + $control.Margin.Horizontal
        }
        $actionControlsWidth = 0
        foreach ($control in $actionLayout.Controls) {
            $actionControlsWidth += $control.Width + $control.Margin.Horizontal
        }
        $searchRequiredWidth = [Math]::Ceiling(
            $searchControlsWidth * 100 /
            $config.layout.search_actions_width_percent
        )
        $requiredClientWidth = [Math]::Max(
            $searchRequiredWidth,
            $actionControlsWidth
        ) + (2 * $padding)
        $borderWidth = $form.Width - $form.ClientSize.Width
        $minimumWidth = [int][Math]::Max(
            $config.window.minimum_width,
            $requiredClientWidth + $borderWidth
        )
        $form.MinimumSize = New-Object Drawing.Size(
            $minimumWidth,
            [int]$config.window.minimum_height
        )
        if ($form.Width -lt $minimumWidth) {
            $form.Width = $minimumWidth
        }
        # APPLICATION STATE
        $context = @{
            Form = $form
            Config = $config
            Fonts = $fonts
            Colours = $colours
            Labels = $LABELS
            Buttons = $BUTTON_LABELS
            Messages = $MESSAGES
            FileFilter = $FILE_FILTER
            FileExtension = $FILE_EXTENSION
            CacheFile = $cacheFile
            SoftwareListPath = $softwareListPath
            Catalogue = @()
            Selection = @{}
            SavedSelection = ''
            UpdatingDisplay = $false
            CatalogueDirty = $true
            SelectionDirty = $true
            SearchDue = [DateTime]::MinValue
            Busy = $false
            Actions = (New-Object 'System.Collections.Generic.Queue[string]')
            Controls = @{
                SearchBox = $searchBox
                SelectedOnly = $selectedOnly
                CatalogueLabel = $catalogueLabel
                ApplicationList = $applicationList
                SelectedLabel = $selectedLabel
                SelectedList = $selectedList
                StatusLabel = $statusLabel
            }
        }
        $form.Tag = $context
        # APPLICATION TIMER
        $timer = New-Object Windows.Forms.Timer
        $timer.Interval = [int]$config.search.delay_ms
        $timer.Tag = $context
        # STARTUP EVENT
        $form.Add_Shown({
            param($sender, $eventArgs)
            $ctx = $sender.Tag
            $ctx.Actions.Enqueue('InitialLoad')
            $ctx.Actions.Enqueue('InitialCatalogue')
            [void]$ctx.Controls.SearchBox.Focus()
        })
        # COLUMN RESIZE EVENT
        $applicationList.Add_Resize({
            param($sender, $eventArgs)
            $owner = $sender.FindForm()
            if ($null -eq $owner -or $null -eq $owner.Tag) {
                return
            }
            $ctx = $owner.Tag
            $columns = $ctx.Config.layout.columns
            $availableWidth = [Math]::Max(
                0,
                $sender.ClientSize.Width -
                [Windows.Forms.SystemInformation]::VerticalScrollBarWidth
            )
            $widths = @(Get-GuiColumnWidths `
                -AvailableWidth $availableWidth `
                -Percentages @(
                    $columns.name_width_percent
                    $columns.id_width_percent
                    $columns.version_width_percent
                ))
            Set-GuiColumnWidths `
                -List $sender `
                -Widths $widths
        })
        # SEARCH EVENT
        $searchBox.Add_TextChanged({
            param($sender, $eventArgs)
            $ctx = $sender.FindForm().Tag
            $ctx.SearchDue = [DateTime]::UtcNow.AddMilliseconds(
                $ctx.Config.search.delay_ms
            )
            $ctx.CatalogueDirty = $true
        })
        # SELECTED ONLY EVENT
        $selectedOnly.Add_CheckedChanged({
            param($sender, $eventArgs)
            $ctx = $sender.FindForm().Tag
            $ctx.SearchDue = [DateTime]::MinValue
            $ctx.CatalogueDirty = $true
        })
        # APPLICATION CHECKBOX EVENT
        $applicationList.Add_ItemChecked({
            param($sender, $eventArgs)
            $ctx = $sender.FindForm().Tag
            if ($ctx.UpdatingDisplay) {
                return
            }
            $packageId = [string]$eventArgs.Item.Tag
            if ([string]::IsNullOrWhiteSpace($packageId)) {
                return
            }
            if ($eventArgs.Item.Checked) {
                $ctx.Selection[$packageId] = $true
            }
            else {
                $ctx.Selection.Remove($packageId)
            }
            $ctx.SelectionDirty = $true
            if ($ctx.Controls.SelectedOnly.Checked) {
                $ctx.SearchDue = [DateTime]::MinValue
                $ctx.CatalogueDirty = $true
            }
        })
        # ACTION BUTTON EVENTS
        foreach ($button in $buttonControls.Values) {
            $button.Add_Click({
                param($sender, $eventArgs)
                $ctx = $sender.FindForm().Tag
                if (-not $ctx.Busy) {
                    $ctx.Actions.Enqueue($sender.Name)
                }
            })
        }
        # APPLICATION CLOSING EVENT
        $form.Add_FormClosing({
            param($sender, $eventArgs)
            $ctx = $sender.Tag
            if ($ctx.Busy) {
                $eventArgs.Cancel = $true
                return
            }
            $changed = Test-UnsavedChanges `
                -Applications @($ctx.Selection.Keys) `
                -SavedSelection $ctx.SavedSelection
            if ($changed) {
                $confirmed = Confirm-GuiOperation `
                    -Owner $sender `
                    -Title $sender.Text `
                    -Message $ctx.Messages.UnsavedChanges
                if (-not $confirmed) {
                    $eventArgs.Cancel = $true
                }
            }
        })
        # CENTRAL APPLICATION PROCESSING
        $timer.Add_Tick({
            param($sender, $eventArgs)
            $ErrorActionPreference = 'Stop'
            $ctx = $sender.Tag
            if ($ctx.Busy) {
                return
            }
            $sender.Stop()
            $ctx.Busy = $true
            $controls = $ctx.Controls
            $form = $ctx.Form
            $temporaryFile = $null
            $loadPath = $null
            $refreshCatalogue = $false
            $forceRefresh = $false
            $errorStatus = $ctx.Messages.CatalogueError
            try {
                # PROCESS REQUESTED ACTIONS
                while ($ctx.Actions.Count -gt 0) {
                    $action = $ctx.Actions.Dequeue()
                    switch ($action) {
                        'InitialLoad' {
                            if (Test-Path -LiteralPath $ctx.SoftwareListPath -PathType Leaf) {
                                $loadPath = $ctx.SoftwareListPath
                            }
                        }
                        'InitialCatalogue' {
                            $refreshCatalogue = $true
                        }
                        'Refresh' {
                            $refreshCatalogue = $true
                            $forceRefresh = $true
                        }
                        'ClearSearch' {
                            $controls.SearchBox.Clear()
                            $ctx.SearchDue = [DateTime]::MinValue
                            $ctx.CatalogueDirty = $true
                            [void]$controls.SearchBox.Focus()
                        }
                        'Remove' {
                            foreach ($application in @($controls.SelectedList.SelectedItems)) {
                                $ctx.Selection.Remove([string]$application)
                            }
                            $ctx.SelectionDirty = $true
                            $ctx.CatalogueDirty = $true
                            $ctx.SearchDue = [DateTime]::MinValue
                        }
                        'ClearAll' {
                            if ($ctx.Selection.Count -gt 0) {
                                $confirmed = Confirm-GuiOperation `
                                    -Owner $form `
                                    -Title $form.Text `
                                    -Message $ctx.Messages.ClearAll
                                if ($confirmed) {
                                    $ctx.Selection.Clear()
                                    $ctx.SelectionDirty = $true
                                    $ctx.CatalogueDirty = $true
                                    $ctx.SearchDue = [DateTime]::MinValue
                                }
                            }
                        }
                        'Load' {
                            $changed = Test-UnsavedChanges `
                                -Applications @($ctx.Selection.Keys) `
                                -SavedSelection $ctx.SavedSelection
                            $confirmed = $true
                            if ($changed) {
                                $confirmed = Confirm-GuiOperation `
                                    -Owner $form `
                                    -Title $form.Text `
                                    -Message $ctx.Messages.UnsavedChanges
                            }
                            if ($confirmed) {
                                $loadPath = Show-GuiOpenFileDialog `
                                    -Owner $form `
                                    -Title $ctx.Buttons.Load `
                                    -Directory (Split-Path -Parent $ctx.SoftwareListPath) `
                                    -Filename (Split-Path -Leaf $ctx.SoftwareListPath) `
                                    -Filter $ctx.FileFilter
                            }
                        }
                        'Save' {
                            $errorStatus = $ctx.Messages.SaveError
                            $confirmed = $true
                            if ($ctx.Selection.Count -eq 0) {
                                $confirmed = Confirm-GuiOperation `
                                    -Owner $form `
                                    -Title $form.Text `
                                    -Message $ctx.Messages.EmptyList
                            }
                            if ($confirmed) {
                                $path = Show-GuiSaveFileDialog `
                                    -Owner $form `
                                    -Title $ctx.Buttons.Save `
                                    -Directory (Split-Path -Parent $ctx.SoftwareListPath) `
                                    -Filename (Split-Path -Leaf $ctx.SoftwareListPath) `
                                    -Filter $ctx.FileFilter `
                                    -Extension $ctx.FileExtension
                                if ($path) {
                                    $applications = @(ConvertTo-SoftwareList `
                                        -Applications @($ctx.Selection.Keys))
                                    $file = Save-SoftwareList `
                                        -Path $path `
                                        -Applications $applications
                                    $ctx.SoftwareListPath = $file.FullName
                                    $ctx.SavedSelection = $applications -join "`n"
                                    Set-GuiStatus `
                                        -Label $controls.StatusLabel `
                                        -Message "$($ctx.Messages.ListSaved) $($file.FullName)" `
                                        -Colour $ctx.Colours.success
                                }
                            }
                        }
                        'Exit' {
                            $ctx.Busy = $false
                            $form.Close()
                            return
                        }
                    }
                    # LOAD SOFTWARE LIST
                    if ($loadPath) {
                        $errorStatus = $ctx.Messages.LoadError
                        $lines = @(Read-SoftwareList -Path $loadPath)
                        $applications = @(ConvertTo-SoftwareList `
                            -Applications $lines)
                        $selection = @{}
                        foreach ($application in $applications) {
                            $selection[$application] = $true
                        }
                        $ctx.Selection = $selection
                        $ctx.SoftwareListPath = $loadPath
                        $ctx.SavedSelection = $applications -join "`n"
                        $ctx.SelectionDirty = $true
                        $ctx.CatalogueDirty = $true
                        $ctx.SearchDue = [DateTime]::MinValue
                        $loadPath = $null
                        Set-GuiStatus `
                            -Label $controls.StatusLabel `
                            -Message "$($ctx.Messages.ListLoaded) $($applications.Count) applications." `
                            -Colour $ctx.Colours.success
                    }
                }
                # CATALOGUE LOADING AND REFRESH
                if ($refreshCatalogue) {
                    $errorStatus = $ctx.Messages.CatalogueError
                    $form.UseWaitCursor = $true
                    $form.Enabled = $false
                    $message = if ($forceRefresh) {
                        $ctx.Messages.Refreshing
                    }
                    else {
                        $ctx.Messages.Loading
                    }
                    Set-GuiStatus `
                        -Label $controls.StatusLabel `
                        -Message $message `
                        -Colour $ctx.Colours.foreground
                    $cache = Get-CatalogueCacheStatus `
                        -Path $ctx.CacheFile
                    $applications = @()
                    $loaded = $false
                    if (-not $forceRefresh -and $cache.Exists) {
                        try {
                            $applications = @(Read-Catalogue `
                                -Path $ctx.CacheFile)
                            $loaded = $true
                        }
                        catch {
                            $loaded = $false
                        }
                    }
                    if (-not $loaded) {
                        $temporaryFile = [IO.Path]::GetTempFileName()
                        Download-Catalogue `
                            -Url $ctx.Config.catalogue.url `
                            -Destination $temporaryFile `
                            -Timeout $ctx.Config.catalogue.timeout
                        $applications = @(Read-Catalogue `
                            -Path $temporaryFile)
                        Save-CatalogueCache `
                            -Source $temporaryFile `
                            -Destination $ctx.CacheFile
                    }
                    $ctx.Catalogue = $applications
                    $ctx.CatalogueDirty = $true
                    $ctx.SearchDue = [DateTime]::MinValue
                    Set-GuiStatus `
                        -Label $controls.StatusLabel `
                        -Message "$($ctx.Messages.CatalogueLoaded) $($applications.Count) applications." `
                        -Colour $ctx.Colours.success
                }
                # UPDATE SELECTED APPLICATIONS
                if ($ctx.SelectionDirty) {
                    $selected = @($ctx.Selection.Keys | Sort-Object)
                    Show-GuiSelectedApplications `
                        -List $controls.SelectedList `
                        -Applications $selected
                    $controls.SelectedLabel.Text = "$($ctx.Labels.Selected): $($selected.Count)"
                    $ctx.SelectionDirty = $false
                }
                # FILTER AND DISPLAY CATALOGUE
                if ($ctx.CatalogueDirty -and
                    [DateTime]::UtcNow -ge $ctx.SearchDue) {
                    $applications = @(Find-CatalogueApplications `
                        -Applications $ctx.Catalogue `
                        -Query $controls.SearchBox.Text `
                        -SelectedApplications @($ctx.Selection.Keys) `
                        -SelectedOnly $controls.SelectedOnly.Checked)
                    $items = @(New-GuiCatalogueItems `
                        -Applications $applications `
                        -SelectedApplications @($ctx.Selection.Keys))
                    $ctx.UpdatingDisplay = $true
                    try {
                        Show-GuiCatalogue `
                            -List $controls.ApplicationList `
                            -Items $items
                        $controls.CatalogueLabel.Text = "$($ctx.Labels.Catalogue): $($applications.Count) of $($ctx.Catalogue.Count)"
                    }
                    finally {
                        $ctx.UpdatingDisplay = $false
                    }
                    $ctx.CatalogueDirty = $false
                }
            }
            catch {
                if (-not $form.IsDisposed) {
                    Set-GuiStatus `
                        -Label $controls.StatusLabel `
                        -Message $errorStatus `
                        -Colour $ctx.Colours.error
                    Show-GuiMessage `
                        -Owner $form `
                        -Title $form.Text `
                        -Message $_.Exception.Message `
                        -Icon Error
                }
            }
            finally {
                if ($temporaryFile -and [IO.File]::Exists($temporaryFile)) {
                    [IO.File]::Delete($temporaryFile)
                }
                $ctx.Busy = $false
                if (-not $form.IsDisposed) {
                    $form.Enabled = $true
                    $form.UseWaitCursor = $false
                    $sender.Start()
                }
            }
        })
        # INITIAL COLUMN WIDTHS
        $columns = $config.layout.columns
        $availableWidth = [Math]::Max(
            0,
            $applicationList.ClientSize.Width -
            [Windows.Forms.SystemInformation]::VerticalScrollBarWidth
        )
        $widths = @(Get-GuiColumnWidths `
            -AvailableWidth $availableWidth `
            -Percentages @(
                $columns.name_width_percent
                $columns.id_width_percent
                $columns.version_width_percent
            ))
        Set-GuiColumnWidths `
            -List $applicationList `
            -Widths $widths
        # DISPLAY APPLICATION
        $timer.Start()
        [void]$form.ShowDialog()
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
        if ($form) {
            $form.Tag = $null
            $form.Dispose()
        }
        if ($fonts) {
            foreach ($font in $fonts.Values) {
                $font.Dispose()
            }
        }
    }
}


# ==================================================
# EXECUTION
# ==================================================

Main