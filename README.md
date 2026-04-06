# Adobe Toolbox v1

`launcher.ps1`은 이미 실행 중인 Adobe 앱에만 붙어서 반복 작업을 실행하는 PowerShell 7 GUI입니다.

## 주요 기능

- InDesign: 현재 열려 있는 모든 문서를 인쇄
- InDesign PDF: 현재 열려 있는 모든 문서를 같은 PDF 설정으로 지정 폴더에 내보내기
- Photoshop: 현재 열려 있는 모든 문서에 같은 액션 적용
- Acrobat: 현재 열려 있는 모든 PDF를 crop 후 저장하고 닫기

## 동작 방식

- 런처가 InDesign, Photoshop, Acrobat을 새로 실행하지는 않습니다.
- 각 버튼은 해당 앱이 이미 실행 중일 때만 동작합니다.
- InDesign PDF는 `config.json`에 적은 폴더로만 저장합니다.
- Photoshop은 `config.json`에 등록한 액션 후보 중 하나를 실행 전에 선택할 수 있습니다.
- Acrobat은 고정된 여백 기준으로 crop 후 원본 저장, 닫기 순서로 처리합니다.

## 실행 방법

1. 작업할 Adobe 앱을 먼저 실행합니다.
2. 해당 앱 안에서 대상 문서를 엽니다.
3. 필요하면 `config.json`을 수정합니다.
4. 아래 명령으로 실행합니다.

```powershell
pwsh -File .\launcher.ps1
```

또는 아래 파일을 더블클릭해도 됩니다.

```text
run-launcher.bat
```

## InDesign 최초 설정

- PC 환경에 따라 이미 켜져 있는 InDesign에 직접 attach가 안 될 수 있습니다.
- 그 경우 브리지 스크립트를 설치해서 사용합니다.

```powershell
powershell -ExecutionPolicy Bypass -File .\install-indesign-bridge.ps1
```

- 설치할 때 InDesign이 이미 켜져 있었다면 `창 > 유틸리티 > 스크립트`에서 `AdobeToolboxBridge.jsx`를 한 번 직접 실행해야 할 수 있습니다.
- 이후에는 런처가 브리지를 통해 InDesign 인쇄/PDF 내보내기 작업을 전달합니다.
- 일부 환경에서는 `startup scripts`만으로 자동 시작이 안정적이지 않을 수 있으니, 문제가 있으면 `Scripts Panel`에서 직접 한 번 실행하면 됩니다.

## Acrobat 최초 설정

- Acrobat helper는 한 번 설치하면 됩니다.

```powershell
powershell -ExecutionPolicy Bypass -File .\install-acrobat-helper.ps1
```

- helper는 Acrobat 사용자 `JavaScripts` 폴더에 설치됩니다.
- 설치 후 Acrobat을 다시 실행해야 helper가 로드됩니다.

## 설정 키 예시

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

## 주요 파일

- `launcher.ps1`: 메인 GUI 런처
- `config.json`: 공용 설정 파일
- `src/AdobeToolbox.psm1`: 작업 실행, 로깅, 어댑터 연결
- `src/templates/indesign/print-open-docs.jsx`: InDesign 인쇄 JSX
- `src/templates/indesign/export-open-docs-pdf.jsx`: InDesign PDF 내보내기 JSX
- `src/templates/indesign/toolbox-bridge.jsx`: InDesign 브리지 JSX
- `src/templates/photoshop/apply-action-open-docs.jsx`: Photoshop 액션 실행 JSX
- `src/automation/indesign/run-jsx.vbs`: 실행 중인 InDesign에 붙는 VBS 래퍼
- `src/automation/photoshop/run-jsx.vbs`: 실행 중인 Photoshop에 붙는 VBS 래퍼
- `src/automation/acrobat/resize-open-pdfs.vbs`: 실행 중인 Acrobat에 붙는 VBS 래퍼
- `logs/toolbox.log`: 작업 로그

## 주의 사항

- 세 앱 모두 실행 중인 인스턴스에 attach하는 자동화 방식입니다.
- InDesign PDF 내보내기는 `indesign.pdfOutputFolder`가 실제 존재하는 폴더여야 하고, `indesign.pdfPresetName`은 설치된 Adobe PDF 사전 설정 이름과 맞아야 합니다.
- 현재 InDesign PDF는 문서당 PDF 1개를 생성합니다. 페이지별 PDF 분할은 꺼져 있습니다.
- InDesign PDF 내보내기 시 `재단선 표시`와 `문서 도련 설정 사용`은 강제로 켜고, 다른 프린터 표시는 끕니다.
- Photoshop 액션 세트명과 액션명은 액션 패널에 보이는 이름과 띄어쓰기까지 정확히 일치해야 합니다.
- Acrobat은 현재 `crop -> save original -> close` 흐름으로 동작합니다.

## English Summary

`launcher.ps1` is a PowerShell 7 GUI that attaches only to Adobe apps that are already running.

- InDesign: print all open documents
- InDesign PDF: export all open documents to PDF with a shared preset and output folder
- Photoshop: run a selected action on all open documents
- Acrobat: crop, save, and close all open PDFs

Important notes:

- The launcher does not start Adobe apps for you.
- InDesign bridge setup may require running `AdobeToolboxBridge.jsx` once from the InDesign Scripts Panel.
- InDesign PDF export currently saves one PDF per document, not one PDF per page.
- InDesign PDF export forces crop marks on and use document bleed settings on.
