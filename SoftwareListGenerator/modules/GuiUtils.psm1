#requires -Version 5.1

# ==================================================
# LAYOUT CONTROLS
# ==================================================

function New-GuiLayout {
    param(
        [float[]]$RowPercentages,
        [float[]]$ColumnPercentages,
        [int]$Padding,
        [int]$Spacing
    )
    $layout = New-Object System.Windows.Forms.TableLayoutPanel
    $layout.Dock = 'Fill'
    $layout.RowCount = $RowPercentages.Count
    $layout.ColumnCount = $ColumnPercentages.Count
    $layout.Padding = New-Object System.Windows.Forms.Padding($Padding)
    $layout.Margin = New-Object System.Windows.Forms.Padding($Spacing)
    $layout.GrowStyle = 'FixedSize'
    foreach ($percentage in $RowPercentages) {
        $style = New-Object System.Windows.Forms.RowStyle
        $style.SizeType = 'Percent'
        $style.Height = $percentage
        [void]$layout.RowStyles.Add($style)
    }
    foreach ($percentage in $ColumnPercentages) {
        $style = New-Object System.Windows.Forms.ColumnStyle
        $style.SizeType = 'Percent'
        $style.Width = $percentage
        [void]$layout.ColumnStyles.Add($style)
    }
    return $layout
}


function New-GuiFlowPanel {
    param(
        [int]$Spacing
    )
    $panel = New-Object System.Windows.Forms.FlowLayoutPanel
    $panel.Dock = 'Fill'
    $panel.FlowDirection = 'LeftToRight'
    $panel.WrapContents = $true
    $panel.AutoScroll = $true
    $panel.Margin = New-Object System.Windows.Forms.Padding($Spacing)
    return $panel
}


# ==================================================
# BASIC CONTROLS
# ==================================================

function New-GuiLabel {
    param(
        [string]$Text,
        [System.Drawing.Font]$Font,
        [System.Drawing.Color]$Foreground,
        [int]$Spacing
    )
    $label = New-Object System.Windows.Forms.Label
    $label.Text = $Text
    $label.Font = $Font
    $label.ForeColor = $Foreground
    $label.AutoSize = $true
    $label.Dock = 'Fill'
    $label.TextAlign = 'MiddleLeft'
    $label.Margin = New-Object System.Windows.Forms.Padding($Spacing)
    return $label
}


function New-GuiButton {
    param(
        [string]$Text,
        [System.Drawing.Font]$Font,
        [System.Drawing.Color]$Background,
        [System.Drawing.Color]$Foreground,
        [int]$Spacing
    )
    $button = New-Object System.Windows.Forms.Button
    $button.Text = $Text
    $button.Font = $Font
    $button.BackColor = $Background
    $button.ForeColor = $Foreground
    $button.AutoSize = $true
    $button.AutoSizeMode = 'GrowAndShrink'
    $button.UseVisualStyleBackColor = $false
    $button.FlatStyle = 'Flat'
    $button.Margin = New-Object System.Windows.Forms.Padding($Spacing)
    $button.Padding = New-Object System.Windows.Forms.Padding($Spacing)
    return $button
}


# ==================================================
# MAIN WINDOW
# ==================================================

function New-SoftwareListWindow {
    param(
        [Parameter(Mandatory)]
        [PSCustomObject]$Config,
        [Parameter(Mandatory)]
        [hashtable]$Labels,
        [Parameter(Mandatory)]
        [hashtable]$Buttons
    )
    $spacing = [int]$Config.layout.spacing
    $padding = [int]$Config.layout.padding
    $fonts = @{
        Normal = New-Object System.Drawing.Font(
            $Config.fonts.family,
            [float]$Config.fonts.normal_size
        )
        Heading = New-Object System.Drawing.Font(
            $Config.fonts.family,
            [float]$Config.fonts.heading_size,
            [System.Drawing.FontStyle]$Config.fonts.heading_style
        )
    }
    $colours = @{}
    foreach ($property in $Config.colours.PSObject.Properties) {
        $colours[$property.Name] = [System.Drawing.ColorTranslator]::FromHtml(
            $property.Value
        )
    }
    $form = New-Object System.Windows.Forms.Form
    $form.Text = $Config.window.title
    $form.Size = New-Object System.Drawing.Size(
        [int]$Config.window.width,
        [int]$Config.window.height
    )
    $form.MinimumSize = New-Object System.Drawing.Size(
        [int]$Config.window.minimum_width,
        [int]$Config.window.minimum_height
    )
    $form.StartPosition = $Config.window.start_position
    $form.AutoScaleMode = 'Font'
    $form.Font = $fonts.Normal
    $form.BackColor = $colours.background
    $form.ForeColor = $colours.foreground
    $mainLayout = New-GuiLayout `
        -RowPercentages @(
            $Config.layout.search_height_percent
            $Config.layout.content_height_percent
            $Config.layout.actions_height_percent
            $Config.layout.status_height_percent
        ) `
        -ColumnPercentages @(100) `
        -Padding $padding `
        -Spacing 0
    $searchLayout = New-GuiLayout `
        -RowPercentages @(100) `
        -ColumnPercentages @(65, 35) `
        -Padding 0 `
        -Spacing $spacing
    $searchBox = New-Object System.Windows.Forms.TextBox
    $searchBox.Dock = 'Fill'
    $searchBox.Font = $fonts.Normal
    $searchBox.BackColor = $colours.list_background
    $searchBox.ForeColor = $colours.list_foreground
    $searchBox.Margin = New-Object System.Windows.Forms.Padding($spacing)
    $searchActions = New-GuiFlowPanel -Spacing 0
    $refreshButton = New-GuiButton `
        -Text $Buttons.Refresh `
        -Font $fonts.Normal `
        -Background $colours.button_background `
        -Foreground $colours.button_foreground `
        -Spacing $spacing
    $clearSearchButton = New-GuiButton `
        -Text $Buttons.ClearSearch `
        -Font $fonts.Normal `
        -Background $colours.button_background `
        -Foreground $colours.button_foreground `
        -Spacing $spacing
    $selectedOnly = New-Object System.Windows.Forms.CheckBox
    $selectedOnly.Text = $Labels.SelectedOnly
    $selectedOnly.Font = $fonts.Normal
    $selectedOnly.ForeColor = $colours.foreground
    $selectedOnly.AutoSize = $true
    $selectedOnly.Margin = New-Object System.Windows.Forms.Padding($spacing)
    $searchActions.Controls.AddRange(@(
        $refreshButton
        $clearSearchButton
        $selectedOnly
    ))
    $searchLayout.Controls.Add($searchBox, 0, 0)
    $searchLayout.Controls.Add($searchActions, 1, 0)
    $contentLayout = New-GuiLayout `
        -RowPercentages @(100) `
        -ColumnPercentages @(
            $Config.layout.catalogue_width_percent
            $Config.layout.selected_width_percent
        ) `
        -Padding 0 `
        -Spacing 0
    $catalogueLayout = New-GuiLayout `
        -RowPercentages @(6, 94) `
        -ColumnPercentages @(100) `
        -Padding 0 `
        -Spacing $spacing
    $catalogueLabel = New-GuiLabel `
        -Text $Labels.Catalogue `
        -Font $fonts.Heading `
        -Foreground $colours.foreground `
        -Spacing $spacing
    $applicationList = New-Object System.Windows.Forms.ListView
    $applicationList.Dock = 'Fill'
    $applicationList.View = 'Details'
    $applicationList.CheckBoxes = $true
    $applicationList.FullRowSelect = $true
    $applicationList.GridLines = $true
    $applicationList.HideSelection = $false
    $applicationList.Font = $fonts.Normal
    $applicationList.BackColor = $colours.list_background
    $applicationList.ForeColor = $colours.list_foreground
    $applicationList.Margin = New-Object System.Windows.Forms.Padding($spacing)
    [void]$applicationList.Columns.Add($Labels.ApplicationName)
    [void]$applicationList.Columns.Add($Labels.PackageId)
    [void]$applicationList.Columns.Add($Labels.Version)
    $catalogueLayout.Controls.Add($catalogueLabel, 0, 0)
    $catalogueLayout.Controls.Add($applicationList, 0, 1)
    $selectedLayout = New-GuiLayout `
        -RowPercentages @(6, 94) `
        -ColumnPercentages @(100) `
        -Padding 0 `
        -Spacing $spacing
    $selectedLabel = New-GuiLabel `
        -Text $Labels.Selected `
        -Font $fonts.Heading `
        -Foreground $colours.foreground `
        -Spacing $spacing
    $selectedList = New-Object System.Windows.Forms.ListBox
    $selectedList.Dock = 'Fill'
    $selectedList.Font = $fonts.Normal
    $selectedList.BackColor = $colours.list_background
    $selectedList.ForeColor = $colours.list_foreground
    $selectedList.SelectionMode = 'MultiExtended'
    $selectedList.HorizontalScrollbar = $true
    $selectedList.IntegralHeight = $false
    $selectedList.Margin = New-Object System.Windows.Forms.Padding($spacing)
    $selectedLayout.Controls.Add($selectedLabel, 0, 0)
    $selectedLayout.Controls.Add($selectedList, 0, 1)
    $contentLayout.Controls.Add($catalogueLayout, 0, 0)
    $contentLayout.Controls.Add($selectedLayout, 1, 0)
    $actionLayout = New-GuiFlowPanel -Spacing 0
    $actionButtons = @{}
    foreach ($name in @('Load', 'Save', 'Remove', 'ClearAll', 'Exit')) {
        $button = New-GuiButton `
            -Text $Buttons[$name] `
            -Font $fonts.Normal `
            -Background $colours.button_background `
            -Foreground $colours.button_foreground `
            -Spacing $spacing
        $actionButtons[$name] = $button
        $actionLayout.Controls.Add($button)
    }
    $statusLabel = New-GuiLabel `
        -Text '' `
        -Font $fonts.Normal `
        -Foreground $colours.foreground `
        -Spacing $spacing
    $mainLayout.Controls.Add($searchLayout, 0, 0)
    $mainLayout.Controls.Add($contentLayout, 0, 1)
    $mainLayout.Controls.Add($actionLayout, 0, 2)
    $mainLayout.Controls.Add($statusLabel, 0, 3)
    $form.Controls.Add($mainLayout)
    return @{
        Form = $form
        Fonts = $fonts
        Colours = $colours
        SearchBox = $searchBox
        RefreshButton = $refreshButton
        ClearSearchButton = $clearSearchButton
        SelectedOnly = $selectedOnly
        CatalogueLabel = $catalogueLabel
        ApplicationList = $applicationList
        SelectedLabel = $selectedLabel
        SelectedList = $selectedList
        LoadButton = $actionButtons.Load
        SaveButton = $actionButtons.Save
        RemoveButton = $actionButtons.Remove
        ClearAllButton = $actionButtons.ClearAll
        ExitButton = $actionButtons.Exit
        StatusLabel = $statusLabel
    }
}


# ==================================================
# COLUMN RESIZING
# ==================================================

function Set-GuiColumnWidths {
    param(
        [Parameter(Mandatory)]
        [System.Windows.Forms.ListView]$List,
        [Parameter(Mandatory)]
        [float[]]$Percentages
    )
    if ($List.Columns.Count -ne $Percentages.Count) {
        throw 'Column count does not match configured percentages.'
    }
    $width = [Math]::Max(
        0,
        $List.ClientSize.Width -
        [System.Windows.Forms.SystemInformation]::VerticalScrollBarWidth
    )
    $remaining = $width
    for ($i = 0; $i -lt $List.Columns.Count; $i++) {
        if ($i -eq $List.Columns.Count - 1) {
            $List.Columns[$i].Width = $remaining
        }
        else {
            $columnWidth = [int][Math]::Floor(
                $width * $Percentages[$i] / 100
            )
            $columnWidth = [Math]::Min($columnWidth, $remaining)
            $List.Columns[$i].Width = $columnWidth
            $remaining -= $columnWidth
        }
    }
}


# ==================================================
# CATALOGUE DISPLAY
# ==================================================

function Show-GuiCatalogue {
    param(
        [Parameter(Mandatory)]
        [System.Windows.Forms.ListView]$List,
        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [object[]]$Applications,
        [AllowEmptyCollection()]
        [string[]]$SelectedApplications = @()
    )
    $selected = @{}
    foreach ($packageId in $SelectedApplications) {
        $selected[$packageId] = $true
    }
    $items = New-Object 'System.Collections.Generic.List[System.Windows.Forms.ListViewItem]'
    foreach ($application in $Applications) {
        $item = New-Object System.Windows.Forms.ListViewItem(
            [string]$application.Name
        )
        [void]$item.SubItems.Add([string]$application.PackageId)
        [void]$item.SubItems.Add([string]$application.Version)
        $item.Tag = [string]$application.PackageId
        $item.Checked = $selected.ContainsKey($application.PackageId)
        $items.Add($item)
    }
    $List.BeginUpdate()
    try {
        $List.Items.Clear()
        $List.Items.AddRange($items.ToArray())
    }
    finally {
        $List.EndUpdate()
    }
}


# ==================================================
# SELECTED APPLICATIONS DISPLAY
# ==================================================

function Show-GuiSelectedApplications {
    param(
        [Parameter(Mandatory)]
        [System.Windows.Forms.ListBox]$List,
        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [string[]]$Applications
    )
    $List.BeginUpdate()
    try {
        $List.Items.Clear()
        if ($Applications.Count -gt 0) {
            $List.Items.AddRange(
                [object[]]@($Applications | Sort-Object)
            )
        }
    }
    finally {
        $List.EndUpdate()
    }
}


# ==================================================
# STATUS DISPLAY
# ==================================================

function Set-GuiStatus {
    param(
        [Parameter(Mandatory)]
        [System.Windows.Forms.Label]$Label,
        [Parameter(Mandatory)]
        [AllowEmptyString()]
        [string]$Message,
        [Parameter(Mandatory)]
        [System.Drawing.Color]$Colour
    )
    $Label.Text = $Message
    $Label.ForeColor = $Colour
    $Label.Refresh()
}


# ==================================================
# FILE DIALOGS
# ==================================================

function Show-GuiOpenFileDialog {
    param(
        [System.Windows.Forms.Form]$Owner,
        [string]$Title,
        [string]$Directory,
        [string]$Filename,
        [string]$Filter
    )
    $dialog = New-Object System.Windows.Forms.OpenFileDialog
    $dialog.Title = $Title
    $dialog.InitialDirectory = $Directory
    $dialog.FileName = $Filename
    $dialog.Filter = $Filter
    $dialog.CheckFileExists = $true
    $dialog.Multiselect = $false
    try {
        if ($dialog.ShowDialog($Owner) -eq [System.Windows.Forms.DialogResult]::OK) {
            return $dialog.FileName
        }
    }
    finally {
        $dialog.Dispose()
    }
}


function Show-GuiSaveFileDialog {
    param(
        [System.Windows.Forms.Form]$Owner,
        [string]$Title,
        [string]$Directory,
        [string]$Filename,
        [string]$Filter,
        [string]$Extension
    )
    $dialog = New-Object System.Windows.Forms.SaveFileDialog
    $dialog.Title = $Title
    $dialog.InitialDirectory = $Directory
    $dialog.FileName = $Filename
    $dialog.Filter = $Filter
    $dialog.DefaultExt = $Extension
    $dialog.AddExtension = $true
    $dialog.OverwritePrompt = $true
    try {
        if ($dialog.ShowDialog($Owner) -eq [System.Windows.Forms.DialogResult]::OK) {
            return $dialog.FileName
        }
    }
    finally {
        $dialog.Dispose()
    }
}


# ==================================================
# MESSAGE DIALOGS
# ==================================================

function Show-GuiMessage {
    param(
        [System.Windows.Forms.Form]$Owner,
        [string]$Title,
        [string]$Message,
        [System.Windows.Forms.MessageBoxIcon]$Icon
    )
    [void][System.Windows.Forms.MessageBox]::Show(
        $Owner,
        $Message,
        $Title,
        [System.Windows.Forms.MessageBoxButtons]::OK,
        $Icon
    )
}


function Confirm-GuiOperation {
    param(
        [System.Windows.Forms.Form]$Owner,
        [string]$Title,
        [string]$Message
    )
    $response = [System.Windows.Forms.MessageBox]::Show(
        $Owner,
        $Message,
        $Title,
        [System.Windows.Forms.MessageBoxButtons]::YesNo,
        [System.Windows.Forms.MessageBoxIcon]::Question
    )
    return ($response -eq [System.Windows.Forms.DialogResult]::Yes)
}


# ==================================================
# MODULE EXPORTS
# ==================================================

Export-ModuleMember -Function @(
    'New-GuiLayout'
    'New-GuiFlowPanel'
    'New-GuiLabel'
    'New-GuiButton'
    'New-SoftwareListWindow'
    'Set-GuiColumnWidths'
    'Show-GuiCatalogue'
    'Show-GuiSelectedApplications'
    'Set-GuiStatus'
    'Show-GuiOpenFileDialog'
    'Show-GuiSaveFileDialog'
    'Show-GuiMessage'
    'Confirm-GuiOperation'
)