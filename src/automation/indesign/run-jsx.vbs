Option Explicit

Dim jsxPath, resultPath
jsxPath = WScript.Arguments(0)
resultPath = WScript.Arguments(1)

WriteResult RunScript()

Function RunScript()
    Dim app, progIds, i, result, fso, sourceFile, scriptContents
    progIds = Array("InDesign.Application.2026", "InDesign.Application.2025", "InDesign.Application")

    On Error Resume Next
    Set app = Nothing
    For i = 0 To UBound(progIds)
        Err.Clear
        Set app = GetObject(, progIds(i))
        If Err.Number = 0 Then Exit For
    Next

    If app Is Nothing Then
        RunScript = "{""ok"":false,""app"":""InDesign"",""message"":""InDesign is not running. Open InDesign and retry."",""successCount"":0,""failureCount"":1,""items"":[{""name"":""InDesign"",""status"":""error"",""message"":""Could not attach to a running InDesign instance."",""outputPath"":""""}]}"
        Exit Function
    End If

    Err.Clear
    Set fso = CreateObject("Scripting.FileSystemObject")
    Set sourceFile = fso.OpenTextFile(jsxPath, 1, False)
    scriptContents = sourceFile.ReadAll
    sourceFile.Close

    result = app.DoScript(scriptContents, idScriptLanguage.idJavascript)
    If Err.Number <> 0 Then
        RunScript = "{""ok"":false,""app"":""InDesign"",""message"":""" & EscapeJson(Err.Description) & """,""successCount"":0,""failureCount"":1,""items"":[{""name"":""InDesign"",""status"":""error"",""message"":""" & EscapeJson(Err.Description) & """,""outputPath"":""""}]}"
        Exit Function
    End If

    If Len(Trim(CStr(result))) = 0 Then
        RunScript = "{""ok"":true,""app"":""InDesign"",""message"":""Completed without a result payload."",""successCount"":1,""failureCount"":0,""items"":[{""name"":""InDesign"",""status"":""success"",""message"":""Script completed."",""outputPath"":""""}]}"
    Else
        RunScript = CStr(result)
    End If
End Function

Sub WriteResult(value)
    Dim fso, file
    Set fso = CreateObject("Scripting.FileSystemObject")
    Set file = fso.CreateTextFile(resultPath, True, True)
    file.Write value
    file.Close
End Sub

Function EscapeJson(value)
    Dim text
    text = CStr(value)
    text = Replace(text, "\", "\\")
    text = Replace(text, Chr(34), "\" & Chr(34))
    text = Replace(text, vbCrLf, "\n")
    text = Replace(text, vbCr, "\n")
    text = Replace(text, vbLf, "\n")
    EscapeJson = text
End Function
