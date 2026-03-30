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
            ',"app":"Photoshop"' +
            ',"message":"' + esc(result.message) + '"' +
            ',"successCount":' + result.successCount +
            ',"failureCount":' + result.failureCount +
            ',"items":[' + items.join(",") + "]}";
    }

    var result = {
        ok: true,
        message: "",
        successCount: 0,
        failureCount: 0,
        items: []
    };

    try {
        if (!CONFIG.actionSet || !CONFIG.actionName) {
            throw new Error("photoshop.actionSet and photoshop.actionName are required.");
        }

        if (app.documents.length === 0) {
            throw new Error("No open Photoshop documents were found.");
        }

        var originalDocument = null;
        var documentsToProcess = [];
        if (app.documents.length > 0) {
            originalDocument = app.activeDocument;
        }

        // Snapshot the current document references first because activating a document
        // can reorder Photoshop's live documents collection and skip items mid-loop.
        for (var collectIndex = 0; collectIndex < app.documents.length; collectIndex++) {
            documentsToProcess.push(app.documents[collectIndex]);
        }

        for (var index = 0; index < documentsToProcess.length; index++) {
            var doc = documentsToProcess[index];
            var docName = doc.name || ("Document " + (index + 1));

            try {
                app.activeDocument = doc;
                app.doAction(CONFIG.actionName, CONFIG.actionSet);

                if (CONFIG.saveAfterRun) {
                    doc.save();
                }

                result.successCount++;
                result.items.push({
                    name: docName,
                    status: "success",
                    message: (CONFIG.actionLabel || CONFIG.actionName) + (CONFIG.saveAfterRun ? " applied and saved." : " applied."),
                    outputPath: ""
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

        if (originalDocument !== null) {
            app.activeDocument = originalDocument;
        }

        if (result.failureCount > 0) {
            result.message = "Completed with Photoshop action errors for " + (CONFIG.actionLabel || CONFIG.actionName) + ".";
        } else {
            result.message = "Applied " + (CONFIG.actionLabel || CONFIG.actionName) + " to all open Photoshop documents.";
        }
    } catch (error) {
        result.ok = false;
        if (result.successCount === 0 && result.failureCount === 0) {
            result.failureCount = 1;
            result.items.push({
                name: "Photoshop",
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
