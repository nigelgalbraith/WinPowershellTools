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
    'modules/HtmlUtils.psm1'
)

$ASSEMBLIES = @(
    'System.Windows.Forms'
    'System.Drawing'
)

$LABELS = @{
    'Catalogue' = 'Available applications'
    'Matched' = 'Matched applications'
    'Selected' = 'Selected applications'
    'Unmatched' = 'Unmatched applications'
    'SelectedOnly' = 'Selected only'
    'ApplicationName' = 'Application Name'
    'PackageId' = 'WinGet Package ID'
    'Version' = 'Version'
    'HtmlFile' = 'No HTML file selected'
}

$BUTTON_LABELS = @{
    'LoadHtml' = 'Load HTML'
    'Refresh' = 'Refresh Catalogue'
    'ClearSearch' = 'Clear Search'
    'Load' = 'Load List'
    'Save' = 'Save List'
    'SelectAll' = 'Select All'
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
    'HtmlLoading' = 'Extracting applications from HTML...'
    'HtmlError' = 'Unable to process HTML file.'
    'HtmlPatternMissing' = 'HTML extraction pattern has not been configured.'
    'HtmlListEmpty' = 'No applications were extracted from the HTML file.'
    'HtmlListSaved' = 'HTML software list saved.'
    'Matching' = 'Matching applications against WinGet catalogue...'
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
        'html'
        'html_software_list'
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
    if ([string]::IsNullOrWhiteSpace($Config.html.location) -or
        [string]::IsNullOrWhiteSpace($Config.html.filter) -or
        $Config.html.pattern -isnot [string]) {
        throw 'Invalid HTML configuration.'
    }
    if ([string]::IsNullOrWhiteSpace($Config.html_software_list.location) -or
        [string]::IsNullOrWhiteSpace($Config.software_list.location)) {
        throw 'Invalid software list location.'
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
        'html_height'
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
    if ($Config.layout.html_height -lt $minimumToolbarHeight -or
        $Config.layout.search_height -lt $minimumToolbarHeight -or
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
        'Selected and unmatched rows' = @(
            $Config.layout.selected_height_percent
            $Config.layout.unmatched_height_percent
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
    $fixedHeight = $Config.layout.html_height +
        $Config.layout.search_height +
        $Config.layout.actions_height +
        $Config.layout.status_height +
        (2 * $Config.layout.heading_height) +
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
        $Config.html_software_list.filename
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
        $htmlDirectory = Resolve-ApplicationPath `
            -Path $config.html.location `
            -Root $ROOT
        $htmlSoftwareListDirectory = Resolve-ApplicationPath `
            -Path $config.html_software_list.location `
            -Root $ROOT
        $softwareListDirectory = Resolve-ApplicationPath `
            -Path $config.software_list.location `
            -Root $ROOT
        $cacheFile = Join-Path $cacheDirectory $config.catalogue.cache_file
        $htmlSoftwareListPath = Join-Path $htmlSoftwareListDirectory $config.html_software_list.filename
        $softwareListPath = Join-Path $softwareListDirectory $config.software_list.filename
        if ($htmlSoftwareListPath -eq $softwareListPath -or
            $htmlSoftwareListPath -eq $cacheFile -or
            $softwareListPath -eq $cacheFile) {
            throw 'Catalogue and software list paths must be different.'
        }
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
                @{ Type = 'Absolute'; Height = $config.layout.html_height }
                @{ Type = 'Absolute'; Height = $config.layout.search_height }
                @{ Type = 'Percent'; Height = 100 }
                @{ Type = 'Absolute'; Height = $config.layout.actions_height }
                @{ Type = 'Absolute'; Height = $config.layout.status_height }
            ) `
            -ColumnPercentages @(100) `
            -Padding $padding
        # HTML LAYOUT
        $htmlLayout = New-GuiLayout `
            -Rows @(
                @{ Type = 'Percent'; Height = 100 }
            ) `
            -ColumnPercentages @(50, 50)
        $htmlLabel = New-GuiLabel `
            -Text $LABELS.HtmlFile `
            -Font $fonts.Normal `
            -Foreground $colours.foreground `
            -Spacing $spacing
        $htmlActions = New-GuiFlowPanel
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
        # HTML CONTROLS
        $htmlButton = $buttonControls.LoadHtml
        $htmlButtonWidth = $htmlButton.Width + $htmlButton.Margin.Horizontal
        $htmlLayout.ColumnStyles[0].SizeType = 'Absolute'
        $htmlLayout.ColumnStyles[0].Width = $htmlButtonWidth
        $htmlLayout.ColumnStyles[1].Width = 100
        $htmlActions.Controls.Add($htmlButton)
        $htmlLayout.Controls.Add($htmlActions, 0, 0)
        $htmlLayout.Controls.Add($htmlLabel, 1, 0)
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
            -Text $LABELS.Matched `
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
        # SELECTED AND UNMATCHED LAYOUT
        $rightLayout = New-GuiLayout `
            -Rows @(
                @{ Type = 'Percent'; Height = $config.layout.selected_height_percent }
                @{ Type = 'Percent'; Height = $config.layout.unmatched_height_percent }
            ) `
            -ColumnPercentages @(100)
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
        # UNMATCHED APPLICATIONS LAYOUT
        $unmatchedLayout = New-GuiLayout `
            -Rows @(
                @{ Type = 'Absolute'; Height = $config.layout.heading_height }
                @{ Type = 'Percent'; Height = 100 }
            ) `
            -ColumnPercentages @(100)
        $unmatchedLabel = New-GuiLabel `
            -Text $LABELS.Unmatched `
            -Font $fonts.Heading `
            -Foreground $colours.foreground `
            -Spacing $spacing
        $unmatchedList = New-GuiSelectedList `
            -Font $fonts.Normal `
            -Background $colours.list_background `
            -Foreground $colours.list_foreground `
            -Spacing $spacing
        $unmatchedList.SelectionMode = 'One'
        $unmatchedLayout.Controls.Add($unmatchedLabel, 0, 0)
        $unmatchedLayout.Controls.Add($unmatchedList, 0, 1)
        $rightLayout.Controls.Add($selectedLayout, 0, 0)
        $rightLayout.Controls.Add($unmatchedLayout, 0, 1)
        $contentLayout.Controls.Add($catalogueLayout, 0, 0)
        $contentLayout.Controls.Add($rightLayout, 1, 0)
        # ACTION BUTTON LAYOUT
        $actionLayout = New-GuiFlowPanel
        foreach ($name in @(
            'Load'
            'Save'
            'SelectAll'
            'Remove'
            'ClearAll'
            'Exit'
        )) {
            $actionLayout.Controls.Add($buttonControls[$name])
        }
        # STATUS DISPLAY
        $statusLabel = New-GuiLabel `
            -Text $MESSAGES.Ready `
            -Font $fonts.Normal `
            -Foreground $colours.foreground `
            -Spacing $spacing
        # ASSEMBLE WINDOW
        $mainLayout.Controls.Add($htmlLayout, 0, 0)
        $mainLayout.Controls.Add($searchLayout, 0, 1)
        $mainLayout.Controls.Add($contentLayout, 0, 2)
        $mainLayout.Controls.Add($actionLayout, 0, 3)
        $mainLayout.Controls.Add($statusLabel, 0, 4)
        $form.Controls.Add($mainLayout)
        $form.ResumeLayout($true)
        # CALCULATE MINIMUM TOOLBAR WIDTH
        $htmlControlsWidth = 0
        foreach ($control in $htmlActions.Controls) {
            $htmlControlsWidth += $control.Width + $control.Margin.Horizontal
        }
        $searchControlsWidth = 0
        foreach ($control in $searchActions.Controls) {
            $searchControlsWidth += $control.Width + $control.Margin.Horizontal
        }
        $actionControlsWidth = 0
        foreach ($control in $actionLayout.Controls) {
            $actionControlsWidth += $control.Width + $control.Margin.Horizontal
        }
        $htmlRequiredWidth = $htmlControlsWidth + (2 * $spacing)
        $searchRequiredWidth = [Math]::Ceiling(
            $searchControlsWidth * 100 /
            $config.layout.search_actions_width_percent
        )
        $requiredClientWidth = [Math]::Max(
            $htmlRequiredWidth,
            [Math]::Max(
                $searchRequiredWidth,
                $actionControlsWidth
            )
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
            HtmlDirectory = $htmlDirectory
            HtmlFilePath = ''
            HtmlSoftwareListPath = $htmlSoftwareListPath
            SoftwareListPath = $softwareListPath
            Catalogue = @()
            HtmlApplications = @()
            MatchedApplications = @()
            UnmatchedApplications = @()
            Selection = @{}
            SavedSelection = ''
            UpdatingDisplay = $false
            CatalogueDirty = $true
            SelectionDirty = $true
            UnmatchedDirty = $true
            SearchDue = [DateTime]::MinValue
            Busy = $false
            Actions = (New-Object 'System.Collections.Generic.Queue[string]')
            Controls = @{
                HtmlLabel = $htmlLabel
                SearchBox = $searchBox
                SelectedOnly = $selectedOnly
                CatalogueLabel = $catalogueLabel
                ApplicationList = $applicationList
                SelectedLabel = $selectedLabel
                SelectedList = $selectedList
                UnmatchedLabel = $unmatchedLabel
                UnmatchedList = $unmatchedList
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
        # UNMATCHED APPLICATION EVENT
        $unmatchedList.Add_DoubleClick({
            param($sender, $eventArgs)
            $ctx = $sender.FindForm().Tag
            if ($null -ne $sender.SelectedItem) {
                $ctx.Controls.SelectedOnly.Checked = $false
                $ctx.Controls.SearchBox.Text = [string]$sender.SelectedItem
                $ctx.SearchDue = [DateTime]::MinValue
                $ctx.CatalogueDirty = $true
                [void]$ctx.Controls.SearchBox.Focus()
            }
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
            $matchCatalogue = $false
            $errorStatus = $ctx.Messages.CatalogueError
            try {
                # PROCESS REQUESTED ACTIONS
                while ($ctx.Actions.Count -gt 0) {
                    $action = $ctx.Actions.Dequeue()
                    switch ($action) {
                        'InitialCatalogue' {
                            $refreshCatalogue = $true
                        }
                        'LoadHtml' {
                            $errorStatus = $ctx.Messages.HtmlError
                            if ([string]::IsNullOrWhiteSpace($ctx.Config.html.pattern)) {
                                throw $ctx.Messages.HtmlPatternMissing
                            }
                            $path = Show-GuiOpenFileDialog `
                                -Owner $form `
                                -Title $ctx.Buttons.LoadHtml `
                                -Directory $ctx.HtmlDirectory `
                                -Filename '' `
                                -Filter $ctx.Config.html.filter
                            if ($path) {
                                $extension = [IO.Path]::GetExtension($path)
                                if ($extension -notin @('.html', '.htm')) {
                                    throw 'The selected file must be an HTML file.'
                                }
                                if ($path -eq $ctx.HtmlSoftwareListPath -or
                                    $path -eq $ctx.SoftwareListPath -or
                                    $path -eq $ctx.CacheFile) {
                                    throw 'HTML source and output paths must be different.'
                                }
                                Set-GuiStatus `
                                    -Label $controls.StatusLabel `
                                    -Message $ctx.Messages.HtmlLoading `
                                    -Colour $ctx.Colours.foreground
                                $applications = @(Get-HtmlApplications `
                                    -Path $path `
                                    -Pattern $ctx.Config.html.pattern)
                                if ($applications.Count -eq 0) {
                                    throw $ctx.Messages.HtmlListEmpty
                                }
                                $file = Save-SoftwareList `
                                    -Path $ctx.HtmlSoftwareListPath `
                                    -Applications $applications
                                $lines = @(Read-SoftwareList `
                                    -Path $file.FullName)
                                $ctx.HtmlApplications = $lines
                                $ctx.HtmlFilePath = $path
                                $ctx.HtmlDirectory = Split-Path -Parent $path
                                $ctx.MatchedApplications = @()
                                $ctx.UnmatchedApplications = @()
                                $ctx.Selection.Clear()
                                $ctx.SelectionDirty = $true
                                $controls.HtmlLabel.Text = $path
                                $controls.SearchBox.Clear()
                                $controls.SelectedOnly.Checked = $false
                                $ctx.CatalogueDirty = $true
                                $ctx.UnmatchedDirty = $true
                                $ctx.SearchDue = [DateTime]::MinValue
                                $matchCatalogue = $true
                                if ($ctx.Catalogue.Count -eq 0) {
                                    $refreshCatalogue = $true
                                }
                                Set-GuiStatus `
                                    -Label $controls.StatusLabel `
                                    -Message "$($ctx.Messages.HtmlListSaved) $($lines.Count) applications." `
                                    -Colour $ctx.Colours.success
                            }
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
                        'SelectAll' {
                            foreach ($item in $controls.ApplicationList.Items) {
                                $packageId = [string]$item.Tag
                                if (-not [string]::IsNullOrWhiteSpace($packageId)) {
                                    $ctx.Selection[$packageId] = $true
                                }
                            }
                            $ctx.SelectionDirty = $true
                            $ctx.CatalogueDirty = $true
                            $ctx.SearchDue = [DateTime]::MinValue
                        }
                        'Remove' {
                            $removed = @($controls.SelectedList.SelectedItems)
                            if ($removed.Count -gt 0) {
                                foreach ($application in $removed) {
                                    $ctx.Selection.Remove([string]$application)
                                }
                                $controls.SelectedOnly.Checked = $false
                                $ctx.SelectionDirty = $true
                                $ctx.CatalogueDirty = $true
                                $ctx.SearchDue = [DateTime]::MinValue
                            }
                        }
                        'ClearAll' {
                            if ($ctx.Selection.Count -gt 0) {
                                $confirmed = Confirm-GuiOperation `
                                    -Owner $form `
                                    -Title $form.Text `
                                    -Message $ctx.Messages.ClearAll
                                if ($confirmed) {
                                    $ctx.Selection.Clear()
                                    $controls.SelectedOnly.Checked = $false
                                    $controls.SearchBox.Clear()
                                    $ctx.SelectionDirty = $true
                                    $ctx.CatalogueDirty = $true
                                    $ctx.SearchDue = [DateTime]::MinValue
                                }
                            }
                            else {
                                $controls.SelectedOnly.Checked = $false
                                $controls.SearchBox.Clear()
                                $ctx.SelectionDirty = $true
                                $ctx.CatalogueDirty = $true
                                $ctx.SearchDue = [DateTime]::MinValue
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
                                $directory = Split-Path -Parent $ctx.SoftwareListPath
                                $filename = Split-Path -Leaf $ctx.SoftwareListPath
                                $loadPath = Show-GuiOpenFileDialog `
                                    -Owner $form `
                                    -Title $ctx.Buttons.Load `
                                    -Directory $directory `
                                    -Filename $filename `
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
                                $directory = Split-Path -Parent $ctx.SoftwareListPath
                                [void][IO.Directory]::CreateDirectory($directory)
                                $path = Show-GuiSaveFileDialog `
                                    -Owner $form `
                                    -Title $ctx.Buttons.Save `
                                    -Directory $directory `
                                    -Filename $ctx.Config.software_list.filename `
                                    -Filter $ctx.FileFilter `
                                    -Extension $ctx.FileExtension
                                if ($path) {
                                    if ($path -eq $ctx.HtmlSoftwareListPath -or
                                        $path -eq $ctx.HtmlFilePath -or
                                        $path -eq $ctx.CacheFile) {
                                        throw 'The software list cannot overwrite the HTML source, intermediate list or catalogue.'
                                    }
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
                        if ($loadPath -eq $ctx.HtmlSoftwareListPath -or
                            $loadPath -eq $ctx.CacheFile -or
                            $loadPath -eq $ctx.HtmlFilePath) {
                            throw 'Select a WinGet software list.'
                        }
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
                    if ($ctx.HtmlApplications.Count -gt 0) {
                        $matchCatalogue = $true
                    }
                    Set-GuiStatus `
                        -Label $controls.StatusLabel `
                        -Message "$($ctx.Messages.CatalogueLoaded) $($applications.Count) applications." `
                        -Colour $ctx.Colours.success
                }
                # MATCH HTML APPLICATIONS
                if ($matchCatalogue) {
                    $errorStatus = $ctx.Messages.HtmlError
                    Set-GuiStatus `
                        -Label $controls.StatusLabel `
                        -Message $ctx.Messages.Matching `
                        -Colour $ctx.Colours.foreground
                    $matched = @(Match-CatalogueApplications `
                        -Applications $ctx.Catalogue `
                        -SoftwareNames $ctx.HtmlApplications)
                    $unmatched = @(Get-UnmatchedApplications `
                        -MatchedApplications $matched `
                        -SoftwareNames $ctx.HtmlApplications)
                    $ctx.MatchedApplications = $matched
                    $ctx.UnmatchedApplications = $unmatched
                    $ctx.CatalogueDirty = $true
                    $ctx.UnmatchedDirty = $true
                    $ctx.SearchDue = [DateTime]::MinValue
                    $matchedCount = $ctx.HtmlApplications.Count -
                        $unmatched.Count
                    $message = "Extracted: $($ctx.HtmlApplications.Count) | Matched names: $matchedCount | Unmatched names: $($unmatched.Count) | WinGet packages: $($matched.Count)"
                    $colour = $ctx.Colours.success
                    if ($unmatched.Count -gt 0) {
                        $colour = $ctx.Colours.warning
                    }
                    Set-GuiStatus `
                        -Label $controls.StatusLabel `
                        -Message $message `
                        -Colour $colour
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
                # UPDATE UNMATCHED APPLICATIONS
                if ($ctx.UnmatchedDirty) {
                    Show-GuiSelectedApplications `
                        -List $controls.UnmatchedList `
                        -Applications $ctx.UnmatchedApplications
                    $controls.UnmatchedLabel.Text = "$($ctx.Labels.Unmatched): $($ctx.UnmatchedApplications.Count)"
                    $ctx.UnmatchedDirty = $false
                }
                # FILTER AND DISPLAY CATALOGUE
                if ($ctx.CatalogueDirty -and
                    [DateTime]::UtcNow -ge $ctx.SearchDue) {
                    $query = $controls.SearchBox.Text.Trim()
                    $source = $ctx.MatchedApplications
                    $label = $ctx.Labels.Matched
                    if ($query -or $controls.SelectedOnly.Checked) {
                        $source = $ctx.Catalogue
                        $label = $ctx.Labels.Catalogue
                    }
                    $applications = @(Find-CatalogueApplications `
                        -Applications $source `
                        -Query $query `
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
                        $controls.CatalogueLabel.Text = "${label}: $($applications.Count) of $($source.Count)"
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