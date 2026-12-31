# SettingsUI.ps1
# Full dark-themed Settings UI for the Desktop Goals Rainmeter widget.
# Manage goals (add/edit/delete/reset) and customize appearance & behavior with live apply.

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

[System.Windows.Forms.Application]::EnableVisualStyles()

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$skinDir = Split-Path -Parent $scriptDir
$tasksFile = Join-Path $skinDir "tasks.txt"
$settingsFile = Join-Path $scriptDir "settings.inc"
$rmExe = "C:\Program Files\Rainmeter\Rainmeter.exe"

# Defaults
$defaults = [ordered]@{
    Title          = "DAILY GOALS"
    Width          = "340"
    FontFace       = "Segoe UI"
    FontSize       = "10"
    TextColor      = "248,250,252,255"
    BgOpacity      = "0"
    ShowTime       = "1"
    ShowBadge      = "1"
    ShowDelete     = "1"
    ShowShadow     = "1"
    AutoDailyReset = "1"
    MaxVisible     = "10"
}

function Load-Settings {
    $cfg = [ordered]@{}
    foreach ($k in $defaults.Keys) { $cfg[$k] = $defaults[$k] }
    if (Test-Path $settingsFile) {
        foreach ($line in Get-Content $settingsFile) {
            if ($line -match '^\s*([A-Za-z0-9_]+)\s*=\s*(.*)$') {
                $k = $matches[1]
                $v = $matches[2].Trim()
                if ($cfg.Contains($k)) { $cfg[$k] = $v }
            }
        }
    }
    return $cfg
}

function Save-Settings($cfg) {
    $lines = @("[Variables]")
    foreach ($k in $defaults.Keys) {
        $lines += "$k=$($cfg[$k])"
    }
    $tmpSettings = Join-Path $env:TEMP "desktopgoals_settings.inc"
    [System.IO.File]::WriteAllLines($tmpSettings, $lines, (New-Object System.Text.UTF8Encoding $false))
}

function Convert-TimeToken([string]$raw) {
    $s = ($raw -replace '\s+', '').ToLower()
    if (-not $s) { return $null }
    $h = $null; $m = 0; $ampm = $null
    if ($s -match '^(\d{1,2}):(\d{2})([ap]m?)$') {
        $h = [int]$matches[1]; $m = [int]$matches[2]; $ampm = $matches[3]
    } elseif ($s -match '^(\d{1,2}):(\d{2})$') {
        $h = [int]$matches[1]; $m = [int]$matches[2]
    } elseif ($s -match '^(\d{1,2})([ap]m?)$') {
        $h = [int]$matches[1]; $m = 0; $ampm = $matches[2]
    } else {
        return $null
    }
    if ($m -lt 0 -or $m -gt 59) { return $null }
    if ($ampm) {
        if ($h -lt 1 -or $h -gt 12) { return $null }
        if ($ampm.StartsWith('p') -and $h -ne 12) { $h += 12 }
        if ($ampm.StartsWith('a') -and $h -eq 12) { $h = 0 }
    } else {
        if ($h -lt 0 -or $h -gt 23) { return $null }
    }
    return ("{0:D2}:{1:D2}" -f $h, $m)
}

function Normalize-TimeSlot([string]$raw) {
    $s = $raw.Trim() -replace '[\u2013\u2014]', '-'
    if (-not $s) { return "" }
    if ($s -match '^([^-]+)-(.+)$') {
        $t1 = Convert-TimeToken $matches[1]
        $t2 = Convert-TimeToken $matches[2]
        if ($t1 -and $t2) { return "$t1-$t2" }
        return $null
    }
    $tSingle = Convert-TimeToken $s
    if ($tSingle) { return $tSingle }
    return $null
}

function Load-TasksList {
    $list = New-Object System.Collections.ArrayList
    if (-not (Test-Path $tasksFile)) { return $list }
    foreach ($line in Get-Content $tasksFile) {
        $s = $line.Trim()
        if (-not $s -or $s.StartsWith('#') -or $s.StartsWith(';')) { continue }
        if ($s -match '^([01])\|([^|]*)\|(.+)$') {
            [void]$list.Add([PSCustomObject]@{
                Done  = ($matches[1] -eq '1')
                Time  = $matches[2].Trim()
                Topic = $matches[3].Trim()
            })
        } elseif ($s -match '^([01])\|(.+)$') {
            [void]$list.Add([PSCustomObject]@{
                Done  = ($matches[1] -eq '1')
                Time  = ""
                Topic = $matches[2].Trim()
            })
        } else {
            [void]$list.Add([PSCustomObject]@{
                Done  = $false
                Time  = ""
                Topic = $s
            })
        }
    }
    return $list
}

function Save-TasksList($list) {
    $lines = @(
        "# Daily Study Goals format: done|HH:MM-HH:MM|Topic",
        "# done: 0 = pending, 1 = completed (click any row to toggle)",
        "# Time range is optional (24h like 09:00-10:30 or 12h like 7pm-8:30pm)"
    )
    foreach ($t in $list) {
        $flag = if ($t.Done) { "1" } else { "0" }
        $safeTopic = ($t.Topic.Trim() -replace '\|', '/')
        $slot = $t.Time.Trim()
        $lines += "$flag|$slot|$safeTopic"
    }
    $tmpTasks = Join-Path $env:TEMP "desktopgoals_tasks.txt"
    [System.IO.File]::WriteAllLines($tmpTasks, $lines, (New-Object System.Text.UTF8Encoding $false))
}

function Parse-RgbaColor([string]$str) {
    $parts = $str -split ','
    if ($parts.Count -ge 3) {
        try {
            $r = [Math]::Max(0, [Math]::Min(255, [int]$parts[0].Trim()))
            $g = [Math]::Max(0, [Math]::Min(255, [int]$parts[1].Trim()))
            $b = [Math]::Max(0, [Math]::Min(255, [int]$parts[2].Trim()))
            return [System.Drawing.Color]::FromArgb($r, $g, $b)
        } catch {}
    }
    return [System.Drawing.Color]::FromArgb(248, 250, 252)
}

function Refresh-Rainmeter {
    if (Test-Path $rmExe) {
        & $rmExe !CommandMeasure "MeasureDailyGoals" "ApplyAllFromTemp()" "Desktop Goals" | Out-Null
    }
}

# Theme colors
$bgForm   = [System.Drawing.Color]::FromArgb(15, 21, 32)
$bgPanel  = [System.Drawing.Color]::FromArgb(22, 30, 44)
$bgInput  = [System.Drawing.Color]::FromArgb(30, 41, 59)
$fgMain   = [System.Drawing.Color]::FromArgb(248, 250, 252)
$fgMuted  = [System.Drawing.Color]::FromArgb(148, 163, 184)
$accent   = [System.Drawing.Color]::FromArgb(59, 130, 246)
$green    = [System.Drawing.Color]::FromArgb(34, 197, 94)
$red      = [System.Drawing.Color]::FromArgb(239, 68, 68)
$btnGray  = [System.Drawing.Color]::FromArgb(51, 65, 85)
$darkInk  = [System.Drawing.Color]::FromArgb(15, 23, 42)

$cfg = Load-Settings
$tasks = Load-TasksList
$script:selectedTextColor = Parse-RgbaColor $cfg.TextColor

$form = New-Object System.Windows.Forms.Form
$form.Text = "Desktop Goals Settings"
$form.StartPosition = [System.Windows.Forms.FormStartPosition]::CenterScreen
$form.ClientSize = New-Object System.Drawing.Size(560, 470)
$form.FormBorderStyle = [System.Windows.Forms.FormBorderStyle]::FixedDialog
$form.MaximizeBox = $false
$form.BackColor = $bgForm
$form.ForeColor = $fgMain
$form.Font = New-Object System.Drawing.Font("Segoe UI", 9.5)

# Top Header
$lblHeader = New-Object System.Windows.Forms.Label
$lblHeader.Text = "Desktop Goals Settings"
$lblHeader.Font = New-Object System.Drawing.Font("Segoe UI", 13, [System.Drawing.FontStyle]::Bold)
$lblHeader.ForeColor = $fgMain
$lblHeader.Location = New-Object System.Drawing.Point(18, 14)
$lblHeader.AutoSize = $true
$form.Controls.Add($lblHeader)

$lblSub = New-Object System.Windows.Forms.Label
$lblSub.Text = "Edit your study goals and widget appearance"
$lblSub.Font = New-Object System.Drawing.Font("Segoe UI", 8.5)
$lblSub.ForeColor = $fgMuted
$lblSub.Location = New-Object System.Drawing.Point(20, 40)
$lblSub.AutoSize = $true
$form.Controls.Add($lblSub)

# Tabs
$tabs = New-Object System.Windows.Forms.TabControl
$tabs.Location = New-Object System.Drawing.Point(16, 62)
$tabs.Size = New-Object System.Drawing.Size(528, 350)
$form.Controls.Add($tabs)

# ==========================================
# TAB 1: GOALS
# ==========================================
$tabGoals = New-Object System.Windows.Forms.TabPage
$tabGoals.Text = "  Goals  "
$tabGoals.BackColor = $bgPanel
$tabGoals.ForeColor = $fgMain
$tabs.TabPages.Add($tabGoals)

$lvGoals = New-Object System.Windows.Forms.ListView
$lvGoals.Location = New-Object System.Drawing.Point(14, 14)
$lvGoals.Size = New-Object System.Drawing.Size(492, 186)
$lvGoals.View = [System.Windows.Forms.View]::Details
$lvGoals.FullRowSelect = $true
$lvGoals.CheckBoxes = $true
$lvGoals.GridLines = $false
$lvGoals.HideSelection = $false
$lvGoals.BackColor = $bgInput
$lvGoals.ForeColor = $fgMain
$lvGoals.BorderStyle = [System.Windows.Forms.BorderStyle]::FixedSingle
[void]$lvGoals.Columns.Add("Done", 52)
[void]$lvGoals.Columns.Add("Time Slot", 110)
[void]$lvGoals.Columns.Add("Study Topic", 306)
$tabGoals.Controls.Add($lvGoals)

$script:suppressCheck = $false
function Populate-ListView {
    $script:suppressCheck = $true
    $lvGoals.Items.Clear()
    foreach ($t in $tasks) {
        $item = New-Object System.Windows.Forms.ListViewItem("")
        $item.Checked = [bool]$t.Done
        [void]$item.SubItems.Add($(if ($t.Time) { $t.Time } else { "Anytime" }))
        [void]$item.SubItems.Add($t.Topic)
        [void]$lvGoals.Items.Add($item)
    }
    $script:suppressCheck = $false
}
Populate-ListView

# Editor panel inside Goals tab
$lblGT = New-Object System.Windows.Forms.Label
$lblGT.Text = "Topic"
$lblGT.ForeColor = $fgMuted
$lblGT.Location = New-Object System.Drawing.Point(14, 207)
$lblGT.AutoSize = $true
$tabGoals.Controls.Add($lblGT)

$txtGoalTopic = New-Object System.Windows.Forms.TextBox
$txtGoalTopic.BackColor = $bgInput
$txtGoalTopic.ForeColor = $fgMain
$txtGoalTopic.BorderStyle = [System.Windows.Forms.BorderStyle]::FixedSingle
$txtGoalTopic.Location = New-Object System.Drawing.Point(14, 230)
$txtGoalTopic.Size = New-Object System.Drawing.Size(316, 25)
$tabGoals.Controls.Add($txtGoalTopic)

$lblGTime = New-Object System.Windows.Forms.Label
$lblGTime.Text = "Time (e.g. 19:00-20:00)"
$lblGTime.ForeColor = $fgMuted
$lblGTime.Location = New-Object System.Drawing.Point(342, 207)
$lblGTime.AutoSize = $true
$tabGoals.Controls.Add($lblGTime)

$txtGoalTime = New-Object System.Windows.Forms.TextBox
$txtGoalTime.BackColor = $bgInput
$txtGoalTime.ForeColor = $fgMain
$txtGoalTime.BorderStyle = [System.Windows.Forms.BorderStyle]::FixedSingle
$txtGoalTime.Location = New-Object System.Drawing.Point(342, 230)
$txtGoalTime.Size = New-Object System.Drawing.Size(164, 25)
$tabGoals.Controls.Add($txtGoalTime)

$lblGoalMsg = New-Object System.Windows.Forms.Label
$lblGoalMsg.Text = ""
$lblGoalMsg.ForeColor = [System.Drawing.Color]::FromArgb(248, 113, 113)
$lblGoalMsg.Font = New-Object System.Drawing.Font("Segoe UI", 8.5)
$lblGoalMsg.Location = New-Object System.Drawing.Point(14, 296)
$lblGoalMsg.Size = New-Object System.Drawing.Size(300, 18)
$tabGoals.Controls.Add($lblGoalMsg)

function Make-Btn($text, $x, $y, $w, $bg, $fg) {
    $b = New-Object System.Windows.Forms.Button
    $b.Text = $text
    $b.Location = New-Object System.Drawing.Point($x, $y)
    $b.Size = New-Object System.Drawing.Size($w, 28)
    $b.BackColor = $bg
    $b.ForeColor = $fg
    $b.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
    $b.FlatAppearance.BorderSize = 0
    $b.Cursor = [System.Windows.Forms.Cursors]::Hand
    return $b
}

$btnGoalAdd    = Make-Btn "+ Add"     14  264 82 $green   $darkInk
$btnGoalUpdate = Make-Btn "Update"    102 264 82 $accent  $fgMain
$btnGoalDel    = Make-Btn "Delete"    190 264 82 $red     $fgMain
$btnGoalReset  = Make-Btn "Untick All" 290 264 96 $btnGray $fgMain
$btnGoalFile   = Make-Btn "Open .txt" 392 264 114 $btnGray $fgMain
$tabGoals.Controls.AddRange(@($btnGoalAdd, $btnGoalUpdate, $btnGoalDel, $btnGoalReset, $btnGoalFile))

$lvGoals.Add_SelectedIndexChanged({
    if ($lvGoals.SelectedIndices.Count -gt 0) {
        $i = $lvGoals.SelectedIndices[0]
        $txtGoalTopic.Text = $tasks[$i].Topic
        $txtGoalTime.Text = $tasks[$i].Time
        $lblGoalMsg.Text = ""
    }
})

$lvGoals.Add_ItemChecked({
    param($s, $e)
    if ($script:suppressCheck) { return }
    $i = $e.Item.Index
    if ($i -ge 0 -and $i -lt $tasks.Count) {
        $tasks[$i].Done = $e.Item.Checked
    }
})

$btnGoalAdd.Add_Click({
    $topic = $txtGoalTopic.Text.Trim()
    if (-not $topic) { $lblGoalMsg.Text = "Please enter a topic."; return }
    $slot = Normalize-TimeSlot $txtGoalTime.Text
    if ($null -eq $slot) { $lblGoalMsg.Text = "Invalid time (use e.g. 09:00-10:30 or 8pm-9pm)."; return }
    [void]$tasks.Add([PSCustomObject]@{ Done = $false; Time = $slot; Topic = ($topic -replace '\|','/') })
    Populate-ListView
    $txtGoalTopic.Clear()
    $txtGoalTime.Clear()
    $lblGoalMsg.Text = ""
})

$btnGoalUpdate.Add_Click({
    if ($lvGoals.SelectedIndices.Count -eq 0) { $lblGoalMsg.Text = "Select a goal first."; return }
    $i = $lvGoals.SelectedIndices[0]
    $topic = $txtGoalTopic.Text.Trim()
    if (-not $topic) { $lblGoalMsg.Text = "Topic cannot be empty."; return }
    $slot = Normalize-TimeSlot $txtGoalTime.Text
    if ($null -eq $slot) { $lblGoalMsg.Text = "Invalid time format."; return }
    $tasks[$i].Topic = ($topic -replace '\|','/')
    $tasks[$i].Time = $slot
    Populate-ListView
    $lvGoals.Items[$i].Selected = $true
    $lblGoalMsg.Text = ""
})

$btnGoalDel.Add_Click({
    if ($lvGoals.SelectedIndices.Count -eq 0) { $lblGoalMsg.Text = "Select a goal to delete."; return }
    $i = $lvGoals.SelectedIndices[0]
    $tasks.RemoveAt($i)
    Populate-ListView
    $txtGoalTopic.Clear()
    $txtGoalTime.Clear()
    $lblGoalMsg.Text = ""
})

$btnGoalReset.Add_Click({
    foreach ($t in $tasks) { $t.Done = $false }
    Populate-ListView
})

$btnGoalFile.Add_Click({
    Save-TasksList $tasks
    Refresh-Rainmeter
    Start-Sleep -Milliseconds 250
    Start-Process notepad.exe -ArgumentList "`"$tasksFile`""
})

# ==========================================
# TAB 2: APPEARANCE & BEHAVIOR
# ==========================================
$tabApp = New-Object System.Windows.Forms.TabPage
$tabApp.Text = "  Appearance  "
$tabApp.BackColor = $bgPanel
$tabApp.ForeColor = $fgMain
$tabs.TabPages.Add($tabApp)

function Add-FieldLabel($text, $x, $y) {
    $l = New-Object System.Windows.Forms.Label
    $l.Text = $text
    $l.ForeColor = $fgMuted
    $l.Location = New-Object System.Drawing.Point($x, $y)
    $l.AutoSize = $true
    $tabApp.Controls.Add($l)
}

# Title
Add-FieldLabel "Widget Title" 18 18
$txtTitle = New-Object System.Windows.Forms.TextBox
$txtTitle.Text = $cfg.Title
$txtTitle.BackColor = $bgInput
$txtTitle.ForeColor = $fgMain
$txtTitle.BorderStyle = [System.Windows.Forms.BorderStyle]::FixedSingle
$txtTitle.Location = New-Object System.Drawing.Point(18, 38)
$txtTitle.Size = New-Object System.Drawing.Size(220, 25)
$tabApp.Controls.Add($txtTitle)

# Width
Add-FieldLabel "Width (px)" 264 18
$numWidth = New-Object System.Windows.Forms.NumericUpDown
$numWidth.Minimum = 240
$numWidth.Maximum = 600
$numWidth.Increment = 10
$numWidth.Value = [Math]::Max(240, [Math]::Min(600, [int]$cfg.Width))
$numWidth.BackColor = $bgInput
$numWidth.ForeColor = $fgMain
$numWidth.Location = New-Object System.Drawing.Point(264, 38)
$numWidth.Size = New-Object System.Drawing.Size(96, 25)
$tabApp.Controls.Add($numWidth)

# Max visible goals
Add-FieldLabel "Max Visible Goals" 384 18
$numMaxVis = New-Object System.Windows.Forms.NumericUpDown
$numMaxVis.Minimum = 3
$numMaxVis.Maximum = 10
$numMaxVis.Value = [Math]::Max(3, [Math]::Min(10, [int]$cfg.MaxVisible))
$numMaxVis.BackColor = $bgInput
$numMaxVis.ForeColor = $fgMain
$numMaxVis.Location = New-Object System.Drawing.Point(384, 38)
$numMaxVis.Size = New-Object System.Drawing.Size(110, 25)
$tabApp.Controls.Add($numMaxVis)

# Font family
Add-FieldLabel "Font" 18 76
$cmbFont = New-Object System.Windows.Forms.ComboBox
$cmbFont.DropDownStyle = [System.Windows.Forms.ComboBoxStyle]::DropDownList
$cmbFont.BackColor = $bgInput
$cmbFont.ForeColor = $fgMain
$cmbFont.Location = New-Object System.Drawing.Point(18, 96)
$cmbFont.Size = New-Object System.Drawing.Size(220, 25)
$fontChoices = @("Segoe UI", "Consolas", "Roboto", "Calibri", "Arial", "Verdana", "Trebuchet MS", "Bahnschrift")
$installed = (New-Object System.Drawing.Text.InstalledFontCollection).Families | ForEach-Object { $_.Name }
foreach ($f in $fontChoices) {
    if ($installed -contains $f) { [void]$cmbFont.Items.Add($f) }
}
if (-not $cmbFont.Items.Contains($cfg.FontFace)) { [void]$cmbFont.Items.Add($cfg.FontFace) }
$cmbFont.SelectedItem = $cfg.FontFace
$tabApp.Controls.Add($cmbFont)

# Font size
Add-FieldLabel "Topic Size" 264 76
$numFontSize = New-Object System.Windows.Forms.NumericUpDown
$numFontSize.Minimum = 8
$numFontSize.Maximum = 16
$numFontSize.Value = [Math]::Max(8, [Math]::Min(16, [int]$cfg.FontSize))
$numFontSize.BackColor = $bgInput
$numFontSize.ForeColor = $fgMain
$numFontSize.Location = New-Object System.Drawing.Point(264, 96)
$numFontSize.Size = New-Object System.Drawing.Size(96, 25)
$tabApp.Controls.Add($numFontSize)

# Text Color Picker
Add-FieldLabel "Text Color" 384 76
$btnColor = New-Object System.Windows.Forms.Button
$btnColor.Text = ""
$btnColor.BackColor = $script:selectedTextColor
$btnColor.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
$btnColor.FlatAppearance.BorderColor = [System.Drawing.Color]::FromArgb(148, 163, 184)
$btnColor.Cursor = [System.Windows.Forms.Cursors]::Hand
$btnColor.Location = New-Object System.Drawing.Point(384, 96)
$btnColor.Size = New-Object System.Drawing.Size(110, 25)
$btnColor.Add_Click({
    $cd = New-Object System.Windows.Forms.ColorDialog
    $cd.Color = $script:selectedTextColor
    $cd.FullOpen = $true
    if ($cd.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
        $script:selectedTextColor = $cd.Color
        $btnColor.BackColor = $cd.Color
    }
})
$tabApp.Controls.Add($btnColor)

# Background Opacity slider
$lblOpacity = New-Object System.Windows.Forms.Label
$lblOpacity.Text = "Background Opacity: $($cfg.BgOpacity) (0 = fully transparent)"
$lblOpacity.ForeColor = $fgMuted
$lblOpacity.Location = New-Object System.Drawing.Point(18, 138)
$lblOpacity.AutoSize = $true
$tabApp.Controls.Add($lblOpacity)

$trkOpacity = New-Object System.Windows.Forms.TrackBar
$trkOpacity.Minimum = 0
$trkOpacity.Maximum = 240
$trkOpacity.TickFrequency = 30
$trkOpacity.Value = [Math]::Max(0, [Math]::Min(240, [int]$cfg.BgOpacity))
$trkOpacity.Location = New-Object System.Drawing.Point(14, 158)
$trkOpacity.Size = New-Object System.Drawing.Size(486, 38)
$trkOpacity.BackColor = $bgPanel
$trkOpacity.Add_Scroll({
    $hint = if ($trkOpacity.Value -eq 0) { " (fully transparent)" } else { "" }
    $lblOpacity.Text = "Background Opacity: $($trkOpacity.Value)$hint"
})
$tabApp.Controls.Add($trkOpacity)

# Checkboxes
function Add-Toggle($text, $x, $y, $val) {
    $cb = New-Object System.Windows.Forms.CheckBox
    $cb.Text = $text
    $cb.Checked = ($val -ne "0")
    $cb.ForeColor = $fgMain
    $cb.Location = New-Object System.Drawing.Point($x, $y)
    $cb.AutoSize = $true
    $tabApp.Controls.Add($cb)
    return $cb
}

$cbShowTime   = Add-Toggle "Show time slots"               18  210 $cfg.ShowTime
$cbShowBadge  = Add-Toggle "Show status (NOW/DUE/DONE)"    230 210 $cfg.ShowBadge
$cbShowDelete = Add-Toggle "Show delete (x) button"        18  240 $cfg.ShowDelete
$cbShowShadow = Add-Toggle "Text shadow (for wallpaper)"   230 240 $cfg.ShowShadow
$cbAutoReset  = Add-Toggle "Auto-untick all goals daily"   18  270 $cfg.AutoDailyReset

# Footer Save / Reset Defaults / Close
$btnDefaults = Make-Btn "Reset Defaults" 16  424 120 $btnGray $fgMain
$btnSave     = Make-Btn "Save && Apply"   332 424 114 $green   $darkInk
$btnClose    = Make-Btn "Close"          454 424 90  $btnGray $fgMain
$btnSave.Font = New-Object System.Drawing.Font("Segoe UI", 9.5, [System.Drawing.FontStyle]::Bold)
$form.Controls.AddRange(@($btnDefaults, $btnSave, $btnClose))

$lblSaved = New-Object System.Windows.Forms.Label
$lblSaved.Text = ""
$lblSaved.ForeColor = $green
$lblSaved.Font = New-Object System.Drawing.Font("Segoe UI", 8.5, [System.Drawing.FontStyle]::Bold)
$lblSaved.Location = New-Object System.Drawing.Point(150, 430)
$lblSaved.AutoSize = $true
$form.Controls.Add($lblSaved)

$btnDefaults.Add_Click({
    $txtTitle.Text = $defaults.Title
    $numWidth.Value = [int]$defaults.Width
    $numMaxVis.Value = [int]$defaults.MaxVisible
    $cmbFont.SelectedItem = $defaults.FontFace
    $numFontSize.Value = [int]$defaults.FontSize
    $script:selectedTextColor = Parse-RgbaColor $defaults.TextColor
    $btnColor.BackColor = $script:selectedTextColor
    $trkOpacity.Value = [int]$defaults.BgOpacity
    $lblOpacity.Text = "Background Opacity: 0 (fully transparent)"
    $cbShowTime.Checked = $true
    $cbShowBadge.Checked = $true
    $cbShowDelete.Checked = $true
    $cbShowShadow.Checked = $true
    $cbAutoReset.Checked = $true
    $lblSaved.Text = "Defaults loaded (click Save & Apply)"
})

$btnSave.Add_Click({
    try {
        Save-TasksList $tasks
        $c = $script:selectedTextColor
        $newCfg = [ordered]@{
            Title          = $(if ($txtTitle.Text.Trim()) { $txtTitle.Text.Trim() } else { "DAILY GOALS" })
            Width          = [string][int]$numWidth.Value
            FontFace       = [string]$cmbFont.SelectedItem
            FontSize       = [string][int]$numFontSize.Value
            TextColor      = "$($c.R),$($c.G),$($c.B),255"
            BgOpacity      = [string][int]$trkOpacity.Value
            ShowTime       = $(if ($cbShowTime.Checked) { "1" } else { "0" })
            ShowBadge      = $(if ($cbShowBadge.Checked) { "1" } else { "0" })
            ShowDelete     = $(if ($cbShowDelete.Checked) { "1" } else { "0" })
            ShowShadow     = $(if ($cbShowShadow.Checked) { "1" } else { "0" })
            AutoDailyReset = $(if ($cbAutoReset.Checked) { "1" } else { "0" })
            MaxVisible     = [string][int]$numMaxVis.Value
        }
        Save-Settings $newCfg
        Refresh-Rainmeter
        $lblSaved.ForeColor = $green
        $lblSaved.Text = "Saved & applied!"
    } catch {
        $lblSaved.ForeColor = $red
        $lblSaved.Text = "Save error: $($_.Exception.Message)"
    }
})

$btnClose.Add_Click({ $form.Close() })

[void]$form.ShowDialog()
