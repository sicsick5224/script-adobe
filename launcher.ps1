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

$script:MainForm = $null
$script:PrimaryFontFamily = $null

$formBackColor = [System.Drawing.Color]::FromArgb(245, 240, 232)
$surfaceBackColor = [System.Drawing.Color]::FromArgb(255, 252, 247)
$surfaceAltBackColor = [System.Drawing.Color]::FromArgb(249, 245, 238)
$borderColor = [System.Drawing.Color]::FromArgb(214, 205, 193)
$titleColor = [System.Drawing.Color]::FromArgb(33, 37, 41)
$bodyColor = [System.Drawing.Color]::FromArgb(74, 80, 88)
$mutedColor = [System.Drawing.Color]::FromArgb(112, 118, 125)
$utilityBackColor = [System.Drawing.Color]::FromArgb(243, 238, 230)
$utilityHoverColor = [System.Drawing.Color]::FromArgb(235, 229, 219)

function New-Padding {
    param(
        [int]$Left,
        [int]$Top,
        [int]$Right = $Left,
        [int]$Bottom = $Top
    )

    return New-Object System.Windows.Forms.Padding($Left, $Top, $Right, $Bottom)
}

function Get-PrimaryFontFamily {
    if ($script:PrimaryFontFamily) {
        return $script:PrimaryFontFamily
    }

    $preferredFamilies = @("Malgun Gothic", "Segoe UI")
    try {
        $installed = New-Object System.Drawing.Text.InstalledFontCollection
        foreach ($family in $installed.Families) {
            if ($preferredFamilies -contains $family.Name) {
                $script:PrimaryFontFamily = $family.Name
                return $script:PrimaryFontFamily
            }
        }
    } catch {
    }

    $script:PrimaryFontFamily = "Segoe UI"
    return $script:PrimaryFontFamily
}

function New-AppFont {
    param(
        [Parameter(Mandatory)] [float]$Size,
        [switch]$Bold
    )

    $style = if ($Bold) { [System.Drawing.FontStyle]::Bold } else { [System.Drawing.FontStyle]::Regular }
    return New-Object System.Drawing.Font((Get-PrimaryFontFamily), $Size, $style)
}

function Set-FlatButtonAppearance {
    param(
        [Parameter(Mandatory)] [System.Windows.Forms.Button]$Button,
        [Parameter(Mandatory)] [System.Drawing.Color]$BackColor,
        [Parameter(Mandatory)] [System.Drawing.Color]$ForeColor,
        [Parameter(Mandatory)] [System.Drawing.Color]$BorderColor,
        [Parameter(Mandatory)] [System.Drawing.Color]$HoverColor,
        [int]$BorderSize = 1,
        [float]$FontSize = 9,
        [switch]$Bold
    )

    $fontStyle = if ($Bold) { [System.Drawing.FontStyle]::Bold } else { [System.Drawing.FontStyle]::Regular }
    $Button.UseVisualStyleBackColor = $false
    $Button.FlatStyle = "Flat"
    $Button.FlatAppearance.BorderSize = $BorderSize
    $Button.FlatAppearance.BorderColor = $BorderColor
    $Button.FlatAppearance.MouseOverBackColor = $HoverColor
    $Button.FlatAppearance.MouseDownBackColor = $HoverColor
    $Button.BackColor = $BackColor
    $Button.ForeColor = $ForeColor
    $Button.Font = New-Object System.Drawing.Font((Get-PrimaryFontFamily), $FontSize, $fontStyle)
    $Button.Cursor = [System.Windows.Forms.Cursors]::Hand
}

function New-SectionPanel {
    $panel = New-Object System.Windows.Forms.Panel
    $panel.BackColor = $surfaceBackColor
    $panel.BorderStyle = "FixedSingle"
    $panel.Dock = "Fill"
    $panel.Padding = New-Padding -Left 18 -Top 14 -Right 18 -Bottom 14
    $panel.Margin = New-Padding -Left 0 -Top 0 -Right 0 -Bottom 14
    return $panel
}

function New-SectionLabel {
    param(
        [Parameter(Mandatory)] [string]$Text,
        [float]$FontSize = 11,
        [switch]$Bold,
        [System.Drawing.Color]$ForeColor = $titleColor
    )

    $label = New-Object System.Windows.Forms.Label
    $label.AutoSize = $true
    $label.Text = $Text
    $label.ForeColor = $ForeColor
    $label.Font = New-AppFont -Size $FontSize -Bold:$Bold
    return $label
}

function Add-TableControl {
    param(
        [Parameter(Mandatory)] [System.Windows.Forms.TableLayoutPanel]$Table,
        [Parameter(Mandatory)] [System.Windows.Forms.Control]$Control,
        [Parameter(Mandatory)] [int]$Column,
        [Parameter(Mandatory)] [int]$Row
    )

    [void]$Table.Controls.Add($Control)
    $Table.SetCellPosition($Control, (New-Object System.Windows.Forms.TableLayoutPanelCellPosition($Column, $Row)))
}

function Add-ClickHandlerRecursive {
    param(
        [Parameter(Mandatory)] [System.Windows.Forms.Control]$Control,
        [Parameter(Mandatory)] [scriptblock]$Handler
    )

    $Control.Add_Click($Handler)
    foreach ($child in $Control.Controls) {
        Add-ClickHandlerRecursive -Control $child -Handler $Handler
    }
}

function New-TaskCard {
    param(
        [Parameter(Mandatory)] [string]$Title,
        [Parameter(Mandatory)] [string]$BackColor
    )

    $panel = New-Object System.Windows.Forms.Panel
    $panel.Dock = "Fill"
    $panel.Margin = New-Padding -Left 3 -Top 3 -Right 3 -Bottom 3
    $panel.Padding = New-Padding -Left 8 -Top 7 -Right 8 -Bottom 7
    $panel.BackColor = [System.Drawing.ColorTranslator]::FromHtml($BackColor)
    $panel.Cursor = [System.Windows.Forms.Cursors]::Hand
    $panel.MinimumSize = New-Object System.Drawing.Size(258, 64)
    $panel.MaximumSize = New-Object System.Drawing.Size(258, 64)

    $layout = New-Object System.Windows.Forms.TableLayoutPanel
    $layout.Dock = "Fill"
    $layout.ColumnCount = 1
    $layout.RowCount = 1
    [void]$layout.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle([System.Windows.Forms.SizeType]::Percent, 100)))
    [void]$layout.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Percent, 100)))
    $layout.BackColor = [System.Drawing.Color]::Transparent
    $panel.Controls.Add($layout)

    $titleLabel = New-Object System.Windows.Forms.Label
    $titleLabel.Dock = "Fill"
    $titleLabel.TextAlign = [System.Drawing.ContentAlignment]::MiddleCenter
    $titleLabel.ForeColor = [System.Drawing.Color]::White
    $titleLabel.Font = New-AppFont -Size 11 -Bold
    $titleLabel.Text = $Title
    $titleLabel.BackColor = [System.Drawing.Color]::Transparent
    Add-TableControl -Table $layout -Control $titleLabel -Column 0 -Row 0

    return $panel
}

function Select-PhotoshopAction {
    param([Parameter(Mandatory)] [psobject[]]$Options)

    if ($Options.Count -eq 0) {
        return $null
    }

    if ($Options.Count -eq 1) {
        return $Options[0]
    }

    $dialog = New-Object System.Windows.Forms.Form
    $dialog.Text = "포토샵 액션 선택"
    $dialog.Size = New-Object System.Drawing.Size(470, 245)
    $dialog.StartPosition = "CenterParent"
    $dialog.FormBorderStyle = "FixedDialog"
    $dialog.MaximizeBox = $false
    $dialog.MinimizeBox = $false
    $dialog.BackColor = $formBackColor
    $dialog.Padding = New-Padding -Left 18 -Top 18 -Right 18 -Bottom 18

    $rootLayout = New-Object System.Windows.Forms.TableLayoutPanel
    $rootLayout.Dock = "Fill"
    $rootLayout.ColumnCount = 1
    $rootLayout.RowCount = 4
    [void]$rootLayout.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle([System.Windows.Forms.SizeType]::Percent, 100)))
    [void]$rootLayout.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::AutoSize)))
    [void]$rootLayout.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::AutoSize)))
    [void]$rootLayout.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::AutoSize)))
    [void]$rootLayout.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Percent, 100)))
    $dialog.Controls.Add($rootLayout)

    $titleLabel = New-SectionLabel -Text "포토샵 액션 선택" -FontSize 13 -Bold
    $titleLabel.Margin = New-Padding -Left 0 -Top 0 -Right 0 -Bottom 6
    Add-TableControl -Table $rootLayout -Control $titleLabel -Column 0 -Row 0

    $guideLabel = New-SectionLabel -Text "현재 열려 있는 모든 Photoshop 문서에 적용할 액션을 선택하세요." -FontSize 9.5 -ForeColor $bodyColor
    $guideLabel.Margin = New-Padding -Left 0 -Top 0 -Right 0 -Bottom 10
    Add-TableControl -Table $rootLayout -Control $guideLabel -Column 0 -Row 1

    $comboPanel = New-Object System.Windows.Forms.Panel
    $comboPanel.BackColor = $surfaceBackColor
    $comboPanel.BorderStyle = "FixedSingle"
    $comboPanel.Padding = New-Padding -Left 10 -Top 10 -Right 10 -Bottom 10
    $comboPanel.Margin = New-Padding -Left 0 -Top 0 -Right 0 -Bottom 14
    $comboPanel.Height = 54
    $comboPanel.Dock = "Top"
    Add-TableControl -Table $rootLayout -Control $comboPanel -Column 0 -Row 2

    $comboBox = New-Object System.Windows.Forms.ComboBox
    $comboBox.Dock = "Top"
    $comboBox.Height = 30
    $comboBox.DropDownStyle = "DropDownList"
    $comboBox.Font = New-AppFont -Size 10
    foreach ($option in $Options) {
        [void]$comboBox.Items.Add(("{0} [{1} / {2}]" -f $option.label, $option.actionSet, $option.actionName))
    }
    $comboBox.SelectedIndex = 0
    $comboPanel.Controls.Add($comboBox)

    $buttonRow = New-Object System.Windows.Forms.FlowLayoutPanel
    $buttonRow.Dock = "Fill"
    $buttonRow.FlowDirection = "RightToLeft"
    $buttonRow.WrapContents = $false
    $buttonRow.Margin = New-Padding -Left 0 -Top 0 -Right 0 -Bottom 0
    Add-TableControl -Table $rootLayout -Control $buttonRow -Column 0 -Row 3

    $runButton = New-Object System.Windows.Forms.Button
    $runButton.Text = "실행"
    $runButton.Size = New-Object System.Drawing.Size(88, 34)
    $runButton.Margin = New-Padding -Left 8 -Top 0 -Right 0 -Bottom 0
    Set-FlatButtonAppearance -Button $runButton -BackColor ([System.Drawing.ColorTranslator]::FromHtml("#1C5D84")) -ForeColor ([System.Drawing.Color]::White) -BorderColor ([System.Drawing.ColorTranslator]::FromHtml("#1C5D84")) -HoverColor ([System.Drawing.ColorTranslator]::FromHtml("#2B6E97")) -BorderSize 1 -FontSize 9.5 -Bold
    $runButton.Add_Click({
        $dialog.Tag = $Options[$comboBox.SelectedIndex]
        $dialog.DialogResult = [System.Windows.Forms.DialogResult]::OK
        $dialog.Close()
    })
    $buttonRow.Controls.Add($runButton)

    $cancelButton = New-Object System.Windows.Forms.Button
    $cancelButton.Text = "취소"
    $cancelButton.Size = New-Object System.Drawing.Size(88, 34)
    Set-FlatButtonAppearance -Button $cancelButton -BackColor $utilityBackColor -ForeColor $titleColor -BorderColor $borderColor -HoverColor $utilityHoverColor -BorderSize 1 -FontSize 9.5
    $cancelButton.Add_Click({
        $dialog.DialogResult = [System.Windows.Forms.DialogResult]::Cancel
        $dialog.Close()
    })
    $buttonRow.Controls.Add($cancelButton)

    $dialog.AcceptButton = $runButton
    $dialog.CancelButton = $cancelButton

    [void]$dialog.ShowDialog($script:MainForm)
    return $dialog.Tag
}

function Set-StatusText {
    param([Parameter(Mandatory)] [string]$Text)
    $script:StatusBox.Text = $Text
}

function Show-HelpDialog {
    $dialog = New-Object System.Windows.Forms.Form
    $dialog.Text = "도움말"
    $dialog.Size = New-Object System.Drawing.Size(560, 520)
    $dialog.StartPosition = "CenterParent"
    $dialog.FormBorderStyle = "FixedDialog"
    $dialog.MaximizeBox = $false
    $dialog.MinimizeBox = $false
    $dialog.BackColor = $formBackColor
    $dialog.Padding = New-Padding -Left 18 -Top 18 -Right 18 -Bottom 18

    $rootLayout = New-Object System.Windows.Forms.TableLayoutPanel
    $rootLayout.Dock = "Fill"
    $rootLayout.ColumnCount = 1
    $rootLayout.RowCount = 3
    [void]$rootLayout.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle([System.Windows.Forms.SizeType]::Percent, 100)))
    [void]$rootLayout.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::AutoSize)))
    [void]$rootLayout.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Percent, 100)))
    [void]$rootLayout.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::AutoSize)))
    $dialog.Controls.Add($rootLayout)

    $titleLabel = New-SectionLabel -Text "도움말" -FontSize 13 -Bold
    $titleLabel.Margin = New-Padding -Left 0 -Top 0 -Right 0 -Bottom 12
    Add-TableControl -Table $rootLayout -Control $titleLabel -Column 0 -Row 0

    $helpBody = @"
1. 인디자인 일괄 인쇄

현재 열려 있는 인디자인 문서(.indd)를 모두 인쇄합니다.


2. 인디자인 일괄 PDF 변환

현재 열려 있는 인디자인 문서(.indd)를 모두 PDF로 변환합니다.
변환되는 PDF에는 도련 설정이 적용됩니다.


3. 포토샵 액션 실행

현재 열려 있는 포토샵 문서(.psd)에 동일한 액션을 일괄 적용합니다.

Add-jpg
문서를 광고 전달용 JPG(208 x 282 mm)로 저장합니다.
저장 위치: C:\Users\admin\Desktop\광고 JPG

Web-add
문서를 웹용 JPG(950 x 1288 px)로 저장합니다.
저장 위치: C:\Users\admin\Desktop\FA웹용 광고


4. 아크로뱃 페이지 설정

현재 열려 있는 아크로뱃 문서(.pdf)를 동일한 사이즈(208 x 282 mm)로 크롭한 뒤 저장합니다.
초기 설정: 상하좌우 여백 7.41 mm 제거
"@

    $contentBox = New-Object System.Windows.Forms.TextBox
    $contentBox.Dock = "Fill"
    $contentBox.Multiline = $true
    $contentBox.ReadOnly = $true
    $contentBox.ScrollBars = "Vertical"
    $contentBox.BorderStyle = "FixedSingle"
    $contentBox.BackColor = $surfaceBackColor
    $contentBox.ForeColor = $bodyColor
    $contentBox.Font = New-AppFont -Size 9.5
    $contentBox.Text = (($helpBody.Trim()) -replace "`r?`n", [Environment]::NewLine)
    Add-TableControl -Table $rootLayout -Control $contentBox -Column 0 -Row 1

    $buttonRow = New-Object System.Windows.Forms.FlowLayoutPanel
    $buttonRow.FlowDirection = "RightToLeft"
    $buttonRow.WrapContents = $false
    $buttonRow.Dock = "Fill"
    $buttonRow.Margin = New-Padding -Left 0 -Top 12 -Right 0 -Bottom 0
    Add-TableControl -Table $rootLayout -Control $buttonRow -Column 0 -Row 2

    $okButton = New-Object System.Windows.Forms.Button
    $okButton.Text = "확인"
    $okButton.Size = New-Object System.Drawing.Size(88, 34)
    Set-FlatButtonAppearance -Button $okButton -BackColor $utilityBackColor -ForeColor $titleColor -BorderColor $borderColor -HoverColor $utilityHoverColor -BorderSize 1 -FontSize 9.5
    $okButton.Add_Click({ $dialog.Close() })
    [void]$buttonRow.Controls.Add($okButton)

    $dialog.AcceptButton = $okButton
    [void]$dialog.ShowDialog($script:MainForm)
}

function Get-TaskDisplayName {
    param([string]$TaskName)

    switch ($TaskName) {
        "InDesign" { return "인디자인 일괄 인쇄" }
        "InDesignPdf" { return "인디자인 일괄 PDF 변환" }
        "Photoshop" { return "포토샵 액션 실행" }
        "Acrobat" { return "아크로뱃 페이지 설정" }
        default { return $TaskName }
    }
}

function Invoke-TaskAndReport {
    param([ValidateSet("InDesign", "InDesignPdf", "Photoshop", "Acrobat")] [string]$TaskName)

    try {
        $taskDisplayName = Get-TaskDisplayName -TaskName $TaskName
        Set-StatusText ("실행 중: {0}" -f $taskDisplayName)

        if ($TaskName -eq "Photoshop") {
            $config = Get-AdobeToolboxConfig -RootPath $PSScriptRoot
            $options = Get-PhotoshopActionOptions -PhotoshopConfig $config.photoshop
            $selection = Select-PhotoshopAction -Options $options
            if (-not $selection) {
                Set-StatusText "포토샵 액션 선택이 취소되었습니다."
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
            ("{0} 결과" -f $taskDisplayName),
            [System.Windows.Forms.MessageBoxButtons]::OK,
            $icon
        )
    } catch {
        $message = "런처 오류: $($_.Exception.Message)"
        Set-StatusText $message
        [void][System.Windows.Forms.MessageBox]::Show(
            $message,
            "런처 오류",
            [System.Windows.Forms.MessageBoxButtons]::OK,
            [System.Windows.Forms.MessageBoxIcon]::Error
        )
    }
}

$script:MainForm = New-Object System.Windows.Forms.Form
$script:MainForm.Text = "Adobe Toolbox v1"
$script:MainForm.Size = New-Object System.Drawing.Size(640, 680)
$script:MainForm.StartPosition = "CenterScreen"
$script:MainForm.FormBorderStyle = "FixedDialog"
$script:MainForm.MaximizeBox = $false
$script:MainForm.MinimizeBox = $true
$script:MainForm.BackColor = $formBackColor
$script:MainForm.Padding = New-Padding -Left 18 -Top 18 -Right 18 -Bottom 18

$rootLayout = New-Object System.Windows.Forms.TableLayoutPanel
$rootLayout.Dock = "Fill"
$rootLayout.ColumnCount = 1
$rootLayout.RowCount = 3
[void]$rootLayout.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle([System.Windows.Forms.SizeType]::Percent, 100)))
[void]$rootLayout.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::AutoSize)))
[void]$rootLayout.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Absolute, 292)))
[void]$rootLayout.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Percent, 100)))
$script:MainForm.Controls.Add($rootLayout)

$headerPanel = New-Object System.Windows.Forms.Panel
$headerPanel.Dock = "Fill"
$headerPanel.Margin = New-Padding -Left 0 -Top 0 -Right 0 -Bottom 14
$headerPanel.Height = 86
Add-TableControl -Table $rootLayout -Control $headerPanel -Column 0 -Row 0

$titleLabel = New-Object System.Windows.Forms.Label
$titleLabel.AutoSize = $true
$titleLabel.Location = New-Object System.Drawing.Point(0, 0)
$titleLabel.Font = New-AppFont -Size 17 -Bold
$titleLabel.ForeColor = $titleColor
$titleLabel.Text = "Adobe 반복 작업"
$headerPanel.Controls.Add($titleLabel)

$subtitleLabel = New-Object System.Windows.Forms.Label
$subtitleLabel.AutoSize = $false
$subtitleLabel.Location = New-Object System.Drawing.Point(0, 40)
$subtitleLabel.Size = New-Object System.Drawing.Size(580, 34)
$subtitleLabel.Font = New-AppFont -Size 9.5
$subtitleLabel.ForeColor = $bodyColor
$subtitleLabel.Text = "이미 실행 중인 Adobe 앱에만 연결해서, 현재 화면에 열려 있는 문서에 반복 작업을 실행합니다."
$headerPanel.Controls.Add($subtitleLabel)

$actionsPanel = New-SectionPanel
$actionsPanel.Padding = New-Padding -Left 18 -Top 14 -Right 18 -Bottom 14
Add-TableControl -Table $rootLayout -Control $actionsPanel -Column 0 -Row 1

$actionsLayout = New-Object System.Windows.Forms.TableLayoutPanel
$actionsLayout.Dock = "Fill"
$actionsLayout.ColumnCount = 1
$actionsLayout.RowCount = 4
[void]$actionsLayout.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle([System.Windows.Forms.SizeType]::Percent, 100)))
[void]$actionsLayout.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Absolute, 34)))
[void]$actionsLayout.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Absolute, 24)))
[void]$actionsLayout.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Absolute, 146)))
[void]$actionsLayout.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Absolute, 40)))
$actionsPanel.Controls.Add($actionsLayout)

$actionsHeader = New-Object System.Windows.Forms.TableLayoutPanel
$actionsHeader.Dock = "Fill"
$actionsHeader.ColumnCount = 2
$actionsHeader.RowCount = 1
$actionsHeader.Margin = New-Padding -Left 0 -Top 0 -Right 0 -Bottom 0
[void]$actionsHeader.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle([System.Windows.Forms.SizeType]::Percent, 100)))
[void]$actionsHeader.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle([System.Windows.Forms.SizeType]::AutoSize)))
Add-TableControl -Table $actionsLayout -Control $actionsHeader -Column 0 -Row 0

$actionsTitle = New-SectionLabel -Text "작업 실행" -FontSize 11 -Bold
$actionsTitle.Margin = New-Padding -Left 0 -Top 4 -Right 0 -Bottom 0
Add-TableControl -Table $actionsHeader -Control $actionsTitle -Column 0 -Row 0

$helpButton = New-Object System.Windows.Forms.Button
$helpButton.Text = "도움말"
$helpButton.Size = New-Object System.Drawing.Size(78, 30)
Set-FlatButtonAppearance -Button $helpButton -BackColor $utilityBackColor -ForeColor $titleColor -BorderColor $borderColor -HoverColor $utilityHoverColor -BorderSize 1 -FontSize 9
Add-TableControl -Table $actionsHeader -Control $helpButton -Column 1 -Row 0

$actionsHelp = New-Object System.Windows.Forms.Label
$actionsHelp.AutoSize = $true
$actionsHelp.ForeColor = $mutedColor
$actionsHelp.Font = New-AppFont -Size 9
$actionsHelp.Margin = New-Padding -Left 0 -Top 0 -Right 0 -Bottom 0
$actionsHelp.Text = "현재 열려있는 Adobe 문서에 실행할 작업 하나를 선택하세요."
Add-TableControl -Table $actionsLayout -Control $actionsHelp -Column 0 -Row 1

$actionsGrid = New-Object System.Windows.Forms.TableLayoutPanel
$actionsGrid.Dock = "Fill"
$actionsGrid.ColumnCount = 2
$actionsGrid.RowCount = 2
$actionsGrid.Margin = New-Padding -Left 0 -Top 6 -Right 0 -Bottom 6
[void]$actionsGrid.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle([System.Windows.Forms.SizeType]::Absolute, 264)))
[void]$actionsGrid.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle([System.Windows.Forms.SizeType]::Absolute, 264)))
[void]$actionsGrid.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Absolute, 70)))
[void]$actionsGrid.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Absolute, 70)))
Add-TableControl -Table $actionsLayout -Control $actionsGrid -Column 0 -Row 2

$indesignCard = New-TaskCard -Title "인디자인 일괄 인쇄" -BackColor "#A44836"
$indesignPdfCard = New-TaskCard -Title "인디자인 일괄 PDF 변환" -BackColor "#D1780F"
$photoshopCard = New-TaskCard -Title "포토샵 액션 실행" -BackColor "#2A6A93"
$acrobatCard = New-TaskCard -Title "아크로뱃 페이지 설정" -BackColor "#E60808"

Add-TableControl -Table $actionsGrid -Control $indesignCard -Column 0 -Row 0
Add-TableControl -Table $actionsGrid -Control $indesignPdfCard -Column 1 -Row 0
Add-TableControl -Table $actionsGrid -Control $photoshopCard -Column 0 -Row 1
Add-TableControl -Table $actionsGrid -Control $acrobatCard -Column 1 -Row 1

$utilityRow = New-Object System.Windows.Forms.FlowLayoutPanel
$utilityRow.Dock = "Fill"
$utilityRow.FlowDirection = "LeftToRight"
$utilityRow.WrapContents = $false
$utilityRow.Margin = New-Padding -Left 0 -Top 0 -Right 0 -Bottom 0
Add-TableControl -Table $actionsLayout -Control $utilityRow -Column 0 -Row 3

$settingsButton = New-Object System.Windows.Forms.Button
$settingsButton.Text = "설정 열기"
$settingsButton.Size = New-Object System.Drawing.Size(118, 32)
$settingsButton.Margin = New-Padding -Left 0 -Top 0 -Right 10 -Bottom 0
Set-FlatButtonAppearance -Button $settingsButton -BackColor $utilityBackColor -ForeColor $titleColor -BorderColor $borderColor -HoverColor $utilityHoverColor -BorderSize 1 -FontSize 9.5
$utilityRow.Controls.Add($settingsButton)

$logButton = New-Object System.Windows.Forms.Button
$logButton.Text = "최근 로그 보기"
$logButton.Size = New-Object System.Drawing.Size(126, 32)
Set-FlatButtonAppearance -Button $logButton -BackColor $utilityBackColor -ForeColor $titleColor -BorderColor $borderColor -HoverColor $utilityHoverColor -BorderSize 1 -FontSize 9.5
$utilityRow.Controls.Add($logButton)

$activityPanel = New-SectionPanel
$activityPanel.Margin = New-Padding -Left 0 -Top 0 -Right 0 -Bottom 0
$activityPanel.Padding = New-Padding -Left 18 -Top 14 -Right 18 -Bottom 14
Add-TableControl -Table $rootLayout -Control $activityPanel -Column 0 -Row 2

$activityLayout = New-Object System.Windows.Forms.TableLayoutPanel
$activityLayout.Dock = "Fill"
$activityLayout.ColumnCount = 1
$activityLayout.RowCount = 3
[void]$activityLayout.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle([System.Windows.Forms.SizeType]::Percent, 100)))
[void]$activityLayout.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Absolute, 30)))
[void]$activityLayout.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Absolute, 26)))
[void]$activityLayout.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Percent, 100)))
$activityPanel.Controls.Add($activityLayout)

$activityTitle = New-SectionLabel -Text "작업 상태" -FontSize 11 -Bold
$activityTitle.Margin = New-Padding -Left 0 -Top 0 -Right 0 -Bottom 0
Add-TableControl -Table $activityLayout -Control $activityTitle -Column 0 -Row 0

$activityHelp = New-Object System.Windows.Forms.Label
$activityHelp.AutoSize = $true
$activityHelp.ForeColor = $mutedColor
$activityHelp.Font = New-AppFont -Size 9
$activityHelp.Margin = New-Padding -Left 0 -Top 0 -Right 0 -Bottom 0
$activityHelp.Text = "최근 실행 결과와 현재 상태를 확인합니다."
Add-TableControl -Table $activityLayout -Control $activityHelp -Column 0 -Row 1

$statusShell = New-Object System.Windows.Forms.Panel
$statusShell.Dock = "Fill"
$statusShell.BackColor = $surfaceAltBackColor
$statusShell.BorderStyle = "FixedSingle"
$statusShell.Padding = New-Padding -Left 10 -Top 10 -Right 10 -Bottom 10
Add-TableControl -Table $activityLayout -Control $statusShell -Column 0 -Row 2

$script:StatusBox = New-Object System.Windows.Forms.TextBox
$script:StatusBox.Dock = "Fill"
$script:StatusBox.Multiline = $true
$script:StatusBox.ScrollBars = "Vertical"
$script:StatusBox.ReadOnly = $true
$script:StatusBox.BorderStyle = "None"
$script:StatusBox.BackColor = $surfaceAltBackColor
$script:StatusBox.ForeColor = $bodyColor
$script:StatusBox.Font = New-AppFont -Size 9
$script:StatusBox.Text = "준비됨.`r`nAdobe 앱을 연 뒤, 실행할 작업을 선택하세요."
$statusShell.Controls.Add($script:StatusBox)

Add-ClickHandlerRecursive -Control $indesignCard -Handler { Invoke-TaskAndReport -TaskName "InDesign" }
Add-ClickHandlerRecursive -Control $indesignPdfCard -Handler { Invoke-TaskAndReport -TaskName "InDesignPdf" }
Add-ClickHandlerRecursive -Control $photoshopCard -Handler { Invoke-TaskAndReport -TaskName "Photoshop" }
Add-ClickHandlerRecursive -Control $acrobatCard -Handler { Invoke-TaskAndReport -TaskName "Acrobat" }

$settingsButton.Add_Click({
    Open-AdobeToolboxConfig -RootPath $PSScriptRoot
    Set-StatusText ("설정 파일 열기: {0}" -f $paths.ConfigPath)
})

$logButton.Add_Click({
    Open-AdobeToolboxLog -RootPath $PSScriptRoot
    Set-StatusText ("로그 파일 열기: {0}" -f $paths.LogPath)
})

$helpButton.Add_Click({ Show-HelpDialog })

[void]$script:MainForm.ShowDialog()
