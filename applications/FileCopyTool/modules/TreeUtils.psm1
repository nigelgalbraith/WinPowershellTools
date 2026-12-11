#requires -Version 5.1

# ==================================================
# DIRECTORY TREE CONSTRUCTION
# ==================================================

function New-FileTreeNode {
    param([string]$Path, [string]$Name, [bool]$Directory, [bool]$Checked)
    $node = New-Object System.Windows.Forms.TreeNode($Name)
    $node.Tag = $Path
    $node.Checked = $Checked
    if ($Directory) {
        [void]$node.Nodes.Add('Loading...')
    }
    return $node
}


function Get-TreeChildren {
    param([System.Windows.Forms.TreeNode]$Node)
    $children = New-Object 'System.Collections.Generic.List[object]'
    foreach ($item in (Get-ChildItem -LiteralPath $Node.Tag -Force -ErrorAction Stop | Sort-Object @{ Expression = 'PSIsContainer'; Descending = $true }, Name)) {
        if ($item.Attributes -band ([IO.FileAttributes]::ReparsePoint -bor [IO.FileAttributes]::Offline)) {
            continue
        }
        $children.Add([PSCustomObject]@{ Path = $item.FullName; Name = $item.Name; Directory = $item.PSIsContainer })
    }
    return ,$children
}


function Get-TreeSelection {
    param([System.Windows.Forms.TreeView]$Tree)
    $selection = @{}
    $pending = New-Object 'System.Collections.Generic.Stack[System.Windows.Forms.TreeNode]'
    foreach ($node in $Tree.Nodes) { $pending.Push($node) }
    while ($pending.Count -gt 0) {
        $node = $pending.Pop()
        if ($null -ne $node.Tag) {
            $selection[[string]$node.Tag] = $node.Checked
            foreach ($child in $node.Nodes) { $pending.Push($child) }
        }
    }
    return $selection
}


function Get-TreeDescendants {
    param([System.Windows.Forms.TreeNode]$Node)
    $pending = New-Object 'System.Collections.Generic.Stack[System.Windows.Forms.TreeNode]'
    $result = New-Object 'System.Collections.Generic.List[System.Windows.Forms.TreeNode]'
    foreach ($child in $Node.Nodes) { $pending.Push($child) }
    while ($pending.Count -gt 0) {
        $child = $pending.Pop()
        if ($null -ne $child.Tag) {
            $result.Add($child)
            foreach ($next in $child.Nodes) { $pending.Push($next) }
        }
    }
    return ,$result
}


Export-ModuleMember -Function @('New-FileTreeNode', 'Get-TreeChildren', 'Get-TreeSelection', 'Get-TreeDescendants')
