(function () {
    var CONFIG = __CONFIG_JSON__;

    function esc(value) {
        var text = value === undefined || value === null ? "" : String(value);
        return text
            .replace(/\\/g, "\\\\")
            .replace(/"/g, '\\"')
            .replace(/\r/g, "\\r")
            .replace(/\n/g, "\\n");
    }

    function itemJson(item) {
        return '{"name":"' + esc(item.name) + '","status":"' + esc(item.status) + '","message":"' + esc(item.message) + '","outputPath":"' + esc(item.outputPath || "") + '"}';
    }

    function resultJson(result) {
        var items = [];
        for (var i = 0; i < result.items.length; i++) {
            items.push(itemJson(result.items[i]));
        }
        return '{"ok":' + (result.ok ? "true" : "false") +
            ',"app":"InDesign PDF"' +
            ',"message":"' + esc(result.message) + '"' +
            ',"successCount":' + result.successCount +
            ',"failureCount":' + result.failureCount +
            ',"items":[' + items.join(",") + "]}";
    }

    function trimText(value) {
        return value === undefined || value === null ? "" : String(value).replace(/^\s+|\s+$/g, "");
    }

    function createBasePdfPath(folderPath, docName) {
        var baseName = docName.replace(/\.[^.]+$/, "");
        return folderPath.replace(/[\/\\]+$/, "") + "/" + baseName + ".pdf";
    }

    function fileExists(filePath) {
        return new File(filePath).exists;
    }

    function getPresetByName(presetName) {
        function normalizeName(value) {
            return trimText(value)
                .toLowerCase()
                .replace(/[\[\]\s]+/g, "");
        }

        function tryName(name) {
            var candidate = app.pdfExportPresets.itemByName(name);
            if (candidate && candidate.isValid) {
                return candidate;
            }
            return null;
        }

        var requested = trimText(presetName);
        var requestedNormalized = normalizeName(requested);
        var aliasNames = [
            requested,
            "[" + requested + "]"
        ];

        if (requested === "고품질 인쇄") {
            aliasNames.push("High Quality Print");
            aliasNames.push("[High Quality Print]");
            aliasNames.push("[고품질 인쇄]");
        } else if (requested === "High Quality Print") {
            aliasNames.push("고품질 인쇄");
            aliasNames.push("[High Quality Print]");
            aliasNames.push("[고품질 인쇄]");
        }

        for (var i = 0; i < aliasNames.length; i++) {
            var preset = tryName(aliasNames[i]);
            if (preset) {
                return preset;
            }
        }

        var availableNames = [];
        for (var j = 0; j < app.pdfExportPresets.length; j++) {
            var currentPreset = app.pdfExportPresets[j];
            var currentName = String(currentPreset.name);
            availableNames.push(currentName);

            var currentNormalized = normalizeName(currentName);
            if (currentNormalized === requestedNormalized) {
                return currentPreset;
            }

            if (requestedNormalized && currentNormalized.indexOf(requestedNormalized) >= 0) {
                return currentPreset;
            }
        }

        throw new Error("Adobe PDF preset not found: " + presetName + " | available: " + availableNames.join(", "));
    }

    function getPageRangeValue(value) {
        var normalized = trimText(value).toLowerCase();
        if (!normalized || normalized === "all") {
            return PageRange.ALL_PAGES;
        }
        return value;
    }

    function applyPdfPreferencesFromPreset(preset) {
        app.pdfExportPreferences.properties = preset.properties;
    }

    function exportDoc(doc, preset) {
        var outputFolder = trimText(CONFIG.pdfOutputFolder);
        var exportPath = createBasePdfPath(outputFolder, doc.name || "Document");
        var exportFile = new File(exportPath);
        var outputExists = fileExists(exportPath);

        if (outputExists && !CONFIG.pdfOverwriteExisting) {
            throw new Error("Output PDF already exists: " + exportPath);
        }

        applyPdfPreferencesFromPreset(preset);
        app.pdfExportPreferences.pageRange = getPageRangeValue(CONFIG.pdfPageRange);
        app.pdfExportPreferences.exportAsSinglePages = !!CONFIG.pdfExportAsSinglePages;
        app.pdfExportPreferences.singlePagesPDFSuffix = "";
        app.pdfExportPreferences.cropMarks = true;
        app.pdfExportPreferences.bleedMarks = false;
        app.pdfExportPreferences.registrationMarks = false;
        app.pdfExportPreferences.colorBars = false;
        app.pdfExportPreferences.pageInformationMarks = false;
        app.pdfExportPreferences.useDocumentBleedWithPDF = true;

        doc.exportFile(ExportFormat.PDF_TYPE, exportFile, false);
        return exportPath;
    }

    var result = {
        ok: true,
        message: "",
        successCount: 0,
        failureCount: 0,
        items: []
    };

    try {
        if (app.documents.length === 0) {
            throw new Error("No open InDesign documents were found.");
        }

        if (!trimText(CONFIG.pdfOutputFolder)) {
            throw new Error("indesign.pdfOutputFolder is empty.");
        }

        var outputFolder = new Folder(CONFIG.pdfOutputFolder);
        if (!outputFolder.exists) {
            throw new Error("PDF output folder does not exist: " + CONFIG.pdfOutputFolder);
        }

        var presetName = trimText(CONFIG.pdfPresetName);
        if (!presetName) {
            throw new Error("indesign.pdfPresetName is empty.");
        }

        var preset = getPresetByName(presetName);
        var originalPdfPreferences = app.pdfExportPreferences.properties;

        try {
            for (var index = 0; index < app.documents.length; index++) {
                var doc = app.documents[index];
                var docName = doc.name || ("Document " + (index + 1));

                try {
                    var outputPath = exportDoc(doc, preset);
                    result.successCount++;
                    result.items.push({
                        name: docName,
                        status: "success",
                        message: "Exported PDF successfully.",
                        outputPath: outputPath
                    });
                } catch (docError) {
                    result.ok = false;
                    result.failureCount++;
                    result.items.push({
                        name: docName,
                        status: "error",
                        message: String(docError),
                        outputPath: ""
                    });

                    if (CONFIG.stopOnError) {
                        throw docError;
                    }
                }
            }
        } finally {
            app.pdfExportPreferences.properties = originalPdfPreferences;
        }

        if (result.failureCount > 0) {
            result.message = "Completed with PDF export errors.";
        } else {
            result.message = "Exported PDF files for all open InDesign documents.";
        }
    } catch (error) {
        result.ok = false;
        if (result.successCount === 0 && result.failureCount === 0) {
            result.failureCount = 1;
            result.items.push({
                name: "InDesign PDF",
                status: "error",
                message: String(error),
                outputPath: ""
            });
        }
        if (!result.message || result.message.length === 0) {
            result.message = String(error);
        }
    }

    return resultJson(result);
}());
