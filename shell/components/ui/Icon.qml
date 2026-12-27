import QtQuick
import QtQuick.Window
import "../../theme"
import "../../services"

Item {
    id: root

    property string name: ""
    property int size: 16
    property color color: Theme.textPrimary

    readonly property real dpr: (Window.window && Window.window.screen && Window.window.screen.devicePixelRatio > 0)
        ? Window.window.screen.devicePixelRatio
        : ((Screen.devicePixelRatio && Screen.devicePixelRatio > 0) ? Screen.devicePixelRatio : 1.0)
    // Exact 1:1 physical pixel rasterization (avoids bilinear downsampling blur on 1x monitors)
    readonly property int rasterPx: Math.max(8, Math.round(root.size * root.dpr))
    readonly property bool fractionalDpr: Math.abs(dpr - Math.round(dpr)) > 0.01

    // Pure reactive lookup: hidden fallback icons never trigger disk I/O or SVG rasterization
    readonly property string rawSvg: (root.visible && root.name.length > 0)
        ? SvgCache.lookup(root.name, SvgCache.version)
        : ""

    implicitWidth: size
    implicitHeight: size
    width: size
    height: size

    function ensureLoaded() {
        if (root.visible && root.name.length > 0) {
            SvgCache.request(root.name);
        }
    }

    Component.onCompleted: ensureLoaded()
    onNameChanged: ensureLoaded()
    onVisibleChanged: ensureLoaded()

    function tintedDataUri(svgText, tintColor, pxKey) {
        if (!svgText || svgText.length === 0) {
            return "";
        }
        const hex = String(tintColor);
        const colored = svgText.replace(/currentColor/g, hex);
        // Include effective physical raster size in URI so Qt never reuses a smaller cached texture
        return "data:image/svg+xml;utf8," + encodeURIComponent(colored + "<!--" + pxKey + "-->");
    }

    Image {
        anchors.fill: parent
        visible: root.visible && root.rawSvg.length > 0
        source: visible ? root.tintedDataUri(root.rawSvg, root.color, root.rasterPx) : ""
        sourceSize: Qt.size(root.rasterPx, root.rasterPx)
        fillMode: Image.PreserveAspectFit
        smooth: true
        mipmap: root.fractionalDpr
        cache: true
        asynchronous: false
    }
}
