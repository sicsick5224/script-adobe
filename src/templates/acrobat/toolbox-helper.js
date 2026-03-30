var AdobeToolboxResizePages = app.trustedFunction(function (cBox, targetWidthPt, targetHeightPt) {
    app.beginPriv();
    try {
        var halfWidth = targetWidthPt / 2;
        var halfHeight = targetHeightPt / 2;

        for (var pageIndex = 0; pageIndex < this.numPages; pageIndex++) {
            var currentBox = this.getPageBox(cBox, pageIndex);
            var centerX = (currentBox[0] + currentBox[2]) / 2;
            var centerY = (currentBox[1] + currentBox[3]) / 2;

            this.setPageBoxes({
                cBox: cBox,
                nStart: pageIndex,
                nEnd: pageIndex,
                rBox: [
                    centerX - halfWidth,
                    centerY + halfHeight,
                    centerX + halfWidth,
                    centerY - halfHeight
                ]
            });
        }

        return "ok";
    } finally {
        app.endPriv();
    }
});
