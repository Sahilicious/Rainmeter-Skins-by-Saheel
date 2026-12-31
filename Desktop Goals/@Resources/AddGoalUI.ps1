# AddGoalUI.ps1
# Sleek dark Add-Goal popup for Desktop Goals Rainmeter widget.
# Both "Add" and "Cancel" buttons work with mouse clicks AND Enter / Esc keys.

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

[System.Windows.Forms.Application]::EnableVisualStyles()

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$skinDir = Split-Path -Parent $scriptDir
$tasksFile = Join-Path $skinDir "tasks.txt"
$rmIni = Join-Path $env:APPDATA "Rainmeter\Rainmeter.ini"
$rmExe = "C:\Program Files\Rainmeter\Rainmeter.exe"

# Read widget position from Rainmeter.ini so popup opens right near the widget
$posX = 40
$posY = 60
if (Test-Path $rmIni) {
    $inSection = $false
    foreach ($line in Get-Content $rmIni) {
        if ($line -match '^\[Desktop Goals\]') { $inSection = $true; continue }
        if ($inSection -and $line -match '^\[') { break }
        if ($inSection) {
            if ($line -match '^WindowX=(-?\d+)') { $posX = [int]$matches[1] }
            if ($line -match '^WindowY=(-?\d+)') { $posY = [int]$matches[1] }
        }
    }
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

# Colors
$bgForm   = [System.Drawing.Color]::FromArgb(18, 24, 36)
$bgInput  = [System.Drawing.Color]::FromArgb(30, 41, 59)
$borderC  = [System.Drawing.Color]::FromArgb(71, 85, 105)
$fgMain   = [System.Drawing.Color]::FromArgb(248, 250, 252)
$fgMuted  = [System.Drawing.Color]::FromArgb(148, 163, 184)
$accent   = [System.Drawing.Color]::FromArgb(34, 197, 94)
$accentDk = [System.Drawing.Color]::FromArgb(15, 23, 42)
$btnGray  = [System.Drawing.Color]::FromArgb(51, 65, 85)
$errColor = [System.Drawing.Color]::FromArgb(248, 113, 113)

$form = New-Object System.Windows.Forms.Form
$form.Text = "Add Study Goal"
$form.FormBorderStyle = [System.Windows.Forms.FormBorderStyle]::None
$form.StartPosition = [System.Windows.Forms.FormStartPosition]::Manual
$form.ClientSize = New-Object System.Drawing.Size(340, 178)
$form.BackColor = $bgForm
$form.ForeColor = $fgMain
$form.TopMost = $true
$form.KeyPreview = $true
$form.ShowInTaskbar = $false

# Keep popup inside screen bounds
$screen = [System.Windows.Forms.Screen]::FromPoint((New-Object System.Drawing.Point([Math]::Max(0,$posX), [Math]::Max(0,$posY)))).WorkingArea
$targetX = [Math]::Max($screen.Left + 10, [Math]::Min($posX + 10, $screen.Right - $form.Width - 10))
$targetY = [Math]::Max($screen.Top + 10, [Math]::Min($posY + 46, $screen.Bottom - $form.Height - 10))
$form.Location = New-Object System.Drawing.Point($targetX, $targetY)

# Subtle border
$form.Add_Paint({
    param($s, $e)
    $pen = New-Object System.Drawing.Pen($borderC, 1)
    $e.Graphics.DrawRectangle($pen, 0, 0, $s.ClientSize.Width - 1, $s.ClientSize.Height - 1)
    $pen.Dispose()
})

# Header label
$lblTitle = New-Object System.Windows.Forms.Label
$lblTitle.Text = "Add New Goal"
$lblTitle.Font = New-Object System.Drawing.Font("Segoe UI", 10.5, [System.Drawing.FontStyle]::Bold)
$lblTitle.ForeColor = $fgMain
$lblTitle.Location = New-Object System.Drawing.Point(16, 12)
$lblTitle.AutoSize = $true
$form.Controls.Add($lblTitle)

# Topic label & box
$lblTopic = New-Object System.Windows.Forms.Label
$lblTopic.Text = "Study topic"
$lblTopic.Font = New-Object System.Drawing.Font("Segoe UI", 8.5)
$lblTopic.ForeColor = $fgMuted
$lblTopic.Location = New-Object System.Drawing.Point(16, 36)
$lblTopic.AutoSize = $true
$form.Controls.Add($lblTopic)

$txtTopic = New-Object System.Windows.Forms.TextBox
$txtTopic.Font = New-Object System.Drawing.Font("Segoe UI", 10)
$txtTopic.BackColor = $bgInput
$txtTopic.ForeColor = $fgMain
$txtTopic.BorderStyle = [System.Windows.Forms.BorderStyle]::FixedSingle
$txtTopic.Location = New-Object System.Drawing.Point(16, 56)
$txtTopic.Size = New-Object System.Drawing.Size(308, 26)
$form.Controls.Add($txtTopic)

# Time label & box
$lblTime = New-Object System.Windows.Forms.Label
$lblTime.Text = "Time slot (optional, e.g. 19:00-20:00 or 8pm-9pm)"
$lblTime.Font = New-Object System.Drawing.Font("Segoe UI", 8.5)
$lblTime.ForeColor = $fgMuted
$lblTime.Location = New-Object System.Drawing.Point(16, 88)
$lblTime.AutoSize = $true
$form.Controls.Add($lblTime)

$txtTime = New-Object System.Windows.Forms.TextBox
$txtTime.Font = New-Object System.Drawing.Font("Segoe UI", 9.5)
$txtTime.BackColor = $bgInput
$txtTime.ForeColor = $fgMain
$txtTime.BorderStyle = [System.Windows.Forms.BorderStyle]::FixedSingle
$txtTime.Location = New-Object System.Drawing.Point(16, 106)
$txtTime.Size = New-Object System.Drawing.Size(170, 24)
$form.Controls.Add($txtTime)

# Validation label
$lblErr = New-Object System.Windows.Forms.Label
$lblErr.Text = ""
$lblErr.Font = New-Object System.Drawing.Font("Segoe UI", 8)
$lblErr.ForeColor = $errColor
$lblErr.Location = New-Object System.Drawing.Point(192, 110)
$lblErr.Size = New-Object System.Drawing.Size(134, 20)
$form.Controls.Add($lblErr)

# Add button (mouse clickable + Enter key)
$btnAdd = New-Object System.Windows.Forms.Button
$btnAdd.Text = "Add"
$btnAdd.Font = New-Object System.Drawing.Font("Segoe UI", 9.5, [System.Drawing.FontStyle]::Bold)
$btnAdd.BackColor = $accent
$btnAdd.ForeColor = $accentDk
$btnAdd.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
$btnAdd.FlatAppearance.BorderSize = 0
$btnAdd.Cursor = [System.Windows.Forms.Cursors]::Hand
$btnAdd.Location = New-Object System.Drawing.Point(144, 138)
$btnAdd.Size = New-Object System.Drawing.Size(86, 28)
$form.Controls.Add($btnAdd)

# Cancel button (mouse clickable + Esc key)
$btnCancel = New-Object System.Windows.Forms.Button
$btnCancel.Text = "Cancel"
$btnCancel.Font = New-Object System.Drawing.Font("Segoe UI", 9.5)
$btnCancel.BackColor = $btnGray
$btnCancel.ForeColor = $fgMain
$btnCancel.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
$btnCancel.FlatAppearance.BorderSize = 0
$btnCancel.Cursor = [System.Windows.Forms.Cursors]::Hand
$btnCancel.Location = New-Object System.Drawing.Point(238, 138)
$btnCancel.Size = New-Object System.Drawing.Size(86, 28)
$form.Controls.Add($btnCancel)

$btnAdd.Add_Click({
    $topic = $txtTopic.Text.Trim()
    $rawTime = $txtTime.Text.Trim()

    # Also allow typing "19:00-20:00 | Topic" directly inside the topic box
    if (-not $rawTime -and $topic -match '^([^|]+)\|(.+)$') {
        $maybeSlot = Normalize-TimeSlot $matches[1]
        if ($null -ne $maybeSlot) {
            $rawTime = $matches[1].Trim()
            $topic = $matches[2].Trim()
        }
    }

    if (-not $topic) {
        $lblErr.Text = "Enter a topic"
        $txtTopic.Focus()
        return
    }

    $slot = Normalize-TimeSlot $rawTime
    if ($null -eq $slot) {
        $lblErr.Text = "Invalid time"
        $txtTime.Focus()
        return
    }

    # Replace pipe inside topic so file format stays intact
    $safeTopic = $topic -replace '\|', '/'
    $entry = "0|$slot|$safeTopic"

    try {
        # Stage in %TEMP% and let Rainmeter.exe write tasks.txt (avoids Controlled Folder Access blocks)
        $tmpNew = Join-Path $env:TEMP "desktopgoals_newtask.txt"
        [System.IO.File]::WriteAllText($tmpNew, "$entry`n", (New-Object System.Text.UTF8Encoding $false))
        if (Test-Path $rmExe) {
            & $rmExe !CommandMeasure "MeasureDailyGoals" "AddTaskFromTemp()" "Desktop Goals" | Out-Null
        } else {
            $lblErr.Text = "Rainmeter not found"
            return
        }
    } catch {
        $lblErr.Text = "Could not save"
        return
    }
    $form.Close()
})

$btnCancel.Add_Click({
    $form.Close()
})

$form.AcceptButton = $btnAdd
$form.CancelButton = $btnCancel

$form.Add_Shown({
    $form.Activate()
    $txtTopic.Focus()
})

[void]$form.ShowDialog()
