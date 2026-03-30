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
            ',"app":"InDesign"' +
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
            var result;
            if (payload.task === "print-open-docs") {
                result = runPrintTask(payload.config || {});
            } else {
                throw new Error("Unsupported InDesign bridge task: " + payload.task);
            }
            writeFile(RESULT_PATH, resultJson(result));
            writeStatus("idle", result.message);
        } catch (error) {
            var failed = {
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
            try { idleTask.removeEventListener(IdleEvent.ON_IDLE, processQueue); } catch (removeError) {}
        } else {
            idleTask = app.idleTasks.add({ name: IDLE_TASK_NAME, sleep: 1000 });
        }
        idleTask.sleep = 1000;
        idleTask.addEventListener(IdleEvent.ON_IDLE, processQueue);
        writeStatus("ready", "Adobe Toolbox Bridge is running.");
        "Adobe Toolbox Bridge started."
    } catch (error) {
        writeStatus("error", String(error));
        throw error;
    }
}());
