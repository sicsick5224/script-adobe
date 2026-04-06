#targetengine "AdobeToolboxBridge"

(function () {
    var QUEUE_PATH = "__QUEUE_PATH__";
    var RESULT_PATH = "__RESULT_PATH__";
    var STATUS_PATH = "__STATUS_PATH__";
    var IDLE_TASK_NAME = "AdobeToolboxBridgeIdle";

    function esc(value) {
        var text = value === undefined || value === null ? "" : String(value);
        return text
            .replace(/\\/g, "\\\\")
            .replace(/"/g, '\\"')
            .replace(/\r/g, "\\r")
            .replace(/\n/g, "\\n");
    }

    function writeFile(path, text) {
        var file = new File(path);
        file.encoding = "UTF-8";
        file.open("w");
        file.write(text);
        file.close();
    }

    function readFile(path) {
        var file = new File(path);
        if (!file.exists) {
            return "";
        }
        file.encoding = "UTF-8";
        file.open("r");
        var text = file.read();
        file.close();
        return text;
    }

    function parseJson(text) {
        return eval("(" + text + ")");
    }

    function removeFile(path) {
        var file = new File(path);
        if (file.exists) {
            try { file.remove(); } catch (e) {}
        }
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
            ',"app":"' + esc(result.app || "InDesign") + '"' +
            ',"message":"' + esc(result.message) + '"' +
            ',"successCount":' + result.successCount +
            ',"failureCount":' + result.failureCount +
            ',"items":[' + items.join(",") + "]}";
    }

    function writeStatus(state, message) {
        writeFile(STATUS_PATH, '{"state":"' + esc(state) + '","message":"' + esc(message || "") + '","updatedAt":"' + esc((new Date()).toUTCString()) + '"}');
    }

    function runPrintTask(config) {
        var result = {
            app: "InDesign",
            ok: true,
            message: "",
            successCount: 0,
            failureCount: 0,
            items: []
        };

        if (app.documents.length === 0) {
            throw new Error("No open InDesign documents were found.");
        }

        for (var i = 0; i < app.documents.length; i++) {
            var doc = app.documents[i];
            var docName = doc.name || ("Document " + (i + 1));
            try {
                if (config.printerPreset && config.printerPreset.length > 0) {
                    doc.print(config.showPrintDialog, config.printerPreset);
                } else {
                    doc.print(config.showPrintDialog);
                }
                result.successCount++;
                result.items.push({ name: docName, status: "success", message: "Printed successfully.", outputPath: "" });
            } catch (docError) {
                result.ok = false;
                result.failureCount++;
                result.items.push({ name: docName, status: "error", message: String(docError), outputPath: "" });
                if (config.stopOnError) {
                    throw docError;
                }
            }
        }

        result.message = result.failureCount > 0 ? "Completed with print errors." : "Printed all open InDesign documents.";
        return result;
    }

    function trimText(value) {
        return value === undefined || value === null ? "" : String(value).replace(/^\s+|\s+$/g, "");
    }

    function createBasePdfPath(folderPath, docName) {
        var baseName = docName.replace(/\.[^.]+$/, "");
        return folderPath.replace(/[\/\\]+$/, "") + "/" + baseName + ".pdf";
    }

    function fileExists(path) {
        return new File(path).exists;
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

    function exportDoc(doc, config, preset) {
        var outputFolder = trimText(config.pdfOutputFolder);
        var exportPath = createBasePdfPath(outputFolder, doc.name || "Document");
        var exportFile = new File(exportPath);
        var outputExists = fileExists(exportPath);

        if (outputExists && !config.pdfOverwriteExisting) {
            throw new Error("Output PDF already exists: " + exportPath);
        }

        applyPdfPreferencesFromPreset(preset);
        app.pdfExportPreferences.pageRange = getPageRangeValue(config.pdfPageRange);
        app.pdfExportPreferences.exportAsSinglePages = !!config.pdfExportAsSinglePages;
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

    function runPdfExportTask(config) {
        var result = {
            app: "InDesign PDF",
            ok: true,
            message: "",
            successCount: 0,
            failureCount: 0,
            items: []
        };

        if (app.documents.length === 0) {
            throw new Error("No open InDesign documents were found.");
        }

        if (!trimText(config.pdfOutputFolder)) {
            throw new Error("indesign.pdfOutputFolder is empty.");
        }

        var outputFolder = new Folder(config.pdfOutputFolder);
        if (!outputFolder.exists) {
            throw new Error("PDF output folder does not exist: " + config.pdfOutputFolder);
        }

        var presetName = trimText(config.pdfPresetName);
        if (!presetName) {
            throw new Error("indesign.pdfPresetName is empty.");
        }

        var preset = getPresetByName(presetName);
        var originalPdfPreferences = app.pdfExportPreferences.properties;

        try {
            for (var i = 0; i < app.documents.length; i++) {
                var doc = app.documents[i];
                var docName = doc.name || ("Document " + (i + 1));
                try {
                    var outputPath = exportDoc(doc, config, preset);
                    result.successCount++;
                    result.items.push({ name: docName, status: "success", message: "Exported PDF successfully.", outputPath: outputPath });
                } catch (docError) {
                    result.ok = false;
                    result.failureCount++;
                    result.items.push({ name: docName, status: "error", message: String(docError), outputPath: "" });
                    if (config.stopOnError) {
                        throw docError;
                    }
                }
            }
        } finally {
            app.pdfExportPreferences.properties = originalPdfPreferences;
        }

        result.message = result.failureCount > 0 ? "Completed with PDF export errors." : "Exported PDF files for all open InDesign documents.";
        return result;
    }

    function processQueue() {
        var queueFile = new File(QUEUE_PATH);
        if (!queueFile.exists) {
            writeStatus("idle", "Waiting for commands.");
            return;
        }

        var raw = readFile(QUEUE_PATH);
        removeFile(QUEUE_PATH);
        if (!raw || raw.length === 0) {
            writeStatus("idle", "Skipped an empty queue file.");
            return;
        }

        try {
            writeStatus("busy", "Processing queue.");
            var payload = parseJson(raw);
            var failedAppName = payload.task === "export-open-docs-pdf" ? "InDesign PDF" : "InDesign";
            var result;
            if (payload.task === "print-open-docs") {
                result = runPrintTask(payload.config || {});
            } else if (payload.task === "export-open-docs-pdf") {
                result = runPdfExportTask(payload.config || {});
            } else {
                throw new Error("Unsupported InDesign bridge task: " + payload.task);
            }
            writeFile(RESULT_PATH, resultJson(result));
            writeStatus("idle", result.message);
        } catch (error) {
            var failed = {
                app: typeof failedAppName !== "undefined" ? failedAppName : "InDesign",
                ok: false,
                message: String(error),
                successCount: 0,
                failureCount: 1,
                items: [{ name: "InDesign bridge", status: "error", message: String(error), outputPath: "" }]
            };
            writeFile(RESULT_PATH, resultJson(failed));
            writeStatus("idle", String(error));
        }
    }

    try {
        var idleTask = app.idleTasks.itemByName(IDLE_TASK_NAME);
        if (idleTask.isValid) {
            try { idleTask.remove(); } catch (removeError) {}
        }
        idleTask = app.idleTasks.add({ name: IDLE_TASK_NAME, sleep: 1000 });
        idleTask.sleep = 1000;
        idleTask.addEventListener(IdleEvent.ON_IDLE, processQueue);
        processQueue();
        writeStatus("ready", "Adobe Toolbox Bridge is running.");
        "Adobe Toolbox Bridge started."
    } catch (error) {
        writeStatus("error", String(error));
        throw error;
    }
}());
