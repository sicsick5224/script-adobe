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
            ',"app":"InDesign"' +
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
        if (app.documents.length === 0) {
            throw new Error("No open InDesign documents were found.");
        }

        for (var index = 0; index < app.documents.length; index++) {
            var doc = app.documents[index];
            var docName = doc.name || ("Document " + (index + 1));

            try {
                if (CONFIG.printerPreset && CONFIG.printerPreset.length > 0) {
                    doc.print(CONFIG.showPrintDialog, CONFIG.printerPreset);
                } else {
                    doc.print(CONFIG.showPrintDialog);
                }

                result.successCount++;
                result.items.push({
                    name: docName,
                    status: "success",
                    message: "Printed successfully.",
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

        if (result.failureCount > 0) {
            result.message = "Completed with print errors.";
        } else {
            result.message = "Printed all open InDesign documents.";
        }
    } catch (error) {
        result.ok = false;
        if (result.successCount === 0 && result.failureCount === 0) {
            result.failureCount = 1;
            result.items.push({
                name: "InDesign",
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
