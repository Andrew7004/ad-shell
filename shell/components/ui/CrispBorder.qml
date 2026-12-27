import QtQuick
import QtQuick.Shapes

// Analytical GPU anti-aliased rounded border using QtQuick.Shapes CurveRenderer.
// Eliminates QtQuick Rectangle's coarse polygon corner stepping at 1x DPR (0% idle CPU).
Shape {
    id: root

    property real radius: 16
    property color borderColor: "transparent"
    property real borderWidth: 1

    readonly property real inset: borderWidth / 2.0
    readonly property real r: Math.max(0, Math.min(radius - inset, (width - borderWidth) / 2.0, (height - borderWidth) / 2.0))
    readonly property real x0: inset
    readonly property real y0: inset
    readonly property real x1: Math.max(inset, width - inset)
    readonly property real y1: Math.max(inset, height - inset)

    anchors.fill: parent
    preferredRendererType: Shape.CurveRenderer
    visible: width > borderWidth * 2 && height > borderWidth * 2 && borderWidth > 0

    ShapePath {
        strokeWidth: root.borderWidth
        strokeColor: root.borderColor
        fillColor: "transparent"
        capStyle: ShapePath.FlatCap
        joinStyle: ShapePath.RoundJoin

        startX: root.x0 + root.r
        startY: root.y0

        PathLine { x: root.x1 - root.r; y: root.y0 }
        PathArc  { x: root.x1; y: root.y0 + root.r; radiusX: root.r; radiusY: root.r }
        PathLine { x: root.x1; y: root.y1 - root.r }
        PathArc  { x: root.x1 - root.r; y: root.y1; radiusX: root.r; radiusY: root.r }
        PathLine { x: root.x0 + root.r; y: root.y1 }
        PathArc  { x: root.x0; y: root.y1 - root.r; radiusX: root.r; radiusY: root.r }
        PathLine { x: root.x0; y: root.y0 + root.r }
        PathArc  { x: root.x0 + root.r; y: root.y0; radiusX: root.r; radiusY: root.r }
    }
}
