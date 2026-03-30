[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

Import-Module (Join-Path $PSScriptRoot "src\AdobeToolbox.psm1") -Force

$root = $PSScriptRoot
$helperSource = Ensure-AcrobatHelperTemplate -RootPath $root
$targetDirectory = "C:\Users\admin\AppData\Roaming\Adobe\Acrobat\DC\JavaScripts"

if (-not (Test-Path -LiteralPath $targetDirectory)) {
    New-Item -ItemType Directory -Path $targetDirectory -Force | Out-Null
}

$destination = Join-Path $targetDirectory "AdobeToolboxAcrobat.js"
Copy-Item -LiteralPath $helperSource -Destination $destination -Force

"Installed Acrobat helper:"
$destination
