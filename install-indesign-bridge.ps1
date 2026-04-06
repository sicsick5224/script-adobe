[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

Import-Module (Join-Path $PSScriptRoot "src\AdobeToolbox.psm1") -Force

$root = $PSScriptRoot
$bridgeSource = Ensure-InDesignBridgeTemplate -RootPath $root

$candidateRoots = @(
    "C:\Users\admin\AppData\Roaming\Adobe\InDesign\Version 21.0\ko_KR\Scripts",
    "C:\Users\admin\AppData\Roaming\Adobe\InDesign\Version 20.0\ko_KR\Scripts",
    "C:\Users\admin\AppData\Roaming\Adobe\InDesign\Version 20.0\ja_JP\Scripts",
    "C:\Users\admin\AppData\Roaming\Adobe\InDesign\Version 20.0-J\ko_KR\Scripts",
    "C:\Program Files\Adobe\Adobe InDesign 2026\Scripts",
    "C:\Program Files\Adobe\Adobe InDesign 2025\Scripts"
)

$installed = @()
$skipped = @()

foreach ($scriptsRoot in $candidateRoots) {
    if (-not (Test-Path -LiteralPath $scriptsRoot)) {
        continue
    }

    $panelPath = Join-Path $scriptsRoot "Scripts Panel"
    $startupPath = Join-Path $scriptsRoot "startup scripts"

    foreach ($target in @($panelPath, $startupPath)) {
        if (-not (Test-Path -LiteralPath $target)) {
            New-Item -ItemType Directory -Path $target -Force | Out-Null
        }

        $destination = Join-Path $target "AdobeToolboxBridge.jsx"
        try {
            Copy-Item -LiteralPath $bridgeSource -Destination $destination -Force
            $installed += $destination
        } catch {
            $skipped += ("{0} :: {1}" -f $destination, $_.Exception.Message)
        }
    }
}

if ($installed.Count -eq 0) {
    throw "Could not find any writable InDesign user Scripts folders."
}

"Installed bridge files:"
$installed | ForEach-Object { $_ }

if ($skipped.Count -gt 0) {
    ""
    "Skipped bridge targets:"
    $skipped | ForEach-Object { $_ }
}
