Option Explicit

Const PDSaveFull = 1
Const PDSaveCollectGarbage = 32

Dim resultPath, marginTop, marginBottom, marginLeft, marginRight
resultPath = WScript.Arguments(0)
marginTop = CDbl(WScript.Arguments(1))
marginBottom = CDbl(WScript.Arguments(2))
marginLeft = CDbl(WScript.Arguments(3))
marginRight = CDbl(WScript.Arguments(4))

WriteResult RunTask()

Function RunTask()
    Dim app, docCount, i, avDoc, pdDoc, jso, title, sourcePath, cropResult, saveResult, closeResult
    Dim successCount, failureCount, items, saveFlags, messageText, okValue

    On Error Resume Next
    Set app = GetObject(, "AcroExch.App")
    If app Is Nothing Then
        Err.Clear
        Set app = CreateObject("AcroExch.App")
    End If

    If app Is Nothing Then
        RunTask = "{""ok"":false,""app"":""Acrobat"",""message"":""Acrobat is running but the automation interface could not be attached."",""successCount"":0,""failureCount"":1,""items"":[{""name"":""Acrobat"",""status"":""error"",""message"":""Could not attach to the Acrobat automation interface."",""outputPath"":""""}]}"
        Exit Function
    End If

    docCount = app.GetNumAVDocs()
    If Err.Number <> 0 Then
        RunTask = BuildFatalResult("Failed to enumerate Acrobat documents: " & Err.Description)
        Exit Function
    End If

    If docCount < 1 Then
        RunTask = BuildFatalResult("No open PDFs are available in Acrobat.")
        Exit Function
    End If

    saveFlags = GetOverwriteSaveFlags()
    successCount = 0
    failureCount = 0
    items = ""
    okValue = "true"

    For i = docCount - 1 To 0 Step -1
        Err.Clear
        Set avDoc = app.GetAVDoc(i)
        Set pdDoc = avDoc.GetPDDoc()
        Set jso = pdDoc.GetJSObject()
        title = avDoc.GetTitle()
        If Len(Trim(title)) = 0 Then
            title = "PDF " & CStr(i + 1)
        End If

        If Err.Number <> 0 Then
            okValue = "false"
            failureCount = failureCount + 1
            items = AppendItem(items, title, "error", "Failed to access the open PDF: " & Err.Description, "")
            Err.Clear
        Else
            cropResult = TryCropPages(pdDoc, marginTop, marginBottom, marginLeft, marginRight)
            If CStr(cropResult) <> "ok" Then
                okValue = "false"
                failureCount = failureCount + 1
                items = AppendItem(items, title, "error", "Failed to crop pages: " & CStr(cropResult), "")
            Else
                sourcePath = BuildWindowsPathFromDoc(jso)
                If Len(Trim(sourcePath)) = 0 Then
                    okValue = "false"
                    failureCount = failureCount + 1
                    items = AppendItem(items, title, "error", "Cannot save because Acrobat did not return the source path.", "")
                Else
                    saveResult = pdDoc.Save(saveFlags, sourcePath)
                    If Err.Number <> 0 Then
                        okValue = "false"
                        failureCount = failureCount + 1
                        items = AppendItem(items, title, "error", "Failed to save the cropped PDF: " & Err.Description, "")
                        Err.Clear
                    ElseIf saveResult = 0 Then
                        okValue = "false"
                        failureCount = failureCount + 1
                        items = AppendItem(items, title, "error", "Failed to save the cropped PDF: Acrobat Save returned 0 for path " & sourcePath, "")
                    ElseIf Not FileExists(sourcePath) Then
                        okValue = "false"
                        failureCount = failureCount + 1
                        items = AppendItem(items, title, "error", "Acrobat reported success but the output file was not found at " & sourcePath, "")
                    Else
                        closeResult = avDoc.Close(1)
                        If Err.Number <> 0 Then
                            okValue = "false"
                            failureCount = failureCount + 1
                            items = AppendItem(items, title, "error", "Saved the cropped PDF but failed to close the document: " & Err.Description, "")
                            Err.Clear
                        ElseIf closeResult = 0 Then
                            okValue = "false"
                            failureCount = failureCount + 1
                            items = AppendItem(items, title, "error", "Saved the cropped PDF but Acrobat did not close the document window.", "")
                        Else
                            successCount = successCount + 1
                            items = AppendItem(items, title, "success", "Cropped, saved, and closed.", sourcePath)
                        End If
                    End If
                End If
            End If
        End If
    Next

    If failureCount > 0 Then
        messageText = "Completed with Acrobat errors."
    Else
        messageText = "Cropped, saved, and closed all open Acrobat documents."
    End If

    RunTask = "{""ok"":" & okValue & ",""app"":""Acrobat"",""message"":""" & EscapeJson(messageText) & """,""successCount"":" & CStr(successCount) & ",""failureCount"":" & CStr(failureCount) & ",""items"":[" & items & "]}"
End Function

Function FileExists(filePath)
    Dim fso
    Set fso = CreateObject("Scripting.FileSystemObject")
    FileExists = fso.FileExists(filePath)
End Function

Function BuildWindowsPathFromDoc(jso)
    Dim diPath
    On Error Resume Next
    diPath = CStr(jso.path)
    If Err.Number <> 0 Then
        BuildWindowsPathFromDoc = ""
        Err.Clear
        Exit Function
    End If

    If Len(Trim(diPath)) = 0 Then
        BuildWindowsPathFromDoc = ""
        Exit Function
    End If

    BuildWindowsPathFromDoc = ConvertDiPathToWindowsPath(diPath)
End Function

Function ConvertDiPathToWindowsPath(diPath)
    Dim normalized, driveLetter, remainder
    normalized = Replace(CStr(diPath), "\", "/")

    If Left(normalized, 1) = "/" And Mid(normalized, 3, 1) = "/" Then
        driveLetter = UCase(Mid(normalized, 2, 1))
        remainder = Mid(normalized, 4)
        ConvertDiPathToWindowsPath = driveLetter & ":\\" & Replace(remainder, "/", "\")
        ConvertDiPathToWindowsPath = Replace(ConvertDiPathToWindowsPath, "\\", "\")
    Else
        ConvertDiPathToWindowsPath = Replace(normalized, "/", "\")
    End If
End Function


Function TryCropPages(pdDoc, marginTop, marginBottom, marginLeft, marginRight)
    Dim pageCount, firstPage, pageSize, cropRect, width, height, cropResult

    On Error Resume Next
    pageCount = pdDoc.GetNumPages()
    If Err.Number <> 0 Then
        TryCropPages = "Failed to read page count: " & Err.Description
        Err.Clear
        Exit Function
    End If

    If pageCount < 1 Then
        TryCropPages = "No pages were found in the document."
        Exit Function
    End If

    Set firstPage = pdDoc.AcquirePage(0)
    Set pageSize = firstPage.GetSize()
    width = CDbl(pageSize.X)
    height = CDbl(pageSize.Y)

    Set cropRect = CreateObject("AcroExch.Rect")
    cropRect.Left = CInt(marginLeft)
    cropRect.Top = CInt(height - marginTop)
    cropRect.Right = CInt(width - marginRight)
    cropRect.Bottom = CInt(marginBottom)

    cropResult = pdDoc.CropPages(0, pageCount - 1, 0, cropRect)
    If Err.Number <> 0 Then
        TryCropPages = Err.Description
        Err.Clear
        Exit Function
    End If

    If cropResult = 0 Then
        TryCropPages = "CropPages returned 0."
        Exit Function
    End If

    TryCropPages = "ok"
End Function

Function GetOverwriteSaveFlags()
    GetOverwriteSaveFlags = PDSaveFull + PDSaveCollectGarbage
End Function

Function AppendItem(existing, name, status, message, outputPath)
    Dim payload
    payload = "{""name"":""" & EscapeJson(name) & """,""status"":""" & EscapeJson(status) & """,""message"":""" & EscapeJson(message) & """,""outputPath"":""" & EscapeJson(outputPath) & """}"
    If Len(existing) = 0 Then
        AppendItem = payload
    Else
        AppendItem = existing & "," & payload
    End If
End Function

Function BuildFatalResult(messageText)
    BuildFatalResult = "{""ok"":false,""app"":""Acrobat"",""message"":""" & EscapeJson(messageText) & """,""successCount"":0,""failureCount"":1,""items"":[{""name"":""Acrobat"",""status"":""error"",""message"":""" & EscapeJson(messageText) & """,""outputPath"":""""}]}"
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
