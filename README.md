# Adobe Toolbox v1

`launcher.ps1` is a PowerShell 7 GUI that attaches only to Adobe apps that are already running.

## What It Does

- InDesign: prints every currently open document.
- InDesign PDF: exports every currently open document to PDF with a shared preset and output folder.
- Photoshop: applies a selected configured action to every currently open document.
- Acrobat: crops every currently open PDF, saves the original file, and closes it.

## Important Behavior

- The launcher does not open InDesign, Photoshop, or Acrobat for you.
- Each button only runs if the target app is already open.
- InDesign PDF exports only to the folder configured in `config.json`.
- Photoshop can use one or more configured action options, and the launcher will let you choose one before running.
- Acrobat uses fixed crop margins and then saves/closes each open document.

## Run

1. Open the Adobe app you want to work in.
2. Open the target documents inside that app.
3. Edit `config.json` as needed.
4. Run:

```powershell
pwsh -File .\launcher.ps1
```

Or double-click:

```text
run-launcher.bat
```

## InDesign First-Time Setup

- If direct attach to the already-running InDesign instance fails on your machine, install and use the bridge helper.
- The bridge installer is:

```powershell
powershell -ExecutionPolicy Bypass -File .\install-indesign-bridge.ps1
```

- If InDesign was already open when you installed it, run `AdobeToolboxBridge.jsx` once from InDesign `Window > Utilities > Scripts`.
- After that first manual run, the launcher can send print commands through the bridge.
- On later launches, the copy in `startup scripts` should allow the bridge to start automatically when InDesign opens.

## Acrobat First-Time Setup

- Install the Acrobat helper once:

```powershell
powershell -ExecutionPolicy Bypass -File .\install-acrobat-helper.ps1
```

- The helper is installed into your Acrobat user `JavaScripts` folder.
- Restart Acrobat after installing it so the helper script is loaded.
- After restart, `Run Acrobat` will use the internal helper to resize page boxes more reliably.

## Config Keys

```json
{
  "indesign": {
    "printerPreset": "",
    "showPrintDialog": false,
    "stopOnError": false,
    "pdfOutputFolder": "D:\\InDesign PDF Output",
    "pdfPresetName": "고품질 인쇄",
    "pdfPageRange": "All",
    "pdfExportAsSinglePages": false,
    "pdfOverwriteExisting": true
  },
  "photoshop": {
    "actionSet": "",
    "actionName": "",
    "actionOptions": [
      {
        "label": "Add-jpg",
        "actionSet": "Work",
        "actionName": "Add-jpg"
      },
      {
        "label": "Web-add",
        "actionSet": "Work",
        "actionName": "Web-add"
      }
    ],
    "stopOnError": false,
    "saveAfterRun": false
  },
  "acrobat": {
    "targetPreset": "208x282mm",
    "marginTopMm": 7.41,
    "marginBottomMm": 7.41,
    "marginLeftMm": 7.41,
    "marginRightMm": 7.41,
    "pageBox": "Crop",
    "saveMode": "overwrite",
    "outputSuffix": "",
    "outputDirectory": ""
  }
}
```

## Files

- `launcher.ps1`: GUI launcher.
- `config.json`: shared settings.
- `src/AdobeToolbox.psm1`: main task logic, logging, and adapter orchestration.
- `src/templates/indesign/print-open-docs.jsx`: InDesign JSX template.
- `src/templates/indesign/export-open-docs-pdf.jsx`: InDesign PDF export JSX template.
- `src/templates/photoshop/apply-action-open-docs.jsx`: Photoshop JSX template.
- `src/automation/indesign/run-jsx.vbs`: attach-to-running InDesign wrapper.
- `src/automation/photoshop/run-jsx.vbs`: attach-to-running Photoshop wrapper.
- `src/automation/acrobat/resize-open-pdfs.vbs`: attach-to-running Acrobat wrapper.
- `logs/toolbox.log`: appended execution log.

## Caveats

- All three apps are driven through attach-to-running automation wrappers. If a COM/OLE bridge is blocked on a specific machine, the launcher will report the error in the status panel and the log.
- InDesign PDF export requires `indesign.pdfOutputFolder` to point to an existing folder and `indesign.pdfPresetName` to match an installed Adobe PDF preset exactly.
- Photoshop action set and action names must exactly match what is shown in the Actions panel, including spaces.
- Acrobat currently follows `crop -> save original -> close`, and the copy-save fields are left blank for compatibility.
