#requires -Version 5.1

# ==================================================
# APPLICATION CONSTANTS
# ==================================================

$ROOT = $PSScriptRoot
$CONFIG_PATH = Join-Path $ROOT 'config/FileCopyConfig.json'
$MODULES = @(
    'modules/FileUtils.psm1'
    'modules/TreeUtils.psm1'
    'modules/CopyUtils.psm1'
    'modules/GuiUtils.psm1'
)
$ASSEMBLIES = @('System.Windows.Forms', 'System.Drawing')
$POLICIES = @('Skip existing', 'Overwrite existing', 'Copy newer')


# ==================================================
# CONFIGURATION READING AND VALIDATION
# ==================================================

function Read-ApplicationConfig {
    param([string]$Path)
    return Get-Content -LiteralPath $Path -Raw -Encoding UTF8 -ErrorAction Stop |
        ConvertFrom-Json -ErrorAction Stop
}


function Test-ApplicationConfig {
    param($Config)
    foreach ($section in @('source', 'destination', 'copy', 'window', 'fonts', 'colours', 'layout')) {
        if ($null -eq $Config.$section) { throw "Missing configuration section: $section" }
    }
    if ($Config.copy.existing_files -notin $POLICIES -or $Config.copy.verify_hash -isnot [bool] -or
        $Config.copy.chunk_bytes -lt 4096 -or $Config.copy.chunk_bytes -gt 16777216 -or
        $Config.copy.timer_interval_ms -lt 1 -or $Config.copy.timer_interval_ms -gt 1000) {
        throw 'Invalid copy settings.'
    }
    if ($Config.window.minimum_width -le 0 -or $Config.window.minimum_height -le 0 -or
        $Config.window.width -lt $Config.window.minimum_width -or $Config.window.height -lt $Config.window.minimum_height) {
        throw 'Invalid window dimensions.'
    }
    if ($Config.layout.source_width_percent -le 0 -or $Config.layout.destination_width_percent -le 0 -or
        ($Config.layout.source_width_percent + $Config.layout.destination_width_percent) -ne 100) {
        throw 'Invalid panel percentages.'
    }
    foreach ($name in @('padding', 'spacing', 'button_padding', 'button_height', 'heading_height', 'actions_height', 'status_height')) {
        if ($Config.layout.$name -lt 0 -or $null -eq $Config.layout.$name) { throw "Invalid layout setting: $name" }
    }
}


# ==================================================
# APPLICATION INTERFACE
# ==================================================

function New-ApplicationControls {
    param($Config, $Fonts, $Colours, $Form)
    $layout = $Config.layout
    $labelArgs = @{ Font = $Fonts.Heading; Foreground = $Colours.foreground; Spacing = $layout.spacing }
    $buttonArgs = @{ Font = $Fonts.Normal; Background = $Colours.button_background; Foreground = $Colours.button_foreground; Height = $layout.button_height; Padding = $layout.button_padding; Spacing = $layout.spacing }
    $textArgs = @{ Font = $Fonts.Normal; Background = $Colours.list_background; Foreground = $Colours.list_foreground; Spacing = $layout.spacing }
    $rows = @(
        @{ Type = 'Percent'; Height = 100 }
        @{ Type = 'Absolute'; Height = $layout.actions_height }
        @{ Type = 'Absolute'; Height = $layout.status_height }
        @{ Type = 'Absolute'; Height = $layout.status_height }
    )
    $main = New-GuiLayout -Rows $rows -ColumnPercentages @(100) -Padding $layout.padding
    $body = New-GuiLayout -Rows @(@{ Type = 'Percent'; Height = 100 }) -ColumnPercentages @($layout.source_width_percent, $layout.destination_width_percent)
    $main.Controls.Add($body, 0, 0)
    $panelRows = @(
        @{ Type = 'Absolute'; Height = $layout.heading_height }
        @{ Type = 'Absolute'; Height = $layout.actions_height }
        @{ Type = 'Percent'; Height = 100 }
        @{ Type = 'Absolute'; Height = $layout.actions_height }
    )
    $left = New-GuiLayout -Rows $panelRows -ColumnPercentages @(100) -Spacing $layout.spacing
    $right = New-GuiLayout -Rows $panelRows -ColumnPercentages @(100) -Spacing $layout.spacing
    $body.Controls.Add($left, 0, 0)
    $body.Controls.Add($right, 1, 0)
    $sourceLabel = New-GuiLabel -Text 'Source files and folders' @labelArgs
    $destinationLabel = New-GuiLabel -Text 'Destination and copy options' @labelArgs
    $left.Controls.Add($sourceLabel, 0, 0)
    $right.Controls.Add($destinationLabel, 0, 0)
    $pathRows = @(@{ Type = 'Percent'; Height = 100 })
    $sourceRow = New-GuiLayout -Rows $pathRows -ColumnPercentages @(75, 25)
    $destinationRow = New-GuiLayout -Rows $pathRows -ColumnPercentages @(75, 25)
    $source = New-GuiTextBox @textArgs
    $destination = New-GuiTextBox @textArgs
    $source.ReadOnly = $true
    $destination.ReadOnly = $true
    $sourceBrowse = New-GuiButton -Text 'Browse...' @buttonArgs
    $destinationBrowse = New-GuiButton -Text 'Browse...' @buttonArgs
    $sourceRow.Controls.Add($source, 0, 0)
    $sourceRow.Controls.Add($sourceBrowse, 1, 0)
    $destinationRow.Controls.Add($destination, 0, 0)
    $destinationRow.Controls.Add($destinationBrowse, 1, 0)
    $left.Controls.Add($sourceRow, 0, 1)
    $right.Controls.Add($destinationRow, 0, 1)
    $tree = New-Object System.Windows.Forms.TreeView
    $tree.Dock = 'Fill'
    $tree.CheckBoxes = $true
    $tree.BackColor = $Colours.list_background
    $tree.ForeColor = $Colours.list_foreground
    $tree.HideSelection = $false
    $left.Controls.Add($tree, 0, 2)
    $selectionActions = New-GuiFlowPanel -Spacing $layout.spacing
    $selectAll = New-GuiButton -Text 'Select All' @buttonArgs
    $clearAll = New-GuiButton -Text 'Clear All' @buttonArgs
    $selectionActions.Controls.Add($selectAll)
    $selectionActions.Controls.Add($clearAll)
    $left.Controls.Add($selectionActions, 0, 3)
    $optionsRows = @(
        @{ Type = 'Absolute'; Height = $layout.heading_height }
        @{ Type = 'Absolute'; Height = $layout.actions_height }
        @{ Type = 'Absolute'; Height = $layout.actions_height }
        @{ Type = 'Percent'; Height = 100 }
    )
    $options = New-GuiLayout -Rows $optionsRows -ColumnPercentages @(100)
    $policyLabel = New-GuiLabel -Text 'Existing destination files' @labelArgs
    $options.Controls.Add($policyLabel, 0, 0)
    $policy = New-Object System.Windows.Forms.ComboBox
    $policy.DropDownStyle = 'DropDownList'
    $policy.Dock = 'Fill'
    $policy.Items.AddRange([object[]]$POLICIES)
    $policy.SelectedItem = $Config.copy.existing_files
    $options.Controls.Add($policy, 0, 1)
    $verify = New-Object System.Windows.Forms.CheckBox
    $verify.Text = 'Verify SHA-256 (slower)'
    $verify.Dock = 'Fill'
    $verify.Checked = $Config.copy.verify_hash
    $options.Controls.Add($verify, 0, 2)
    $details = New-Object System.Windows.Forms.TextBox
    $details.Multiline = $true
    $details.ReadOnly = $true
    $details.ScrollBars = 'Both'
    $details.WordWrap = $false
    $details.Dock = 'Fill'
    $details.Text = 'Folder structure is preserved relative to the source location.'
    $options.Controls.Add($details, 0, 3)
    $right.Controls.Add($options, 0, 2)
    $newFolder = New-GuiButton -Text 'Choose / Create Folder' @buttonArgs
    $right.Controls.Add($newFolder, 0, 3)
    $actions = New-GuiFlowPanel -Spacing $layout.spacing
    $preview = New-GuiButton -Text 'Preview' @buttonArgs
    $copy = New-GuiButton -Text 'Copy Files' @buttonArgs
    $cancel = New-GuiButton -Text 'Cancel' @buttonArgs
    $open = New-GuiButton -Text 'Open Destination' @buttonArgs
    $close = New-GuiButton -Text 'Close' @buttonArgs
    foreach ($button in @($preview, $copy, $cancel, $open, $close)) { $actions.Controls.Add($button) }
    $cancel.Enabled = $false
    $main.Controls.Add($actions, 0, 1)
    $progress = New-Object System.Windows.Forms.ProgressBar
    $progress.Dock = 'Fill'
    $main.Controls.Add($progress, 0, 2)
    $status = New-GuiLabel -Text 'Ready' -Font $Fonts.Normal -Foreground $Colours.foreground -Spacing $layout.spacing
    $main.Controls.Add($status, 0, 3)
    $Form.Controls.Add($main)
    return @{ Body = $body; Source = $source; Destination = $destination; SourceBrowse = $sourceBrowse; DestinationBrowse = $destinationBrowse; NewFolder = $newFolder; Tree = $tree; SelectAll = $selectAll; ClearAll = $clearAll; Policy = $policy; Verify = $verify; Details = $details; Preview = $preview; Copy = $copy; Cancel = $cancel; Open = $open; Close = $close; Progress = $progress; Status = $status }
}


# ==================================================
# APPLICATION OPERATIONS
# ==================================================

function Show-FolderDialog {
    param($Owner, [string]$Path, [bool]$AllowNew)
    $dialog = New-Object System.Windows.Forms.FolderBrowserDialog
    try {
        $dialog.ShowNewFolderButton = $AllowNew
        if ([IO.Directory]::Exists($Path)) { $dialog.SelectedPath = $Path }
        if ($dialog.ShowDialog($Owner) -eq 'OK') { return $dialog.SelectedPath }
    }
    finally { $dialog.Dispose() }
}


function Set-SourceTree {
    param($Context, [string]$Path)
    $Context.UpdatingTree = $true
    try {
        $tree = $Context.Controls.Tree
        $tree.Nodes.Clear()
        $node = New-FileTreeNode -Path $Path -Name $Path -Directory $true -Checked $false
        [void]$tree.Nodes.Add($node)
        $Context.Controls.Source.Text = $Path
    }
    finally { $Context.UpdatingTree = $false }
}


function Show-CopyPlan {
    param($Context, $Plan)
    $lines = New-Object 'System.Collections.Generic.List[string]'
    $lines.Add(('Files selected: {0:N0} | Folders: {1:N0} | Size: {2:N0} bytes' -f $Plan.Files.Count, $Plan.Directories.Count, $Plan.Bytes))
    $lines.Add(('Policy: {0}' -f $Context.Controls.Policy.SelectedItem))
    $lines.Add('')
    foreach ($issue in $Plan.Issues) { $lines.Add($issue) }
    foreach ($entry in $Plan.Files) { $lines.Add(('{0} -> {1}' -f $entry.Source, $entry.Destination)) }
    $Context.Controls.Details.Lines = $lines.ToArray()
}


function Set-CopyBusy {
    param($Context, [bool]$Busy)
    $Context.Busy = $Busy
    $Context.Controls.Body.Enabled = -not $Busy
    $Context.Controls.Copy.Enabled = -not $Busy
    $Context.Controls.Preview.Enabled = -not $Busy
    $Context.Controls.Open.Enabled = -not $Busy
    $Context.Controls.Close.Enabled = -not $Busy
    $Context.Controls.Cancel.Enabled = $Busy
}


function Show-CopyResults {
    param($Context, [string]$Message)
    $Context.Timer.Stop()
    $summary = '{0} Copied: {1}; skipped: {2}; failed: {3}; bytes copied: {4:N0}.' -f $Message, $Context.Copied, $Context.Skipped, $Context.Failed, $Context.BytesCopied
    $Context.Controls.Status.Text = $summary
    $Context.Controls.Details.Text = $summary + [Environment]::NewLine + ($Context.Issues -join [Environment]::NewLine)
    Set-CopyBusy -Context $Context -Busy $false
}


# ==================================================
# MAIN APPLICATION
# ==================================================

function Main {
    $form = $null
    $fonts = $null
    $timer = $null
    $ctx = $null
    try {
        foreach ($assembly in $ASSEMBLIES) { Add-Type -AssemblyName $assembly -ErrorAction Stop }
        foreach ($module in $MODULES) {
            $modulePath = Join-Path $ROOT $module
            Import-Module -Name $modulePath -Force -ErrorAction Stop
        }
        $config = Read-ApplicationConfig -Path $CONFIG_PATH
        Test-ApplicationConfig -Config $config
        $fonts = New-GuiFonts -Settings $config.fonts
        $colours = ConvertTo-GuiColours -Settings $config.colours
        $form = New-GuiForm -Settings $config.window -Font $fonts.Normal -Background $colours.background -Foreground $colours.foreground
        $controls = New-ApplicationControls -Config $config -Fonts $fonts -Colours $colours -Form $form
        $timer = New-Object System.Windows.Forms.Timer
        $timer.Interval = $config.copy.timer_interval_ms
        $ctx = @{ Form = $form; Controls = $controls; Timer = $timer; Config = $config; Busy = $false; UpdatingTree = $false; Transfer = $null; Buffer = [byte[]]::new([int]$config.copy.chunk_bytes) }
        $form.Tag = $ctx
        # TREE EVENTS
        $controls.Tree.Add_BeforeExpand({
            param($sender, $eventArgs)
            $ctx = $sender.FindForm().Tag
            $node = $eventArgs.Node
            if ($node.Nodes.Count -ne 1 -or $null -ne $node.Nodes[0].Tag) { return }
            try {
                Assert-SafePath -Path $node.Tag
                $children = Get-TreeChildren -Node $node
                $ctx.UpdatingTree = $true
                $node.Nodes.Clear()
                foreach ($child in $children) {
                    $newNode = New-FileTreeNode -Path $child.Path -Name $child.Name -Directory $child.Directory -Checked $node.Checked
                    [void]$node.Nodes.Add($newNode)
                }
            }
            catch {
                $eventArgs.Cancel = $true
                $ctx.Controls.Status.Text = $_.Exception.Message
            }
            finally { $ctx.UpdatingTree = $false }
        })
        $controls.Tree.Add_AfterCheck({
            param($sender, $eventArgs)
            $ctx = $sender.FindForm().Tag
            if ($ctx.UpdatingTree) { return }
            $ctx.UpdatingTree = $true
            try {
                $descendants = Get-TreeDescendants -Node $eventArgs.Node
                foreach ($child in $descendants) { $child.Checked = $eventArgs.Node.Checked }
                $ctx.Controls.Status.Text = 'Selection changed. Preview before copying.'
            }
            finally { $ctx.UpdatingTree = $false }
        })
        $controls.SelectAll.Add_Click({
            param($sender, $eventArgs)
            $ctx = $sender.FindForm().Tag
            foreach ($node in $ctx.Controls.Tree.Nodes) {
                $node.Checked = $true
                $descendants = Get-TreeDescendants -Node $node
                foreach ($child in $descendants) { $child.Checked = $true }
            }
        })
        $controls.ClearAll.Add_Click({
            param($sender, $eventArgs)
            $ctx = $sender.FindForm().Tag
            foreach ($node in $ctx.Controls.Tree.Nodes) {
                $node.Checked = $false
                $descendants = Get-TreeDescendants -Node $node
                foreach ($child in $descendants) { $child.Checked = $false }
            }
        })
        # DIRECTORY SELECTION
        $controls.SourceBrowse.Add_Click({
            param($sender, $eventArgs)
            $ctx = $sender.FindForm().Tag
            try {
                $path = Show-FolderDialog -Owner $ctx.Form -Path $ctx.Controls.Source.Text -AllowNew $false
                if ($path) {
                    $resolved = Resolve-DirectoryPath -Path $path
                    Assert-SafePath -Path $resolved
                    Set-SourceTree -Context $ctx -Path $resolved
                    $ctx.Controls.Status.Text = 'Select files and folders.'
                }
            }
            catch { $ctx.Controls.Status.Text = $_.Exception.Message }
        })
        $destinationHandler = {
            param($sender, $eventArgs)
            $ctx = $sender.FindForm().Tag
            try {
                $path = Show-FolderDialog -Owner $ctx.Form -Path $ctx.Controls.Destination.Text -AllowNew $true
                if ($path) {
                    $resolved = Resolve-DirectoryPath -Path $path
                    Assert-SafePath -Path $resolved
                    $ctx.Controls.Destination.Text = $resolved
                    $ctx.Controls.Status.Text = 'Destination selected.'
                }
            }
            catch { $ctx.Controls.Status.Text = $_.Exception.Message }
        }
        $controls.DestinationBrowse.Add_Click($destinationHandler)
        $controls.NewFolder.Add_Click($destinationHandler)
        # PREVIEW AND COPY PREPARATION
        $prepareHandler = {
            param($sender, $eventArgs)
            $ctx = $sender.FindForm().Tag
            $controls = $ctx.Controls
            try {
                $source = Resolve-DirectoryPath -Path $controls.Source.Text
                $destination = Resolve-DirectoryPath -Path $controls.Destination.Text
                Assert-SafePath -Path $source
                Assert-SafePath -Path $destination
                Test-DirectoryPaths -Source $source -Destination $destination
                $selection = Get-TreeSelection -Tree $controls.Tree
                $controls.Status.Text = 'Preparing copy list...'
                $ctx.Form.Refresh()
                $plan = Get-CopyPlan -Source $source -Destination $destination -Selection $selection
                Show-CopyPlan -Context $ctx -Plan $plan
                if ($plan.Files.Count -eq 0 -and $plan.Directories.Count -eq 0) { throw 'No copyable files or folders selected.' }
                $controls.Status.Text = 'Preview ready.'
                if ($sender -eq $controls.Preview) { return }
                $message = 'Copy {0:N0} files and {1:N0} folders ({2:N0} bytes) to {3}? Policy: {4}.' -f $plan.Files.Count, $plan.Directories.Count, $plan.Bytes, $destination, $controls.Policy.SelectedItem
                try {
                    $driveRoot = [IO.Path]::GetPathRoot($destination)
                    $drive = New-Object IO.DriveInfo($driveRoot)
                    if ($drive.AvailableFreeSpace -lt $plan.Bytes) { $message += "`r`nWarning: free space is less than total selected size (before skips)." }
                }
                catch { $message += "`r`nAvailable disk space could not be determined." }
                $confirmed = Confirm-GuiOperation -Owner $ctx.Form -Title $ctx.Form.Text -Message $message
                if (-not $confirmed) { return }
                $ctx.Plan = $plan
                $ctx.Index = 0
                $ctx.DirectoryIndex = 0
                $ctx.Copied = 0
                $ctx.Skipped = 0
                $ctx.Failed = 0
                $ctx.BytesCopied = [long]0
                $ctx.Issues = New-Object 'System.Collections.Generic.List[string]'
                foreach ($issue in $plan.Issues) { $ctx.Issues.Add($issue) }
                $ctx.Policy = [string]$controls.Policy.SelectedItem
                $ctx.Verify = $controls.Verify.Checked
                $controls.Progress.Value = 0
                Set-CopyBusy -Context $ctx -Busy $true
                $ctx.Timer.Start()
            }
            catch {
                $controls.Status.Text = $_.Exception.Message
                Show-GuiMessage -Owner $ctx.Form -Title $ctx.Form.Text -Message $_.Exception.Message -Icon Warning
            }
        }
        $controls.Preview.Add_Click($prepareHandler)
        $controls.Copy.Add_Click($prepareHandler)
        # COPY EXECUTION
        $timer.Tag = $ctx
        $timer.Add_Tick({
            param($sender, $eventArgs)
            $ctx = $sender.Tag
            $sender.Stop()
            try {
                if ($ctx.DirectoryIndex -lt $ctx.Plan.Directories.Count) {
                    $directory = $ctx.Plan.Directories[$ctx.DirectoryIndex]
                    try {
                        Assert-SafePath -Path $directory
                        [void][IO.Directory]::CreateDirectory($directory)
                    }
                    catch { $ctx.Issues.Add("${directory}: $($_.Exception.Message)"); $ctx.Failed++ }
                    $ctx.DirectoryIndex++
                }
                elseif ($ctx.Index -ge $ctx.Plan.Files.Count) {
                    $ctx.Controls.Progress.Value = 100
                    Show-CopyResults -Context $ctx -Message 'Completed.'
                }
                else {
                    $entry = $ctx.Plan.Files[$ctx.Index]
                    $ctx.Controls.Status.Text = 'Copying: ' + $entry.Source
                    try {
                        if ($null -eq $ctx.Transfer) {
                            Assert-SafePath -Path $entry.Source
                            Assert-SafePath -Path $entry.Destination
                            $decision = Get-CopyDecision -Entry $entry -Policy $ctx.Policy
                            if ($decision -eq 'Skip') {
                                $ctx.Skipped++
                                $ctx.Index++
                            }
                            else { $ctx.Transfer = New-CopyTransfer -Entry $entry -Decision $decision }
                        }
                        else {
                            $count = Copy-TransferChunk -Transfer $ctx.Transfer -Buffer $ctx.Buffer
                            if ($count -eq 0) {
                                Assert-SafePath -Path $entry.Destination
                                Complete-CopyTransfer -Transfer $ctx.Transfer -VerifyHash $ctx.Verify
                                $ctx.Transfer = $null
                                $ctx.Copied++
                                $ctx.BytesCopied += $entry.Length
                                $ctx.Index++
                            }
                        }
                    }
                    catch {
                        $ctx.Issues.Add("$($entry.Source): $($_.Exception.Message)")
                        if ($ctx.Transfer) {
                            try { Remove-CopyTransfer -Transfer $ctx.Transfer }
                            catch { $ctx.Issues.Add($_.Exception.Message) }
                            $ctx.Transfer = $null
                        }
                        $ctx.Failed++
                        $ctx.Index++
                    }
                    $ctx.Controls.Progress.Value = [int](100 * $ctx.Index / $ctx.Plan.Files.Count)
                }
            }
            catch {
                $ctx.Issues.Add($_.Exception.Message)
                if ($ctx.Transfer) {
                    try { Remove-CopyTransfer -Transfer $ctx.Transfer } catch { $ctx.Issues.Add($_.Exception.Message) }
                    $ctx.Transfer = $null
                }
                Show-CopyResults -Context $ctx -Message 'Stopped due to error.'
            }
            finally { if ($ctx.Busy) { $sender.Start() } }
        })
        $controls.Cancel.Add_Click({
            param($sender, $eventArgs)
            $ctx = $sender.FindForm().Tag
            $ctx.Timer.Stop()
            if ($ctx.Transfer) {
                try { Remove-CopyTransfer -Transfer $ctx.Transfer } catch { $ctx.Issues.Add($_.Exception.Message) }
                $ctx.Transfer = $null
            }
            Show-CopyResults -Context $ctx -Message 'Cancelled.'
        })
        $controls.Open.Add_Click({
            param($sender, $eventArgs)
            $ctx = $sender.FindForm().Tag
            try {
                $path = Resolve-DirectoryPath -Path $ctx.Controls.Destination.Text
                Start-Process -FilePath $path -ErrorAction Stop
            }
            catch { $ctx.Controls.Status.Text = $_.Exception.Message }
        })
        $controls.Close.Add_Click({ param($sender, $eventArgs) $sender.FindForm().Close() })
        $form.Add_FormClosing({ param($sender, $eventArgs) if ($sender.Tag.Busy) { $eventArgs.Cancel = $true } })
        # INITIALISATION
        try {
            $source = Resolve-DirectoryPath -Path $config.source.location
            Assert-SafePath -Path $source
            Set-SourceTree -Context $ctx -Path $source
        }
        catch { $controls.Status.Text = 'Browse to a source folder.' }
        try {
            $destination = Resolve-DirectoryPath -Path $config.destination.location
            Assert-SafePath -Path $destination
            $controls.Destination.Text = $destination
        }
        catch { $controls.Status.Text = 'Browse to a destination folder.' }
        # DISPLAY APPLICATION
        [void]$form.ShowDialog()
    }
    catch {
        if ('System.Windows.Forms.MessageBox' -as [type]) {
            [void][System.Windows.Forms.MessageBox]::Show($_.Exception.Message, 'Application Error', 'OK', 'Error')
        }
        else { Write-Error $_.Exception.Message }
    }
    finally {
        if ($timer) { $timer.Stop(); $timer.Tag = $null; $timer.Dispose() }
        if ($ctx -and $ctx.Transfer) { Remove-CopyTransfer -Transfer $ctx.Transfer }
        if ($form) { $form.Tag = $null; $form.Dispose() }
        if ($fonts) { foreach ($font in $fonts.Values) { $font.Dispose() } }
    }
}


# ==================================================
# EXECUTION
# ==================================================

Main
