[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

Import-Module (Join-Path $PSScriptRoot "src\AdobeToolbox.psm1") -Force

Initialize-AdobeToolbox -RootPath $PSScriptRoot
$paths = Get-AdobeToolboxPaths -RootPath $PSScriptRoot

function Select-PhotoshopAction {
    param([Parameter(Mandatory)] [psobject[]]$Options)

    if ($Options.Count -eq 0) {
        return $null
    }

    if ($Options.Count -eq 1) {
        return $Options[0]
    }

    $dialog = New-Object System.Windows.Forms.Form
    $dialog.Text = "Choose Photoshop Action"
    $dialog.Size = New-Object System.Drawing.Size(420, 220)
    $dialog.StartPosition = "CenterParent"
    $dialog.FormBorderStyle = "FixedDialog"
    $dialog.MaximizeBox = $false
    $dialog.MinimizeBox = $false
    $dialog.BackColor = [System.Drawing.Color]::FromArgb(246, 242, 235)

    $label = New-Object System.Windows.Forms.Label
    $label.Location = New-Object System.Drawing.Point(20, 20)
    $label.Size = New-Object System.Drawing.Size(360, 20)
    $label.Font = New-Object System.Drawing.Font("Segoe UI", 10)
    $label.Text = "Which Photoshop action should run on the open documents?"
    $dialog.Controls.Add($label)

    $comboBox = New-Object System.Windows.Forms.ComboBox
    $comboBox.Location = New-Object System.Drawing.Point(20, 56)
    $comboBox.Size = New-Object System.Drawing.Size(360, 28)
    $comboBox.DropDownStyle = "DropDownList"
    foreach ($option in $Options) {
        [void]$comboBox.Items.Add(("{0} [{1} / {2}]" -f $option.label, $option.actionSet, $option.actionName))
    }
    $comboBox.SelectedIndex = 0
    $dialog.Controls.Add($comboBox)

    $runButton = New-Object System.Windows.Forms.Button
    $runButton.Text = "Run"
    $runButton.Location = New-Object System.Drawing.Point(224, 118)
    $runButton.Size = New-Object System.Drawing.Size(75, 28)
    $runButton.Add_Click({
        $dialog.Tag = $Options[$comboBox.SelectedIndex]
        $dialog.DialogResult = [System.Windows.Forms.DialogResult]::OK
        $dialog.Close()
    })
    $dialog.Controls.Add($runButton)

    $cancelButton = New-Object System.Windows.Forms.Button
    $cancelButton.Text = "Cancel"
    $cancelButton.Location = New-Object System.Drawing.Point(305, 118)
    $cancelButton.Size = New-Object System.Drawing.Size(75, 28)
    $cancelButton.Add_Click({
        $dialog.DialogResult = [System.Windows.Forms.DialogResult]::Cancel
        $dialog.Close()
    })
    $dialog.Controls.Add($cancelButton)

    [void]$dialog.ShowDialog($form)
    return $dialog.Tag
}

$form = New-Object System.Windows.Forms.Form
$form.Text = "Adobe Toolbox v1"
$form.Size = New-Object System.Drawing.Size(520, 480)
$form.StartPosition = "CenterScreen"
$form.FormBorderStyle = "FixedDialog"
$form.MaximizeBox = $false
$form.MinimizeBox = $true
$form.BackColor = [System.Drawing.Color]::FromArgb(246, 242, 235)

$titleLabel = New-Object System.Windows.Forms.Label
$titleLabel.Location = New-Object System.Drawing.Point(24, 20)
$titleLabel.Size = New-Object System.Drawing.Size(420, 28)
$titleLabel.Font = New-Object System.Drawing.Font("Segoe UI Semibold", 15, [System.Drawing.FontStyle]::Bold)
$titleLabel.Text = "Adobe Repetitive Tasks"
$form.Controls.Add($titleLabel)

$subtitleLabel = New-Object System.Windows.Forms.Label
$subtitleLabel.Location = New-Object System.Drawing.Point(24, 52)
$subtitleLabel.Size = New-Object System.Drawing.Size(460, 34)
$subtitleLabel.Font = New-Object System.Drawing.Font("Segoe UI", 9)
$subtitleLabel.Text = "Launch nothing. Attach only to apps that are already open and run the assigned task against current open documents."
$form.Controls.Add($subtitleLabel)

$buttonFont = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Regular)

function New-ToolboxButton {
    param(
        [string]$Text,
        [int]$X,
        [int]$Y,
        [string]$BackColor
    )

    $button = New-Object System.Windows.Forms.Button
    $button.Text = $Text
    $button.Location = New-Object System.Drawing.Point($X, $Y)
    $button.Size = New-Object System.Drawing.Size(220, 58)
    $button.Font = $buttonFont
    $button.FlatStyle = "Flat"
    $button.BackColor = [System.Drawing.ColorTranslator]::FromHtml($BackColor)
    $button.ForeColor = [System.Drawing.Color]::White
    return $button
}

$statusBox = New-Object System.Windows.Forms.TextBox
$statusBox.Location = New-Object System.Drawing.Point(24, 302)
$statusBox.Size = New-Object System.Drawing.Size(460, 92)
$statusBox.Multiline = $true
$statusBox.ScrollBars = "Vertical"
$statusBox.ReadOnly = $true
$statusBox.BackColor = [System.Drawing.Color]::White
$statusBox.Font = New-Object System.Drawing.Font("Consolas", 9)
$statusBox.Text = "Ready.`r`n"
$form.Controls.Add($statusBox)

function Set-StatusText {
    param([string]$Text)
    $statusBox.Text = $Text
}

function Get-TaskDisplayName {
    param([string]$TaskName)

    switch ($TaskName) {
        "InDesign" { return "InDesign" }
        "InDesignPdf" { return "InDesign PDF" }
        "Photoshop" { return "Photoshop" }
        "Acrobat" { return "Acrobat" }
        default { return $TaskName }
    }
}

function Invoke-TaskAndReport {
    param([ValidateSet("InDesign", "InDesignPdf", "Photoshop", "Acrobat")] [string]$TaskName)

    try {
        $taskDisplayName = Get-TaskDisplayName -TaskName $TaskName
        Set-StatusText ("Running {0} task..." -f $taskDisplayName)

        if ($TaskName -eq "Photoshop") {
            $config = Get-AdobeToolboxConfig -RootPath $PSScriptRoot
            $options = Get-PhotoshopActionOptions -PhotoshopConfig $config.photoshop
            $selection = Select-PhotoshopAction -Options $options
            if (-not $selection) {
                Set-StatusText "Photoshop action selection cancelled."
                return
            }

            $result = Invoke-AdobeTask `
                -TaskName $TaskName `
                -RootPath $PSScriptRoot `
                -ActionSetOverride ([string]$selection.actionSet) `
                -ActionNameOverride ([string]$selection.actionName) `
                -ActionLabelOverride ([string]$selection.label)
        } else {
            $result = Invoke-AdobeTask -TaskName $TaskName -RootPath $PSScriptRoot
        }

        $summary = Format-AdobeTaskResult -Result $result
        Set-StatusText $summary

        $icon = if ($result.ok) {
            [System.Windows.Forms.MessageBoxIcon]::Information
        } else {
            [System.Windows.Forms.MessageBoxIcon]::Warning
        }

        [void][System.Windows.Forms.MessageBox]::Show(
            $summary,
            ("{0} Result" -f $taskDisplayName),
            [System.Windows.Forms.MessageBoxButtons]::OK,
            $icon
        )
    } catch {
        $message = "Unexpected launcher error: $($_.Exception.Message)"
        Set-StatusText $message
        [void][System.Windows.Forms.MessageBox]::Show(
            $message,
            "Launcher Error",
            [System.Windows.Forms.MessageBoxButtons]::OK,
            [System.Windows.Forms.MessageBoxIcon]::Error
        )
    }
}

$indesignButton = New-ToolboxButton -Text "Run InDesign" -X 24 -Y 104 -BackColor "#9C3D2F"
$indesignPdfButton = New-ToolboxButton -Text "Run InDesign PDF" -X 264 -Y 104 -BackColor "#C16A1E"
$photoshopButton = New-ToolboxButton -Text "Run Photoshop" -X 24 -Y 170 -BackColor "#0B4F7D"
$acrobatButton = New-ToolboxButton -Text "Run Acrobat" -X 264 -Y 170 -BackColor "#7E2525"
$settingsButton = New-ToolboxButton -Text "Open Settings" -X 24 -Y 236 -BackColor "#5E6B5C"
$logButton = New-Object System.Windows.Forms.Button
$logButton.Text = "View Recent Log"
$logButton.Location = New-Object System.Drawing.Point(344, 404)
$logButton.Size = New-Object System.Drawing.Size(140, 28)
$logButton.Font = New-Object System.Drawing.Font("Segoe UI", 9)
$logButton.FlatStyle = "Flat"

$indesignButton.Add_Click({ Invoke-TaskAndReport -TaskName "InDesign" })
$indesignPdfButton.Add_Click({ Invoke-TaskAndReport -TaskName "InDesignPdf" })
$photoshopButton.Add_Click({ Invoke-TaskAndReport -TaskName "Photoshop" })
$acrobatButton.Add_Click({ Invoke-TaskAndReport -TaskName "Acrobat" })
$settingsButton.Add_Click({
    Open-AdobeToolboxConfig -RootPath $PSScriptRoot
    Set-StatusText ("Opened settings: {0}" -f $paths.ConfigPath)
})
$logButton.Add_Click({
    Open-AdobeToolboxLog -RootPath $PSScriptRoot
    Set-StatusText ("Opened log: {0}" -f $paths.LogPath)
})

$form.Controls.Add($indesignButton)
$form.Controls.Add($indesignPdfButton)
$form.Controls.Add($photoshopButton)
$form.Controls.Add($acrobatButton)
$form.Controls.Add($settingsButton)
$form.Controls.Add($logButton)

[void]$form.ShowDialog()
