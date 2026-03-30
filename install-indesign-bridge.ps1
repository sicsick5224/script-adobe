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
    "C:\Users\admin\AppData\Roaming\Adobe\InDesign\Version 20.0-J\ko_KR\Scripts"
)

$installed = @()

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
        Copy-Item -LiteralPath $bridgeSource -Destination $destination -Force
        $installed += $destination
    }
}

if ($installed.Count -eq 0) {
    throw "Could not find any writable InDesign user Scripts folders."
}

"Installed bridge files:"
$installed | ForEach-Object { $_ }
