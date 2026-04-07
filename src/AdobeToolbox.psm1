Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

function Get-AdobeToolboxPaths {
    [CmdletBinding()]
    param([Parameter(Mandatory)] [string]$RootPath)

    [pscustomobject]@{
        RootPath               = $RootPath
        ConfigPath             = Join-Path $RootPath "config.json"
        LogDirectory           = Join-Path $RootPath "logs"
        LogPath                = Join-Path $RootPath "logs\toolbox.log"
        RuntimeDirectory       = Join-Path $RootPath "runtime"
        InDesignTemplatePath   = Join-Path $RootPath "src\templates\indesign\print-open-docs.jsx"
        InDesignPdfTemplatePath = Join-Path $RootPath "src\templates\indesign\export-open-docs-pdf.jsx"
        InDesignBridgeTemplatePath = Join-Path $RootPath "src\templates\indesign\toolbox-bridge.jsx"
        PhotoshopTemplatePath  = Join-Path $RootPath "src\templates\photoshop\apply-action-open-docs.jsx"
        InDesignAdapterPath    = Join-Path $RootPath "src\automation\indesign\run-jsx.vbs"
        PhotoshopAdapterPath   = Join-Path $RootPath "src\automation\photoshop\run-jsx.vbs"
        AcrobatAdapterPath     = Join-Path $RootPath "src\automation\acrobat\resize-open-pdfs.vbs"
        AcrobatHelperTemplatePath = Join-Path $RootPath "src\templates\acrobat\toolbox-helper.js"
        AcrobatHelperBuildPath = Join-Path $RootPath "runtime\AdobeToolboxAcrobat.js"
        InDesignBridgeQueuePath = Join-Path $RootPath "runtime\indesign-queue.json"
        InDesignBridgeResultPath = Join-Path $RootPath "runtime\indesign-bridge-result.json"
        InDesignBridgeStatusPath = Join-Path $RootPath "runtime\indesign-bridge-status.json"
        InDesignBridgeInstallPath = Join-Path $RootPath "runtime\AdobeToolboxBridge.jsx"
    }
}

function Initialize-AdobeToolbox {
    [CmdletBinding()]
    param([Parameter(Mandatory)] [string]$RootPath)

    $paths = Get-AdobeToolboxPaths -RootPath $RootPath

    foreach ($directory in @($paths.LogDirectory, $paths.RuntimeDirectory)) {
        if (-not (Test-Path -LiteralPath $directory)) {
            New-Item -ItemType Directory -Path $directory | Out-Null
        }
    }

    if (-not (Test-Path -LiteralPath $paths.LogPath)) {
        Set-Content -LiteralPath $paths.LogPath -Value "" -Encoding UTF8
    }
}

function Get-AdobeToolboxConfig {
    [CmdletBinding()]
    param([Parameter(Mandatory)] [string]$RootPath)

    $paths = Get-AdobeToolboxPaths -RootPath $RootPath
    if (-not (Test-Path -LiteralPath $paths.ConfigPath)) {
        throw "Missing config.json at $($paths.ConfigPath)"
    }

    $config = Get-Content -LiteralPath $paths.ConfigPath -Raw | ConvertFrom-Json

    foreach ($section in @("indesign", "photoshop", "acrobat")) {
        if (-not $config.PSObject.Properties.Name.Contains($section)) {
            throw "config.json is missing the '$section' section."
        }
    }

    return $config
}

function Test-DirectoryPathPopulated {
    param([string]$Path)

    if ([string]::IsNullOrWhiteSpace($Path)) {
        return $false
    }

    return (Test-Path -LiteralPath $Path -PathType Container)
}

function Open-AdobeToolboxConfig {
    [CmdletBinding()]
    param([Parameter(Mandatory)] [string]$RootPath)

    $paths = Get-AdobeToolboxPaths -RootPath $RootPath
    Start-Process notepad.exe $paths.ConfigPath | Out-Null
}

function Open-AdobeToolboxLog {
    [CmdletBinding()]
    param([Parameter(Mandatory)] [string]$RootPath)

    $paths = Get-AdobeToolboxPaths -RootPath $RootPath
    Start-Process notepad.exe $paths.LogPath | Out-Null
}

function New-AdobeTaskResult {
    param(
        [Parameter(Mandatory)] [string]$App,
        [bool]$Ok = $false,
        [string]$Message = ""
    )

    [ordered]@{
        ok           = $Ok
        app          = $App
        message      = $Message
        successCount = 0
        failureCount = 0
        items        = @()
    }
}

function ConvertTo-ResultObject {
    param([Parameter(Mandatory)] [string]$RawJson)

    try {
        return ($RawJson | ConvertFrom-Json -Depth 20)
    } catch {
        $fallback = New-AdobeTaskResult -App "unknown" -Ok:$false -Message "Failed to parse task output: $($_.Exception.Message)"
        $fallback.items += [pscustomobject]@{
            name       = "raw-output"
            status     = "error"
            message    = $RawJson
            outputPath = ""
        }
        $fallback.failureCount = 1
        return [pscustomobject]$fallback
    }
}

function Write-AdobeToolboxLog {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [string]$RootPath,
        [Parameter(Mandatory)] [psobject]$Result
    )

    $paths = Get-AdobeToolboxPaths -RootPath $RootPath
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"

    $header = "[{0}] {1} ok={2} success={3} failure={4} message={5}" -f `
        $timestamp,
        $Result.app,
        $Result.ok,
        $Result.successCount,
        $Result.failureCount,
        ($Result.message -replace "[\r\n]+", " ")

    Add-Content -LiteralPath $paths.LogPath -Value $header -Encoding UTF8

    foreach ($item in @($Result.items)) {
        $line = "  - {0} | {1} | {2}{3}" -f `
            $item.status,
            $item.name,
            ($item.message -replace "[\r\n]+", " "),
            $(if ($item.outputPath) { " | output=$($item.outputPath)" } else { "" })

        Add-Content -LiteralPath $paths.LogPath -Value $line -Encoding UTF8
    }

    Add-Content -LiteralPath $paths.LogPath -Value "" -Encoding UTF8
}

function Format-AdobeTaskResult {
    [CmdletBinding()]
    param([Parameter(Mandatory)] [psobject]$Result)

    $lines = @(
        ("App: {0}" -f $Result.app),
        ("OK: {0}" -f $Result.ok),
        ("Success: {0}" -f $Result.successCount),
        ("Failure: {0}" -f $Result.failureCount),
        ("Message: {0}" -f $Result.message)
    )

    foreach ($item in @($Result.items) | Select-Object -First 8) {
        $suffix = if ($item.outputPath) { " -> $($item.outputPath)" } else { "" }
        $lines += ("[{0}] {1}: {2}{3}" -f $item.status, $item.name, $item.message, $suffix)
    }

    return ($lines -join [Environment]::NewLine)
}

function Test-AppIsRunning {
    param([Parameter(Mandatory)] [string[]]$ProcessNames)
    return [bool](Get-Process -Name $ProcessNames -ErrorAction SilentlyContinue)
}

function Get-PhotoshopActionOptions {
    [CmdletBinding()]
    param([Parameter(Mandatory)] [psobject]$PhotoshopConfig)

    $options = @()

    if ($PhotoshopConfig.PSObject.Properties.Name.Contains("actionOptions")) {
        foreach ($entry in @($PhotoshopConfig.actionOptions)) {
            if (-not $entry) {
                continue
            }

            $actionSet = [string]$entry.actionSet
            $actionName = [string]$entry.actionName
            if ([string]::IsNullOrWhiteSpace($actionSet) -or [string]::IsNullOrWhiteSpace($actionName)) {
                continue
            }

            $label = [string]$entry.label
            if ([string]::IsNullOrWhiteSpace($label)) {
                $label = $actionName
            }

            $options += [pscustomobject]@{
                label      = $label
                actionSet  = $actionSet
                actionName = $actionName
            }
        }
    }

    if ($options.Count -eq 0 -and
        $PhotoshopConfig.PSObject.Properties.Name.Contains("actionSet") -and
        $PhotoshopConfig.PSObject.Properties.Name.Contains("actionName") -and
        -not [string]::IsNullOrWhiteSpace([string]$PhotoshopConfig.actionSet) -and
        -not [string]::IsNullOrWhiteSpace([string]$PhotoshopConfig.actionName)) {

        $options += [pscustomobject]@{
            label      = [string]$PhotoshopConfig.actionName
            actionSet  = [string]$PhotoshopConfig.actionSet
            actionName = [string]$PhotoshopConfig.actionName
        }
    }

    return @($options)
}

function New-RuntimeTemplateFile {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [string]$TemplatePath,
        [Parameter(Mandatory)] [string]$RuntimePath,
        [Parameter(Mandatory)] [psobject]$ConfigSection
    )

    $template = Get-Content -LiteralPath $TemplatePath -Raw
    $configJson = $ConfigSection | ConvertTo-Json -Depth 20 -Compress
    $content = $template.Replace("__CONFIG_JSON__", $configJson)
    Set-Content -LiteralPath $RuntimePath -Value $content -Encoding UTF8
    return $RuntimePath
}

function New-ExpandedTemplateFile {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [string]$TemplatePath,
        [Parameter(Mandatory)] [string]$OutputPath,
        [Parameter(Mandatory)] [hashtable]$Tokens
    )

    $content = Get-Content -LiteralPath $TemplatePath -Raw
    foreach ($key in $Tokens.Keys) {
        $content = $content.Replace($key, [string]$Tokens[$key])
    }
    Set-Content -LiteralPath $OutputPath -Value $content -Encoding UTF8
    return $OutputPath
}

function Invoke-WScriptAdapter {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [string]$AdapterPath,
        [Parameter(Mandatory)] [string[]]$Arguments,
        [Parameter(Mandatory)] [string]$ResultPath,
        [Parameter(Mandatory)] [string]$AppName,
        [int]$TimeoutSeconds = 240
    )

    if (Test-Path -LiteralPath $ResultPath) {
        Remove-Item -LiteralPath $ResultPath -Force
    }

    $wscriptPath = Join-Path $env:SystemRoot "System32\wscript.exe"
    $quotedArguments = @(
        ('"{0}"' -f $AdapterPath)
    )

    foreach ($argument in $Arguments) {
        $quotedArguments += ('"{0}"' -f $argument)
    }

    $quotedArgumentString = $quotedArguments -join " "

    $process = Start-Process -FilePath $wscriptPath `
        -ArgumentList $quotedArgumentString `
        -WindowStyle Hidden `
        -PassThru

    if (-not $process.WaitForExit($TimeoutSeconds * 1000)) {
        try { $process.Kill() } catch { }
        $timeout = New-AdobeTaskResult -App $AppName -Ok:$false -Message "$AppName adapter timed out."
        $timeout.failureCount = 1
        $timeout.items += [pscustomobject]@{
            name       = "$AppName adapter"
            status     = "error"
            message    = "The adapter did not finish within $TimeoutSeconds seconds."
            outputPath = ""
        }
        return [pscustomobject]$timeout
    }

    if (-not (Test-Path -LiteralPath $ResultPath)) {
        $missing = New-AdobeTaskResult -App $AppName -Ok:$false -Message "$AppName adapter did not return a result file."
        $missing.failureCount = 1
        $missing.items += [pscustomobject]@{
            name       = "$AppName adapter"
            status     = "error"
            message    = "Expected result file was not created."
            outputPath = ""
        }
        return [pscustomobject]$missing
    }

    return ConvertTo-ResultObject -RawJson (Get-Content -LiteralPath $ResultPath -Raw)
}

function Get-PreferredInDesignProgId {
    param([Parameter(Mandatory)] [string]$RootPath)

    $config = Get-AdobeToolboxConfig -RootPath $RootPath
    $installed = @(
        @{ Year = "2026"; Path = "C:\Program Files\Adobe\Adobe InDesign 2026\InDesign.exe"; ProgId = "InDesign.Application.2026" },
        @{ Year = "2025"; Path = "C:\Program Files\Adobe\Adobe InDesign 2025\InDesign.exe"; ProgId = "InDesign.Application.2025" }
    ) | Where-Object { Test-Path -LiteralPath $_.Path }

    foreach ($candidate in $installed) {
        if ($candidate.Year -eq "2026") {
            return $candidate.ProgId
        }
    }

    if ($installed.Count -gt 0) {
        return $installed[0].ProgId
    }

    return "InDesign.Application"
}

function Test-InDesignBridgeAlive {
    [CmdletBinding()]
    param([Parameter(Mandatory)] [string]$RootPath)

    $paths = Get-AdobeToolboxPaths -RootPath $RootPath
    if (-not (Test-Path -LiteralPath $paths.InDesignBridgeStatusPath)) {
        return $false
    }

    $lastWrite = (Get-Item -LiteralPath $paths.InDesignBridgeStatusPath).LastWriteTime
    return (((Get-Date) - $lastWrite).TotalSeconds -lt 30)
}

function Invoke-InDesignBridgeTask {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [string]$RootPath,
        [Parameter(Mandatory)] [psobject]$ConfigSection,
        [Parameter(Mandatory)] [string]$TaskName,
        [int]$TimeoutSeconds = 90
    )

    $paths = Get-AdobeToolboxPaths -RootPath $RootPath
    $queuePayload = [pscustomobject]@{
        task   = $TaskName
        config = $ConfigSection
    }

    if (Test-Path -LiteralPath $paths.InDesignBridgeResultPath) {
        Remove-Item -LiteralPath $paths.InDesignBridgeResultPath -Force
    }

    $queuePayload | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $paths.InDesignBridgeQueuePath -Encoding UTF8

    $timeoutAt = (Get-Date).AddSeconds($TimeoutSeconds)
    while ((Get-Date) -lt $timeoutAt) {
        if (Test-Path -LiteralPath $paths.InDesignBridgeResultPath) {
            $raw = Get-Content -LiteralPath $paths.InDesignBridgeResultPath -Raw
            return (ConvertTo-ResultObject -RawJson $raw)
        }
        Start-Sleep -Milliseconds 500
    }

    $timeout = New-AdobeTaskResult -App "InDesign" -Ok:$false -Message "Timed out waiting for the InDesign bridge to process the request."
    $timeout.failureCount = 1
    $timeout.items += [pscustomobject]@{
        name       = "InDesign bridge"
        status     = "error"
        message    = "The bridge did not finish within $TimeoutSeconds seconds. Run AdobeToolboxBridge.jsx from InDesign Scripts Panel once, or restart InDesign if the startup helper was installed."
        outputPath = ""
    }
    return [pscustomobject]$timeout
}

function Ensure-InDesignBridgeTemplate {
    [CmdletBinding()]
    param([Parameter(Mandatory)] [string]$RootPath)

    $paths = Get-AdobeToolboxPaths -RootPath $RootPath
    $tokens = @{
        "__QUEUE_PATH__"  = ($paths.InDesignBridgeQueuePath -replace "\\", "/")
        "__RESULT_PATH__" = ($paths.InDesignBridgeResultPath -replace "\\", "/")
        "__STATUS_PATH__" = ($paths.InDesignBridgeStatusPath -replace "\\", "/")
    }

    New-ExpandedTemplateFile -TemplatePath $paths.InDesignBridgeTemplatePath -OutputPath $paths.InDesignBridgeInstallPath -Tokens $tokens | Out-Null
    return $paths.InDesignBridgeInstallPath
}

function Ensure-AcrobatHelperTemplate {
    [CmdletBinding()]
    param([Parameter(Mandatory)] [string]$RootPath)

    $paths = Get-AdobeToolboxPaths -RootPath $RootPath
    Copy-Item -LiteralPath $paths.AcrobatHelperTemplatePath -Destination $paths.AcrobatHelperBuildPath -Force
    return $paths.AcrobatHelperBuildPath
}

function Invoke-InDesignTask {
    [CmdletBinding()]
    param([Parameter(Mandatory)] [string]$RootPath)

    if (-not (Test-AppIsRunning -ProcessNames @("InDesign"))) {
        $notRunning = New-AdobeTaskResult -App "InDesign" -Ok:$false -Message "InDesign is not running. Open InDesign and the target documents, then retry."
        $notRunning.failureCount = 1
        $notRunning.items += [pscustomobject]@{
            name       = "InDesign"
            status     = "error"
            message    = "Could not attach because InDesign is not running."
            outputPath = ""
        }
        $psResult = [pscustomobject]$notRunning
        Write-AdobeToolboxLog -RootPath $RootPath -Result $psResult
        return $psResult
    }

    $paths = Get-AdobeToolboxPaths -RootPath $RootPath
    $config = Get-AdobeToolboxConfig -RootPath $RootPath
    $runtimeScriptPath = Join-Path $paths.RuntimeDirectory "indesign-run.jsx"
    $resultPath = Join-Path $paths.RuntimeDirectory "indesign-result.json"
    $progId = Get-PreferredInDesignProgId -RootPath $RootPath

    $inDesignConfig = [pscustomobject]@{
        printerPreset = [string]$config.indesign.printerPreset
        showPrintDialog = [bool]$config.indesign.showPrintDialog
        stopOnError = [bool]$config.indesign.stopOnError
        progId = $progId
    }

    Ensure-InDesignBridgeTemplate -RootPath $RootPath | Out-Null

    if (Test-InDesignBridgeAlive -RootPath $RootPath) {
        $result = Invoke-InDesignBridgeTask -RootPath $RootPath -ConfigSection $inDesignConfig -TaskName "print-open-docs" -TimeoutSeconds 300
        Write-AdobeToolboxLog -RootPath $RootPath -Result $result
        return $result
    }

    New-RuntimeTemplateFile -TemplatePath $paths.InDesignTemplatePath -RuntimePath $runtimeScriptPath -ConfigSection $inDesignConfig | Out-Null
    $result = Invoke-WScriptAdapter -AdapterPath $paths.InDesignAdapterPath -Arguments @($runtimeScriptPath, $resultPath) -ResultPath $resultPath -AppName "InDesign"

    if (-not $result.ok -and (Test-AppIsRunning -ProcessNames @("InDesign"))) {
        $bridgeHint = "Could not attach directly to InDesign. Run runtime\\AdobeToolboxBridge.jsx once from InDesign Scripts Panel, or install it into InDesign startup/scripts folders for persistent control."
        if ($result.items.Count -gt 0) {
            $result.items[0].message = $bridgeHint
        } else {
            $result.failureCount = 1
            $result.items += [pscustomobject]@{
                name       = "InDesign"
                status     = "error"
                message    = $bridgeHint
                outputPath = ""
            }
        }
        $result.message = $bridgeHint
    }

    Write-AdobeToolboxLog -RootPath $RootPath -Result $result
    return $result
}

function Invoke-InDesignPdfTask {
    [CmdletBinding()]
    param([Parameter(Mandatory)] [string]$RootPath)

    if (-not (Test-AppIsRunning -ProcessNames @("InDesign"))) {
        $notRunning = New-AdobeTaskResult -App "InDesign PDF" -Ok:$false -Message "InDesign is not running. Open InDesign and the target documents, then retry."
        $notRunning.failureCount = 1
        $notRunning.items += [pscustomobject]@{
            name       = "InDesign"
            status     = "error"
            message    = "Could not attach because InDesign is not running."
            outputPath = ""
        }
        $psResult = [pscustomobject]$notRunning
        Write-AdobeToolboxLog -RootPath $RootPath -Result $psResult
        return $psResult
    }

    $paths = Get-AdobeToolboxPaths -RootPath $RootPath
    $config = Get-AdobeToolboxConfig -RootPath $RootPath

    if (-not (Test-DirectoryPathPopulated -Path ([string]$config.indesign.pdfOutputFolder))) {
        $invalid = New-AdobeTaskResult -App "InDesign PDF" -Ok:$false -Message "indesign.pdfOutputFolder must point to an existing folder."
        $invalid.failureCount = 1
        $invalid.items += [pscustomobject]@{
            name       = "config.json"
            status     = "error"
            message    = "Missing or invalid indesign.pdfOutputFolder."
            outputPath = ""
        }
        $result = [pscustomobject]$invalid
        Write-AdobeToolboxLog -RootPath $RootPath -Result $result
        return $result
    }

    $runtimeScriptPath = Join-Path $paths.RuntimeDirectory "indesign-pdf-run.jsx"
    $resultPath = Join-Path $paths.RuntimeDirectory "indesign-pdf-result.json"
    $inDesignConfig = [pscustomobject]@{
        pdfOutputFolder       = [string]$config.indesign.pdfOutputFolder
        pdfPresetName         = [string]$config.indesign.pdfPresetName
        pdfPageRange          = [string]$config.indesign.pdfPageRange
        pdfExportAsSinglePages = [bool]$config.indesign.pdfExportAsSinglePages
        pdfOverwriteExisting  = [bool]$config.indesign.pdfOverwriteExisting
        stopOnError           = [bool]$config.indesign.stopOnError
    }

    Ensure-InDesignBridgeTemplate -RootPath $RootPath | Out-Null

    if (Test-InDesignBridgeAlive -RootPath $RootPath) {
        $result = Invoke-InDesignBridgeTask -RootPath $RootPath -ConfigSection $inDesignConfig -TaskName "export-open-docs-pdf" -TimeoutSeconds 1200
        Write-AdobeToolboxLog -RootPath $RootPath -Result $result
        return $result
    }

    New-RuntimeTemplateFile -TemplatePath $paths.InDesignPdfTemplatePath -RuntimePath $runtimeScriptPath -ConfigSection $inDesignConfig | Out-Null
    $result = Invoke-WScriptAdapter -AdapterPath $paths.InDesignAdapterPath -Arguments @($runtimeScriptPath, $resultPath) -ResultPath $resultPath -AppName "InDesign PDF"

    if (-not $result.ok -and (Test-AppIsRunning -ProcessNames @("InDesign"))) {
        $bridgeHint = "Could not attach directly to InDesign. Run runtime\\AdobeToolboxBridge.jsx once from InDesign Scripts Panel, or install it into InDesign startup/scripts folders for persistent control."
        if ($result.items.Count -gt 0) {
            $result.items[0].message = $bridgeHint
        } else {
            $result.failureCount = 1
            $result.items += [pscustomobject]@{
                name       = "InDesign PDF"
                status     = "error"
                message    = $bridgeHint
                outputPath = ""
            }
        }
        $result.message = $bridgeHint
    }

    Write-AdobeToolboxLog -RootPath $RootPath -Result $result
    return $result
}

function Invoke-PhotoshopTask {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [string]$RootPath,
        [string]$ActionSetOverride,
        [string]$ActionNameOverride,
        [string]$ActionLabelOverride
    )

    if (-not (Test-AppIsRunning -ProcessNames @("Photoshop"))) {
        $notRunning = New-AdobeTaskResult -App "Photoshop" -Ok:$false -Message "Photoshop is not running. Open Photoshop and the target documents, then retry."
        $notRunning.failureCount = 1
        $notRunning.items += [pscustomobject]@{
            name       = "Photoshop"
            status     = "error"
            message    = "Could not attach because Photoshop is not running."
            outputPath = ""
        }
        $psResult = [pscustomobject]$notRunning
        Write-AdobeToolboxLog -RootPath $RootPath -Result $psResult
        return $psResult
    }

    $paths = Get-AdobeToolboxPaths -RootPath $RootPath
    $config = Get-AdobeToolboxConfig -RootPath $RootPath

    $resolvedActionSet = $ActionSetOverride
    $resolvedActionName = $ActionNameOverride
    $resolvedActionLabel = $ActionLabelOverride

    if ([string]::IsNullOrWhiteSpace($resolvedActionSet) -or [string]::IsNullOrWhiteSpace($resolvedActionName)) {
        $options = Get-PhotoshopActionOptions -PhotoshopConfig $config.photoshop
        if ($options.Count -eq 1) {
            $resolvedActionSet = [string]$options[0].actionSet
            $resolvedActionName = [string]$options[0].actionName
            $resolvedActionLabel = [string]$options[0].label
        }
    }

    if ([string]::IsNullOrWhiteSpace($resolvedActionSet) -or [string]::IsNullOrWhiteSpace($resolvedActionName)) {
        $invalid = New-AdobeTaskResult -App "Photoshop" -Ok:$false -Message "config.json must define photoshop.actionSet and photoshop.actionName."
        $invalid.failureCount = 1
        $invalid.items += [pscustomobject]@{
            name       = "config.json"
            status     = "error"
            message    = "Missing Photoshop actionSet/actionName or Photoshop actionOptions."
            outputPath = ""
        }
        Write-AdobeToolboxLog -RootPath $RootPath -Result ([pscustomobject]$invalid)
        return [pscustomobject]$invalid
    }

    if ([string]::IsNullOrWhiteSpace($resolvedActionLabel)) {
        $resolvedActionLabel = $resolvedActionName
    }

    $runtimeScriptPath = Join-Path $paths.RuntimeDirectory "photoshop-run.jsx"
    $resultPath = Join-Path $paths.RuntimeDirectory "photoshop-result.json"
    $psConfig = [pscustomobject]@{
        actionSet = [string]$resolvedActionSet
        actionName = [string]$resolvedActionName
        actionLabel = [string]$resolvedActionLabel
        stopOnError = [bool]$config.photoshop.stopOnError
        saveAfterRun = [bool]$config.photoshop.saveAfterRun
    }

    New-RuntimeTemplateFile -TemplatePath $paths.PhotoshopTemplatePath -RuntimePath $runtimeScriptPath -ConfigSection $psConfig | Out-Null
    $result = Invoke-WScriptAdapter -AdapterPath $paths.PhotoshopAdapterPath -Arguments @($runtimeScriptPath, $resultPath) -ResultPath $resultPath -AppName "Photoshop"
    Write-AdobeToolboxLog -RootPath $RootPath -Result $result
    return $result
}

function Convert-MmToPoints {
    param([Parameter(Mandatory)] [double]$Millimeters)
    return [math]::Round(($Millimeters * 72.0 / 25.4), 4)
}

function Invoke-AcrobatTask {
    [CmdletBinding()]
    param([Parameter(Mandatory)] [string]$RootPath)

    if (-not (Test-AppIsRunning -ProcessNames @("Acrobat"))) {
        $notRunning = New-AdobeTaskResult -App "Acrobat" -Ok:$false -Message "Acrobat is not running. Open Acrobat and the target PDFs, then retry."
        $notRunning.failureCount = 1
        $notRunning.items += [pscustomobject]@{
            name       = "Acrobat"
            status     = "error"
            message    = "Could not attach because Acrobat is not running."
            outputPath = ""
        }
        $psResult = [pscustomobject]$notRunning
        Write-AdobeToolboxLog -RootPath $RootPath -Result $psResult
        return $psResult
    }

    $config = Get-AdobeToolboxConfig -RootPath $RootPath
    $paths = Get-AdobeToolboxPaths -RootPath $RootPath
    if ($config.acrobat.pageBox -notin @("Crop", "Media")) {
        $invalid = New-AdobeTaskResult -App "Acrobat" -Ok:$false -Message "acrobat.pageBox must be either 'Crop' or 'Media'."
        $invalid.failureCount = 1
        $invalid.items += [pscustomobject]@{
            name       = "config.json"
            status     = "error"
            message    = "Unsupported Acrobat pageBox value."
            outputPath = ""
        }
        $result = [pscustomobject]$invalid
        Write-AdobeToolboxLog -RootPath $RootPath -Result $result
        return $result
    }

    $resultPath = Join-Path $paths.RuntimeDirectory "acrobat-result.json"
    $marginTopPt = Convert-MmToPoints -Millimeters ([double]$config.acrobat.marginTopMm)
    $marginBottomPt = Convert-MmToPoints -Millimeters ([double]$config.acrobat.marginBottomMm)
    $marginLeftPt = Convert-MmToPoints -Millimeters ([double]$config.acrobat.marginLeftMm)
    $marginRightPt = Convert-MmToPoints -Millimeters ([double]$config.acrobat.marginRightMm)
    $result = Invoke-WScriptAdapter -AdapterPath $paths.AcrobatAdapterPath -Arguments @(
        $resultPath,
        [string]$marginTopPt,
        [string]$marginBottomPt,
        [string]$marginLeftPt,
        [string]$marginRightPt
    ) -ResultPath $resultPath -AppName "Acrobat"

    Write-AdobeToolboxLog -RootPath $RootPath -Result $result
    return $result
}

function Invoke-AdobeTask {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateSet("InDesign", "InDesignPdf", "Photoshop", "Acrobat")]
        [string]$TaskName,

        [Parameter(Mandatory)]
        [string]$RootPath,

        [string]$ActionSetOverride,
        [string]$ActionNameOverride,
        [string]$ActionLabelOverride
    )

    switch ($TaskName) {
        "InDesign" { return Invoke-InDesignTask -RootPath $RootPath }
        "InDesignPdf" { return Invoke-InDesignPdfTask -RootPath $RootPath }
        "Photoshop" {
            return Invoke-PhotoshopTask `
                -RootPath $RootPath `
                -ActionSetOverride $ActionSetOverride `
                -ActionNameOverride $ActionNameOverride `
                -ActionLabelOverride $ActionLabelOverride
        }
        "Acrobat" { return Invoke-AcrobatTask -RootPath $RootPath }
    }
}

Export-ModuleMember -Function @(
    "Ensure-AcrobatHelperTemplate",
    "Ensure-InDesignBridgeTemplate",
    "Format-AdobeTaskResult",
    "Get-AdobeToolboxPaths",
    "Get-AdobeToolboxConfig",
    "Get-PhotoshopActionOptions",
    "Initialize-AdobeToolbox",
    "Invoke-AdobeTask",
    "Open-AdobeToolboxConfig",
    "Open-AdobeToolboxLog"
)
