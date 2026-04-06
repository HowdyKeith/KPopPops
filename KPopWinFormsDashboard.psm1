# =====================================================================
# KPopWinFormsDashboard.psm1 v4000 - ENHANCED EDITION
# Beautiful WinForms Dashboard with animations and live updates
# =====================================================================

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

# ==================== SYSTEM TRAY ICON ====================
$Script:TrayIcon = $null
$Script:TrayMenu = $null

function Initialize-SystemTray {
    $Script:TrayIcon = New-Object System.Windows.Forms.NotifyIcon
    
    # Try to load icon (fallback to default)
    try {
        $iconPath = Join-Path $PSScriptRoot "mousse.ico"
        if (Test-Path $iconPath) {
            $Script:TrayIcon.Icon = New-Object System.Drawing.Icon($iconPath)
        } else {
            $Script:TrayIcon.Icon = [System.Drawing.SystemIcons]::Application
        }
    } catch {
        $Script:TrayIcon.Icon = [System.Drawing.SystemIcons]::Application
    }
    
    $Script:TrayIcon.Text = "KPop TMousse - Running"
    $Script:TrayIcon.Visible = $true
    
    # Context menu
    $Script:TrayMenu = New-Object System.Windows.Forms.ContextMenuStrip
    
    $menuFeedM1 = New-Object System.Windows.Forms.ToolStripMenuItem
    $menuFeedM1.Text = "Feed M1 🍔"
    $menuFeedM1.Add_Click({ Process-TMousseAction -TMousseID "M1" -action "FEED" })
    $Script:TrayMenu.Items.Add($menuFeedM1) | Out-Null
    
    $menuFeedM2 = New-Object System.Windows.Forms.ToolStripMenuItem
    $menuFeedM2.Text = "Feed M2 🍔"
    $menuFeedM2.Add_Click({ Process-TMousseAction -TMousseID "M2" -action "FEED" })
    $Script:TrayMenu.Items.Add($menuFeedM2) | Out-Null
    
    $Script:TrayMenu.Items.Add((New-Object System.Windows.Forms.ToolStripSeparator)) | Out-Null
    
    $menuShowDashboard = New-Object System.Windows.Forms.ToolStripMenuItem
    $menuShowDashboard.Text = "Show Dashboard"
    $menuShowDashboard.Add_Click({ Show-EnhancedDashboard })
    $Script:TrayMenu.Items.Add($menuShowDashboard) | Out-Null
    
    $menuStats = New-Object System.Windows.Forms.ToolStripMenuItem
    $menuStats.Text = "Show Stats"
    $menuStats.Add_Click({ Show-TMousseStats })
    $Script:TrayMenu.Items.Add($menuStats) | Out-Null
    
    $Script:TrayMenu.Items.Add((New-Object System.Windows.Forms.ToolStripSeparator)) | Out-Null
    
    $menuExit = New-Object System.Windows.Forms.ToolStripMenuItem
    $menuExit.Text = "Exit"
    $menuExit.Add_Click({
        $Script:TrayIcon.Visible = $false
        $Script:TrayIcon.Dispose()
        [System.Windows.Forms.Application]::Exit()
    })
    $Script:TrayMenu.Items.Add($menuExit) | Out-Null
    
    $Script:TrayIcon.ContextMenuStrip = $Script:TrayMenu
    
    # Double-click to show dashboard
    $Script:TrayIcon.Add_DoubleClick({ Show-EnhancedDashboard })
}

# ==================== CUSTOM CONTROLS ====================

function New-ProgressBar {
    param(
        [int]$X,
        [int]$Y,
        [int]$Width = 200,
        [int]$Height = 25,
        [int]$Value = 0,
        [string]$ForeColor = "Green"
    )
    
    $pb = New-Object System.Windows.Forms.ProgressBar
    $pb.Location = New-Object System.Drawing.Point($X, $Y)
    $pb.Size = New-Object System.Drawing.Size($Width, $Height)
    $pb.Minimum = 0
    $pb.Maximum = 100
    $pb.Value = [Math]::Min(100, [Math]::Max(0, $Value))
    $pb.Style = [System.Windows.Forms.ProgressBarStyle]::Continuous
    
    return $pb
}

function New-EmojiLabel {
    param(
        [int]$X,
        [int]$Y,
        [string]$Emoji = "😊",
        [int]$FontSize = 48
    )
    
    $lbl = New-Object System.Windows.Forms.Label
    $lbl.Location = New-Object System.Drawing.Point($X, $Y)
    $lbl.Size = New-Object System.Drawing.Size(80, 80)
    $lbl.Text = $Emoji
    $lbl.Font = New-Object System.Drawing.Font("Segoe UI Emoji", $FontSize, [System.Drawing.FontStyle]::Regular)
    $lbl.TextAlign = [System.Drawing.ContentAlignment]::MiddleCenter
    
    return $lbl
}

function New-StyledButton {
    param(
        [int]$X,
        [int]$Y,
        [string]$Text,
        [int]$Width = 100,
        [int]$Height = 35,
        [string]$BackColor = "#4CAF50"
    )
    
    $btn = New-Object System.Windows.Forms.Button
    $btn.Location = New-Object System.Drawing.Point($X, $Y)
    $btn.Size = New-Object System.Drawing.Size($Width, $Height)
    $btn.Text = $Text
    $btn.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
    $btn.BackColor = [System.Drawing.ColorTranslator]::FromHtml($BackColor)
    $btn.ForeColor = [System.Drawing.Color]::White
    $btn.Font = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Bold)
    $btn.Cursor = [System.Windows.Forms.Cursors]::Hand
    
    # Hover effect
    $btn.Add_MouseEnter({
        $this.BackColor = [System.Drawing.Color]::FromArgb(
            [Math]::Min(255, $this.BackColor.R + 20),
            [Math]::Min(255, $this.BackColor.G + 20),
            [Math]::Min(255, $this.BackColor.B + 20)
        )
    })
    $btn.Add_MouseLeave({
        $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml($BackColor)
    })
    
    return $btn
}

# ==================== ACHIEVEMENT DISPLAY ====================

function Show-AchievementPanel {
    param($Parent, [int]$X, [int]$Y)
    
    $panel = New-Object System.Windows.Forms.Panel
    $panel.Location = New-Object System.Drawing.Point($X, $Y)
    $panel.Size = New-Object System.Drawing.Size(580, 200)
    $panel.BorderStyle = [System.Windows.Forms.BorderStyle]::FixedSingle
    $panel.BackColor = [System.Drawing.Color]::White
    $panel.AutoScroll = $true
    
    $lblTitle = New-Object System.Windows.Forms.Label
    $lblTitle.Text = "🏆 Achievements"
    $lblTitle.Font = New-Object System.Drawing.Font("Segoe UI", 12, [System.Drawing.FontStyle]::Bold)
    $lblTitle.Location = New-Object System.Drawing.Point(10, 10)
    $lblTitle.Size = New-Object System.Drawing.Size(550, 25)
    $panel.Controls.Add($lblTitle)
    
    $yPos = 45
    foreach ($key in $Global:Achievements.Keys | Sort-Object) {
        $ach = $Global:Achievements[$key]
        
        $achPanel = New-Object System.Windows.Forms.Panel
        $achPanel.Location = New-Object System.Drawing.Point(10, $yPos)
        $achPanel.Size = New-Object System.Drawing.Size(540, 30)
        
        $icon = if ($ach.Unlocked) { "✅" } else { "🔒" }
        $color = if ($ach.Unlocked) { [System.Drawing.Color]::DarkGreen } else { [System.Drawing.Color]::Gray }
        
        $lblIcon = New-Object System.Windows.Forms.Label
        $lblIcon.Text = $icon
        $lblIcon.Location = New-Object System.Drawing.Point(0, 0)
        $lblIcon.Size = New-Object System.Drawing.Size(30, 30)
        $lblIcon.Font = New-Object System.Drawing.Font("Segoe UI Emoji", 14)
        $lblIcon.TextAlign = [System.Drawing.ContentAlignment]::MiddleCenter
        $achPanel.Controls.Add($lblIcon)
        
        $lblText = New-Object System.Windows.Forms.Label
        $lblText.Text = "$($ach.Title) - $($ach.Description)"
        $lblText.Location = New-Object System.Drawing.Point(35, 5)
        $lblText.Size = New-Object System.Drawing.Size(500, 20)
        $lblText.ForeColor = $color
        $lblText.Font = New-Object System.Drawing.Font("Segoe UI", 9)
        $achPanel.Controls.Add($lblText)
        
        $panel.Controls.Add($achPanel)
        $yPos += 35
    }
    
    return $panel
}

# ==================== MAIN DASHBOARD ====================

function Show-EnhancedDashboard {
    $form = New-Object System.Windows.Forms.Form
    $form.Text = "KPop TMousse Dashboard v4000"
    $form.Size = New-Object System.Drawing.Size(900, 700)
    $form.StartPosition = "CenterScreen"
    $form.BackColor = [System.Drawing.Color]::FromArgb(240, 240, 240)
    $form.FormBorderStyle = [System.Windows.Forms.FormBorderStyle]::FixedDialog
    $form.MaximizeBox = $false
    
    # Tab Control
    $tabControl = New-Object System.Windows.Forms.TabControl
    $tabControl.Dock = "Fill"
    $tabControl.Font = New-Object System.Drawing.Font("Segoe UI", 10)
    
    # ==================== M1 TAB ====================
    $tabM1 = New-Object System.Windows.Forms.TabPage
    $tabM1.Text = "🎮 M1 - $($Global:PersonalityTraits.M1.Type)"
    $tabM1.BackColor = [System.Drawing.Color]::White
    $tabM1.Padding = New-Object System.Windows.Forms.Padding(10)
    
    # Emoji display
    $emojiM1 = New-EmojiLabel -X 20 -Y 20 -Emoji "😊" -FontSize 64
    $emojiM1.Name = "emojiM1"
    $tabM1.Controls.Add($emojiM1)
    
    # Stats panel
    $statsPanel = New-Object System.Windows.Forms.GroupBox
    $statsPanel.Text = "Stats"
    $statsPanel.Location = New-Object System.Drawing.Point(120, 20)
    $statsPanel.Size = New-Object System.Drawing.Size(400, 200)
    $statsPanel.Font = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Bold)
    
    # Energy bar
    $lblEnergy = New-Object System.Windows.Forms.Label
    $lblEnergy.Text = "Energy:"
    $lblEnergy.Location = New-Object System.Drawing.Point(10, 30)
    $lblEnergy.Size = New-Object System.Drawing.Size(80, 20)
    $statsPanel.Controls.Add($lblEnergy)
    
    $pbEnergy = New-ProgressBar -X 90 -Y 28 -Width 280 -Value 92
    $pbEnergy.Name = "pbEnergyM1"
    $statsPanel.Controls.Add($pbEnergy)
    
    # Hunger bar
    $lblHunger = New-Object System.Windows.Forms.Label
    $lblHunger.Text = "Hunger:"
    $lblHunger.Location = New-Object System.Drawing.Point(10, 65)
    $lblHunger.Size = New-Object System.Drawing.Size(80, 20)
    $statsPanel.Controls.Add($lblHunger)
    
    $pbHunger = New-ProgressBar -X 90 -Y 63 -Width 280 -Value 10 -ForeColor "Orange"
    $pbHunger.Name = "pbHungerM1"
    $statsPanel.Controls.Add($pbHunger)
    
    # Happiness bar
    $lblHappiness = New-Object System.Windows.Forms.Label
    $lblHappiness.Text = "Happiness:"
    $lblHappiness.Location = New-Object System.Drawing.Point(10, 100)
    $lblHappiness.Size = New-Object System.Drawing.Size(80, 20)
    $statsPanel.Controls.Add($lblHappiness)
    
    $pbHappiness = New-ProgressBar -X 90 -Y 98 -Width 280 -Value 85 -ForeColor "Pink"
    $pbHappiness.Name = "pbHappinessM1"
    $statsPanel.Controls.Add($pbHappiness)
    
    # Mood display
    $lblMood = New-Object System.Windows.Forms.Label
    $lblMood.Name = "lblMoodM1"
    $lblMood.Text = "Mood: Happy"
    $lblMood.Location = New-Object System.Drawing.Point(10, 135)
    $lblMood.Size = New-Object System.Drawing.Size(380, 25)
    $lblMood.Font = New-Object System.Drawing.Font("Segoe UI", 11, [System.Drawing.FontStyle]::Bold)
    $lblMood.ForeColor = [System.Drawing.Color]::DarkGreen
    $statsPanel.Controls.Add($lblMood)
    
    # Activity count
    $lblActivity = New-Object System.Windows.Forms.Label
    $lblActivity.Name = "lblActivityM1"
    $lblActivity.Text = "Activities: 0 | Feeds: 0 | Coffees: 0 | Naps: 0"
    $lblActivity.Location = New-Object System.Drawing.Point(10, 165)
    $lblActivity.Size = New-Object System.Drawing.Size(380, 20)
    $lblActivity.Font = New-Object System.Drawing.Font("Segoe UI", 8)
    $lblActivity.ForeColor = [System.Drawing.Color]::Gray
    $statsPanel.Controls.Add($lblActivity)
    
    $tabM1.Controls.Add($statsPanel)
    
    # Action buttons
    $btnGroupM1 = New-Object System.Windows.Forms.GroupBox
    $btnGroupM1.Text = "Actions"
    $btnGroupM1.Location = New-Object System.Drawing.Point(120, 230)
    $btnGroupM1.Size = New-Object System.Drawing.Size(550, 80)
    $btnGroupM1.Font = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Bold)
    
    $btnFeed = New-StyledButton -X 10 -Y 25 -Text "🍔 Feed" -BackColor "#FF5722"
    $btnFeed.Add_Click({
        Process-TMousseAction -TMousseID "M1" -action "FEED"
        [System.Windows.Forms.MessageBox]::Show("M1 has been fed! Yum! 🍔", "Action Complete", 
            [System.Windows.Forms.MessageBoxButtons]::OK, 
            [System.Windows.Forms.MessageBoxIcon]::Information)
    })
    $btnGroupM1.Controls.Add($btnFeed)
    
    $btnCoffee = New-StyledButton -X 120 -Y 25 -Text "☕ Coffee" -BackColor "#795548"
    $btnCoffee.Add_Click({
        Process-TMousseAction -TMousseID "M1" -action "COFFEE"
        [System.Windows.Forms.MessageBox]::Show("M1 got a coffee boost! ⚡", "Action Complete", 
            [System.Windows.Forms.MessageBoxButtons]::OK, 
            [System.Windows.Forms.MessageBoxIcon]::Information)
    })
    $btnGroupM1.Controls.Add($btnCoffee)
    
    $btnNap = New-StyledButton -X 230 -Y 25 -Text "😴 Nap" -BackColor "#2196F3"
    $btnNap.Add_Click({
        Process-TMousseAction -TMousseID "M1" -action "NAP"
        [System.Windows.Forms.MessageBox]::Show("M1 is napping... Zzz... 😴", "Action Complete", 
            [System.Windows.Forms.MessageBoxButtons]::OK, 
            [System.Windows.Forms.MessageBoxIcon]::Information)
    })
    $btnGroupM1.Controls.Add($btnNap)
    
    $btnPlay = New-StyledButton -X 340 -Y 25 -Text "🎮 Play" -BackColor "#9C27B0"
    $btnPlay.Add_Click({
        Process-TMousseAction -TMousseID "M1" -action "PLAY"
        [System.Windows.Forms.MessageBox]::Show("M1 had fun playing! 🎮", "Action Complete", 
            [System.Windows.Forms.MessageBoxButtons]::OK, 
            [System.Windows.Forms.MessageBoxIcon]::Information)
    })
    $btnGroupM1.Controls.Add($btnPlay)
    
    $btnPet = New-StyledButton -X 450 -Y 25 -Text "❤️ Pet" -BackColor "#E91E63"
    $btnPet.Add_Click({
        Process-TMousseAction -TMousseID "M1" -action "PET"
        [System.Windows.Forms.MessageBox]::Show("M1 loves the attention! *purrs* ❤️", "Action Complete", 
            [System.Windows.Forms.MessageBoxButtons]::OK, 
            [System.Windows.Forms.MessageBoxIcon]::Information)
    })
    $btnGroupM1.Controls.Add($btnPet)
    
    $tabM1.Controls.Add($btnGroupM1)
    
    # Last message
    $lblLastMsgM1 = New-Object System.Windows.Forms.Label
    $lblLastMsgM1.Name = "lblLastMsgM1"
    $lblLastMsgM1.Text = "Last Message: ..."
    $lblLastMsgM1.Location = New-Object System.Drawing.Point(20, 320)
    $lblLastMsgM1.Size = New-Object System.Drawing.Size(650, 40)
    $lblLastMsgM1.Font = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Italic)
    $lblLastMsgM1.ForeColor = [System.Drawing.Color]::DarkBlue
    $tabM1.Controls.Add($lblLastMsgM1)
    
    $tabControl.TabPages.Add($tabM1)
    
    # ==================== M2 TAB (similar structure) ====================
    $tabM2 = New-Object System.Windows.Forms.TabPage
    $tabM2.Text = "🎮 M2 - $($Global:PersonalityTraits.M2.Type)"
    $tabM2.BackColor = [System.Drawing.Color]::White
    $tabM2.Padding = New-Object System.Windows.Forms.Padding(10)
    
    # Copy similar structure for M2...
    $emojiM2 = New-EmojiLabel -X 20 -Y 20 -Emoji "😊" -FontSize 64
    $emojiM2.Name = "emojiM2"
    $tabM2.Controls.Add($emojiM2)
    
    $statsPanel2 = New-Object System.Windows.Forms.GroupBox
    $statsPanel2.Text = "Stats"
    $statsPanel2.Location = New-Object System.Drawing.Point(120, 20)
    $statsPanel2.Size = New-Object System.Drawing.Size(400, 200)
    $statsPanel2.Font = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Bold)
    
    $lblEnergy2 = New-Object System.Windows.Forms.Label
    $lblEnergy2.Text = "Energy:"
    $lblEnergy2.Location = New-Object System.Drawing.Point(10, 30)
    $lblEnergy2.Size = New-Object System.Drawing.Size(80, 20)
    $statsPanel2.Controls.Add($lblEnergy2)
    
    $pbEnergyM2 = New-ProgressBar -X 90 -Y 28 -Width 280 -Value 80
    $pbEnergyM2.Name = "pbEnergyM2"
    $statsPanel2.Controls.Add($pbEnergyM2)
    
    $lblHunger2 = New-Object System.Windows.Forms.Label
    $lblHunger2.Text = "Hunger:"
    $lblHunger2.Location = New-Object System.Drawing.Point(10, 65)
    $lblHunger2.Size = New-Object System.Drawing.Size(80, 20)
    $statsPanel2.Controls.Add($lblHunger2)
    
    $pbHungerM2 = New-ProgressBar -X 90 -Y 63 -Width 280 -Value 15 -ForeColor "Orange"
    $pbHungerM2.Name = "pbHungerM2"
    $statsPanel2.Controls.Add($pbHungerM2)
    
    $lblHappiness2 = New-Object System.Windows.Forms.Label
    $lblHappiness2.Text = "Happiness:"
    $lblHappiness2.Location = New-Object System.Drawing.Point(10, 100)
    $lblHappiness2.Size = New-Object System.Drawing.Size(80, 20)
    $statsPanel2.Controls.Add($lblHappiness2)
    
    $pbHappinessM2 = New-ProgressBar -X 90 -Y 98 -Width 280 -Value 80 -ForeColor "Pink"
    $pbHappinessM2.Name = "pbHappinessM2"
    $statsPanel2.Controls.Add($pbHappinessM2)
    
    $lblMoodM2 = New-Object System.Windows.Forms.Label
    $lblMoodM2.Name = "lblMoodM2"
    $lblMoodM2.Text = "Mood: Happy"
    $lblMoodM2.Location = New-Object System.Drawing.Point(10, 135)
    $lblMoodM2.Size = New-Object System.Drawing.Size(380, 25)
    $lblMoodM2.Font = New-Object System.Drawing.Font("Segoe UI", 11, [System.Drawing.FontStyle]::Bold)
    $lblMoodM2.ForeColor = [System.Drawing.Color]::DarkGreen
    $statsPanel2.Controls.Add($lblMoodM2)
    
    $lblActivityM2 = New-Object System.Windows.Forms.Label
    $lblActivityM2.Name = "lblActivityM2"
    $lblActivityM2.Text = "Activities: 0 | Feeds: 0 | Coffees: 0 | Naps: 0"
    $lblActivityM2.Location = New-Object System.Drawing.Point(10, 165)
    $lblActivityM2.Size = New-Object System.Drawing.Size(380, 20)
    $lblActivityM2.Font = New-Object System.Drawing.Font("Segoe UI", 8)
    $lblActivityM2.ForeColor = [System.Drawing.Color]::Gray
    $statsPanel2.Controls.Add($lblActivityM2)
    
    $tabM2.Controls.Add($statsPanel2)
    
    # M2 Action buttons
    $btnGroupM2 = New-Object System.Windows.Forms.GroupBox
    $btnGroupM2.Text = "Actions"
    $btnGroupM2.Location = New-Object System.Drawing.Point(120, 230)
    $btnGroupM2.Size = New-Object System.Drawing.Size(550, 80)
    $btnGroupM2.Font = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Bold)
    
    $btnFeedM2 = New-StyledButton -X 10 -Y 25 -Text "🍔 Feed" -BackColor "#FF5722"
    $btnFeedM2.Add_Click({
        Process-TMousseAction -TMousseID "M2" -action "FEED"
        [System.Windows.Forms.MessageBox]::Show("M2 has been fed! Delicious! 🍔", "Action Complete")
    })
    $btnGroupM2.Controls.Add($btnFeedM2)
    
    $btnCoffeeM2 = New-StyledButton -X 120 -Y 25 -Text "☕ Coffee" -BackColor "#795548"
    $btnCoffeeM2.Add_Click({ Process-TMousseAction -TMousseID "M2" -action "COFFEE" })
    $btnGroupM2.Controls.Add($btnCoffeeM2)
    
    $btnNapM2 = New-StyledButton -X 230 -Y 25 -Text "😴 Nap" -BackColor "#2196F3"
    $btnNapM2.Add_Click({ Process-TMousseAction -TMousseID "M2" -action "NAP" })
    $btnGroupM2.Controls.Add($btnNapM2)
    
    $btnPlayM2 = New-StyledButton -X 340 -Y 25 -Text "🎮 Play" -BackColor "#9C27B0"
    $btnPlayM2.Add_Click({ Process-TMousseAction -TMousseID "M2" -action "PLAY" })
    $btnGroupM2.Controls.Add($btnPlayM2)
    
    $btnPetM2 = New-StyledButton -X 450 -Y 25 -Text "❤️ Pet" -BackColor "#E91E63"
    $btnPetM2.Add_Click({ Process-TMousseAction -TMousseID "M2" -action "PET" })
    $btnGroupM2.Controls.Add($btnPetM2)
    
    $tabM2.Controls.Add($btnGroupM2)
    
    $lblLastMsgM2 = New-Object System.Windows.Forms.Label
    $lblLastMsgM2.Name = "lblLastMsgM2"
    $lblLastMsgM2.Text = "Last Message: ..."
    $lblLastMsgM2.Location = New-Object System.Drawing.Point(20, 320)
    $lblLastMsgM2.Size = New-Object System.Drawing.Size(650, 40)
    $lblLastMsgM2.Font = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Italic)
    $lblLastMsgM2.ForeColor = [System.Drawing.Color]::DarkBlue
    $tabM2.Controls.Add($lblLastMsgM2)
    
    $tabControl.TabPages.Add($tabM2)
    
    # ==================== RELATIONSHIP TAB ====================
    $tabRelationship = New-Object System.Windows.Forms.TabPage
    $tabRelationship.Text = "❤️ Relationship"
    $tabRelationship.BackColor = [System.Drawing.Color]::White
    
    $lblRelTitle = New-Object System.Windows.Forms.Label
    $lblRelTitle.Text = "M1 & M2 Relationship"
    $lblRelTitle.Font = New-Object System.Drawing.Font("Segoe UI", 16, [System.Drawing.FontStyle]::Bold)
    $lblRelTitle.Location = New-Object System.Drawing.Point(20, 20)
    $lblRelTitle.Size = New-Object System.Drawing.Size(400, 35)
    $tabRelationship.Controls.Add($lblRelTitle)
    
    $pbRelationship = New-ProgressBar -X 20 -Y 70 -Width 600 -Height 40 -Value 50 -ForeColor "Red"
    $pbRelationship.Name = "pbRelationship"
    $tabRelationship.Controls.Add($pbRelationship)
    
    $lblRelValue = New-Object System.Windows.Forms.Label
    $lblRelValue.Name = "lblRelValue"
    $lblRelValue.Text = "50% - Growing Friendship"
    $lblRelValue.Location = New-Object System.Drawing.Point(20, 120)
    $lblRelValue.Size = New-Object System.Drawing.Size(600, 30)
    $lblRelValue.Font = New-Object System.Drawing.Font("Segoe UI", 12)
    $tabRelationship.Controls.Add($lblRelValue)
    
    $tabControl.TabPages.Add($tabRelationship)
    
    # ==================== ACHIEVEMENTS TAB ====================
    $tabAchievements = New-Object System.Windows.Forms.TabPage
    $tabAchievements.Text = "🏆 Achievements"
    $tabAchievements.BackColor = [System.Drawing.Color]::White
    
    $achPanel = Show-AchievementPanel -Parent $tabAchievements -X 20 -Y 20
    $tabAchievements.Controls.Add($achPanel)
    
    $tabControl.TabPages.Add($tabAchievements)
    
    # ==================== SYSTEM TAB ====================
    $tabSystem = New-Object System.Windows.Forms.TabPage
    $tabSystem.Text = "⚙️ System"
    $tabSystem.BackColor = [System.Drawing.Color]::White
    
    $lblSystemInfo = New-Object System.Windows.Forms.Label
    $lblSystemInfo.Name = "lblSystemInfo"
    $lblSystemInfo.Text = "Loading system info..."
    $lblSystemInfo.Location = New-Object System.Drawing.Point(20, 20)
    $lblSystemInfo.Size = New-Object System.Drawing.Size(