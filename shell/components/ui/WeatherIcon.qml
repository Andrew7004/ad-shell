import QtQuick
import QtQuick.Shapes
import "../../theme"

// Lucide Bicolor Atmospheric weather icon built with QtQuick.Shapes (Shape.CurveRenderer).
// Lazy-loads only the active condition's Shape subtree via Loader (~83% fewer GPU nodes).
// Strictly hover-driven: runs fluid loops while (animated && visible) and plays a smooth
// 220ms OutCubic return-to-rest on hover exit, leaving 0 active animations (0% CPU) at rest.
Item {
    id: root

    // "clear-day" | "partly-cloudy" | "cloudy" | "rain" | "storm" | "clear-night"
    property string condition: "clear-day"
    property real iconSize: 16
    property bool animated: false
    property bool subtle: false
    property color backdropColor: Theme.railModuleBg

    readonly property bool isAnimating: animated && visible && Theme.motionEnabled
    readonly property real amp: subtle ? 0.7 : 1.0
    readonly property real scaleFactor: iconSize / 24.0
    readonly property int returnDuration: 220

    implicitWidth: iconSize
    implicitHeight: iconSize
    width: iconSize
    height: iconSize

    function nextSymmetricAngle(deg, step) {
        const norm = ((deg % 360) + 360) % 360;
        const remainder = norm % step;
        if (remainder < 0.5) {
            return deg;
        }
        return deg + (step - remainder);
    }

    function componentForCondition(cond) {
        if (cond === "clear-day") {
            return clearDayComponent;
        }
        if (cond === "partly-cloudy") {
            return partlyCloudyComponent;
        }
        if (cond === "cloudy") {
            return cloudyComponent;
        }
        if (cond === "rain") {
            return rainComponent;
        }
        if (cond === "storm") {
            return stormComponent;
        }
        if (cond === "clear-night") {
            return clearNightComponent;
        }
        return clearDayComponent;
    }

    onIsAnimatingChanged: {
        const activeItem = conditionLoader.item;
        if (!activeItem) {
            return;
        }
        if (isAnimating) {
            if (activeItem.startAnim) {
                activeItem.startAnim();
            }
        } else if (activeItem.returnToRest) {
            activeItem.returnToRest();
        }
    }

    // 24x24 Lucide vector coordinate space scaled smoothly to iconSize
    Item {
        id: canvas
        width: 24
        height: 24
        transformOrigin: Item.TopLeft
        scale: root.scaleFactor

        Loader {
            id: conditionLoader
            anchors.fill: parent
            active: root.visible
            sourceComponent: root.componentForCondition(root.condition)

            onLoaded: {
                if (root.isAnimating && item && item.startAnim) {
                    item.startAnim();
                }
            }
        }
    }

    // ========================================================================
    // 1. CLEAR-DAY: breathing solar core + smooth 8-ray rotation (12s)
    // ========================================================================
    Component {
        id: clearDayComponent

        Item {
            anchors.fill: parent

            function startAnim() {
                clearDayReturn.stop();
                clearDayRaysLoop.from = sunRays.rotation;
                clearDayRaysLoop.to = sunRays.rotation + 360;
                clearDayRaysLoop.restart();
                clearDayCoreLoop.restart();
            }

            function returnToRest() {
                clearDayRaysLoop.stop();
                clearDayCoreLoop.stop();
                if (!root.visible) {
                    clearDayReturn.stop();
                    sunRays.rotation = 0;
                    sunCore.scale = 1.0;
                    return;
                }
                clearDayRaysReturn.to = root.nextSymmetricAngle(sunRays.rotation, 45);
                clearDayReturn.restart();
            }

            Shape {
                id: sunRays
                anchors.fill: parent
                transformOrigin: Item.Center
                preferredRendererType: Shape.CurveRenderer
                antialiasing: true
                smooth: true

                ShapePath {
                    strokeColor: Theme.weatherSun
                    strokeWidth: 2
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap
                    joinStyle: ShapePath.RoundJoin
                    PathSvg {
                        path: "M12 2v2 M12 20v2 M4.93 4.93l1.41 1.41 M17.66 17.66l1.41 1.41 M2 12h2 M20 12h2 M6.34 17.66l-1.41 1.41 M19.07 4.93l-1.41 1.41"
                    }
                }
            }

            Shape {
                id: sunCore
                anchors.fill: parent
                transformOrigin: Item.Center
                preferredRendererType: Shape.CurveRenderer
                antialiasing: true
                smooth: true

                ShapePath {
                    strokeColor: Theme.weatherSun
                    strokeWidth: 2
                    fillColor: Theme.weatherSunFill
                    capStyle: ShapePath.RoundCap
                    joinStyle: ShapePath.RoundJoin
                    PathSvg {
                        path: "M12 7.8 A4.2 4.2 0 1 1 11.999 7.8 Z"
                    }
                }
            }

            NumberAnimation {
                id: clearDayRaysLoop
                target: sunRays
                property: "rotation"
                from: 0
                to: 360
                duration: 12000
                easing.type: Easing.Linear
                loops: Animation.Infinite
            }

            SequentialAnimation {
                id: clearDayCoreLoop
                loops: Animation.Infinite
                NumberAnimation {
                    target: sunCore; property: "scale"
                    to: 1.0 + (0.06 * root.amp); duration: 1200; easing.type: Easing.InOutSine
                }
                NumberAnimation {
                    target: sunCore; property: "scale"
                    to: 1.0; duration: 1200; easing.type: Easing.InOutSine
                }
            }

            ParallelAnimation {
                id: clearDayReturn
                onFinished: { sunRays.rotation = 0; }
                NumberAnimation {
                    id: clearDayRaysReturn
                    target: sunRays; property: "rotation"
                    to: 0; duration: root.returnDuration; easing.type: Easing.OutCubic
                }
                NumberAnimation {
                    target: sunCore; property: "scale"
                    to: 1.0; duration: root.returnDuration; easing.type: Easing.OutCubic
                }
            }
        }
    }

    // ========================================================================
    // 2. PARTLY-CLOUDY: sun peeks up-right & rotates + masked cloud drifts
    // ========================================================================
    Component {
        id: partlyCloudyComponent

        Item {
            anchors.fill: parent

            function startAnim() {
                pcReturn.stop();
                pcSunPeekIn.restart();
                pcSunRaysLoop.from = pcSunRays.rotation;
                pcSunRaysLoop.to = pcSunRays.rotation + 360;
                pcSunRaysLoop.restart();
                pcCloudDriftLoop.restart();
            }

            function returnToRest() {
                pcSunPeekIn.stop();
                pcSunRaysLoop.stop();
                pcCloudDriftLoop.stop();
                if (!root.visible) {
                    pcReturn.stop();
                    pcSunGroup.peekX = 0;
                    pcSunGroup.peekY = 0;
                    pcSunGroup.scale = 1.0;
                    pcSunRays.rotation = 0;
                    pcCloud.driftX = 0;
                    return;
                }
                pcSunRaysReturn.to = root.nextSymmetricAngle(pcSunRays.rotation, 45);
                pcReturn.restart();
            }

            Item {
                id: pcSunGroup
                x: 8.5
                y: 1.5
                width: 14
                height: 14
                transformOrigin: Item.Center

                property real peekX: 0
                property real peekY: 0
                transform: Translate { x: pcSunGroup.peekX; y: pcSunGroup.peekY }

                Shape {
                    id: pcSunRays
                    anchors.fill: parent
                    transformOrigin: Item.Center
                    preferredRendererType: Shape.CurveRenderer
                    antialiasing: true
                    smooth: true

                    ShapePath {
                        strokeColor: Theme.weatherSun
                        strokeWidth: 1.85
                        fillColor: "transparent"
                        capStyle: ShapePath.RoundCap
                        joinStyle: ShapePath.RoundJoin
                        PathSvg {
                            path: "M7 0.8v1.5 M7 11.7v1.5 M0.8 7h1.5 M11.7 7h1.5 M2.62 2.62l1.06 1.06 M10.32 10.32l1.06 1.06 M11.38 2.62l-1.06 1.06 M3.68 10.32l-1.06 1.06"
                        }
                    }
                }

                Shape {
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer
                    antialiasing: true
                    smooth: true

                    ShapePath {
                        strokeColor: Theme.weatherSun
                        strokeWidth: 1.9
                        fillColor: Theme.weatherSunFill
                        capStyle: ShapePath.RoundCap
                        joinStyle: ShapePath.RoundJoin
                        PathSvg {
                            path: "M7 3.8 A3.2 3.2 0 1 1 6.999 3.8 Z"
                        }
                    }
                }
            }

            Shape {
                id: pcCloud
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                antialiasing: true
                smooth: true

                property real driftX: 0
                transform: Translate { x: pcCloud.driftX }

                // Backdrop mask prevents the sun behind from bleeding through the cloud fill
                ShapePath {
                    strokeColor: "transparent"
                    strokeWidth: 0
                    fillColor: root.backdropColor
                    PathSvg {
                        path: "M13.5 20.5H7a4.7 4.7 0 1 1 4.6-5.7H13.5a2.85 2.85 0 0 1 0 5.7Z"
                    }
                }

                ShapePath {
                    strokeColor: Theme.weatherCloud
                    strokeWidth: 2
                    fillColor: Theme.weatherCloudFill
                    capStyle: ShapePath.RoundCap
                    joinStyle: ShapePath.RoundJoin
                    PathSvg {
                        path: "M13.5 20.5H7a4.7 4.7 0 1 1 4.6-5.7H13.5a2.85 2.85 0 0 1 0 5.7Z"
                    }
                }
            }

            ParallelAnimation {
                id: pcSunPeekIn
                NumberAnimation {
                    target: pcSunGroup; property: "peekX"
                    to: 1.2 * root.amp; duration: 300; easing.type: Easing.OutCubic
                }
                NumberAnimation {
                    target: pcSunGroup; property: "peekY"
                    to: -1.2 * root.amp; duration: 300; easing.type: Easing.OutCubic
                }
                NumberAnimation {
                    target: pcSunGroup; property: "scale"
                    to: 1.0 + (0.07 * root.amp); duration: 300; easing.type: Easing.OutCubic
                }
            }

            NumberAnimation {
                id: pcSunRaysLoop
                target: pcSunRays
                property: "rotation"
                from: 0
                to: 360
                duration: 14000
                easing.type: Easing.Linear
                loops: Animation.Infinite
            }

            SequentialAnimation {
                id: pcCloudDriftLoop
                loops: Animation.Infinite
                NumberAnimation {
                    target: pcCloud; property: "driftX"
                    to: -1.4 * root.amp; duration: 950; easing.type: Easing.InOutSine
                }
                NumberAnimation {
                    target: pcCloud; property: "driftX"
                    to: 0.8 * root.amp; duration: 1300; easing.type: Easing.InOutSine
                }
                NumberAnimation {
                    target: pcCloud; property: "driftX"
                    to: 0; duration: 950; easing.type: Easing.InOutSine
                }
            }

            ParallelAnimation {
                id: pcReturn
                onFinished: { pcSunRays.rotation = 0; }
                NumberAnimation {
                    target: pcSunGroup; property: "peekX"
                    to: 0; duration: root.returnDuration; easing.type: Easing.OutCubic
                }
                NumberAnimation {
                    target: pcSunGroup; property: "peekY"
                    to: 0; duration: root.returnDuration; easing.type: Easing.OutCubic
                }
                NumberAnimation {
                    target: pcSunGroup; property: "scale"
                    to: 1.0; duration: root.returnDuration; easing.type: Easing.OutCubic
                }
                NumberAnimation {
                    id: pcSunRaysReturn
                    target: pcSunRays; property: "rotation"
                    to: 0; duration: root.returnDuration; easing.type: Easing.OutCubic
                }
                NumberAnimation {
                    target: pcCloud; property: "driftX"
                    to: 0; duration: root.returnDuration; easing.type: Easing.OutCubic
                }
            }
        }
    }

    // ========================================================================
    // 3. CLOUDY: dual clouds in opposing horizontal parallax
    // ========================================================================
    Component {
        id: cloudyComponent

        Item {
            anchors.fill: parent

            function startAnim() {
                cloudyReturn.stop();
                cldBackLoop.restart();
                cldFrontLoop.restart();
            }

            function returnToRest() {
                cldBackLoop.stop();
                cldFrontLoop.stop();
                if (!root.visible) {
                    cloudyReturn.stop();
                    cldBack.driftX = 0;
                    cldFront.driftX = 0;
                    return;
                }
                cloudyReturn.restart();
            }

            Shape {
                id: cldBack
                anchors.fill: parent
                opacity: 0.62
                preferredRendererType: Shape.CurveRenderer
                antialiasing: true
                smooth: true

                property real driftX: 0
                transform: Translate { x: cldBack.driftX }

                ShapePath {
                    strokeColor: Theme.textMuted
                    strokeWidth: 1.85
                    fillColor: Theme.weatherCloudFill
                    capStyle: ShapePath.RoundCap
                    joinStyle: ShapePath.RoundJoin
                    PathSvg {
                        path: "M17.5 14.5H11a4.2 4.2 0 1 1 4.0-5.4h1.3a2.8 2.8 0 1 1 1.2 5.4Z"
                    }
                }
            }

            Shape {
                id: cldFront
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                antialiasing: true
                smooth: true

                property real driftX: 0
                transform: Translate { x: cldFront.driftX }

                ShapePath {
                    strokeColor: "transparent"
                    strokeWidth: 0
                    fillColor: root.backdropColor
                    PathSvg {
                        path: "M16.5 19.5H8.5a5.2 5.2 0 1 1 4.9-6.8h1.5a3.4 3.4 0 1 1 1.6 6.8Z"
                    }
                }

                ShapePath {
                    strokeColor: Theme.weatherCloud
                    strokeWidth: 2
                    fillColor: Theme.weatherCloudFill
                    capStyle: ShapePath.RoundCap
                    joinStyle: ShapePath.RoundJoin
                    PathSvg {
                        path: "M16.5 19.5H8.5a5.2 5.2 0 1 1 4.9-6.8h1.5a3.4 3.4 0 1 1 1.6 6.8Z"
                    }
                }
            }

            SequentialAnimation {
                id: cldBackLoop
                loops: Animation.Infinite
                NumberAnimation {
                    target: cldBack; property: "driftX"
                    to: -1.1 * root.amp; duration: 950; easing.type: Easing.InOutSine
                }
                NumberAnimation {
                    target: cldBack; property: "driftX"
                    to: 1.1 * root.amp; duration: 1900; easing.type: Easing.InOutSine
                }
                NumberAnimation {
                    target: cldBack; property: "driftX"
                    to: 0; duration: 950; easing.type: Easing.InOutSine
                }
            }

            SequentialAnimation {
                id: cldFrontLoop
                loops: Animation.Infinite
                NumberAnimation {
                    target: cldFront; property: "driftX"
                    to: 1.5 * root.amp; duration: 800; easing.type: Easing.InOutSine
                }
                NumberAnimation {
                    target: cldFront; property: "driftX"
                    to: -1.5 * root.amp; duration: 1600; easing.type: Easing.InOutSine
                }
                NumberAnimation {
                    target: cldFront; property: "driftX"
                    to: 0; duration: 800; easing.type: Easing.InOutSine
                }
            }

            ParallelAnimation {
                id: cloudyReturn
                NumberAnimation {
                    target: cldBack; property: "driftX"
                    to: 0; duration: root.returnDuration; easing.type: Easing.OutCubic
                }
                NumberAnimation {
                    target: cldFront; property: "driftX"
                    to: 0; duration: root.returnDuration; easing.type: Easing.OutCubic
                }
            }
        }
    }

    // ========================================================================
    // 4. RAIN: floating cloud + 3-phase continuous diagonal rain cascade
    // ========================================================================
    Component {
        id: rainComponent

        Item {
            anchors.fill: parent

            function startAnim() {
                rainReturn.stop();
                rainCloudLoop.restart();
                rainDrop0Loop.restart();
                rainDrop1Loop.restart();
                rainDrop2Loop.restart();
            }

            function returnToRest() {
                rainCloudLoop.stop();
                rainDrop0Loop.stop();
                rainDrop1Loop.stop();
                rainDrop2Loop.stop();
                if (!root.visible) {
                    rainReturn.stop();
                    rainCloud.floatY = 0;
                    drop0.dropX = 0; drop0.dropY = 0; drop0.opacity = 1.0;
                    drop1.dropX = 0; drop1.dropY = 0; drop1.opacity = 1.0;
                    drop2.dropX = 0; drop2.dropY = 0; drop2.opacity = 1.0;
                    return;
                }
                rainReturn.restart();
            }

            Shape {
                id: rainCloud
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                antialiasing: true
                smooth: true

                property real floatY: 0
                transform: Translate { y: rainCloud.floatY }

                ShapePath {
                    strokeColor: Theme.weatherCloud
                    strokeWidth: 2
                    fillColor: Theme.weatherCloudFill
                    capStyle: ShapePath.RoundCap
                    joinStyle: ShapePath.RoundJoin
                    PathSvg {
                        path: "M17 14.5H8a4.8 4.8 0 1 1 4.5-6.3h1.3a3.3 3.3 0 1 1 3.2 6.3Z"
                    }
                }
            }

            // Clean clip region below the cloud for rain streaks
            Item {
                x: 0
                y: 14.5
                width: 24
                height: 9.5
                clip: true

                Shape {
                    id: drop0
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer
                    antialiasing: true
                    smooth: true
                    property real dropX: 0
                    property real dropY: 0
                    transform: Translate { x: drop0.dropX; y: drop0.dropY }

                    ShapePath {
                        strokeColor: Theme.weatherRain
                        strokeWidth: 2
                        fillColor: "transparent"
                        capStyle: ShapePath.RoundCap
                        PathSvg { path: "M8.6 2.0 L7.4 5.2" }
                    }
                }

                Shape {
                    id: drop1
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer
                    antialiasing: true
                    smooth: true
                    property real dropX: 0
                    property real dropY: 0
                    transform: Translate { x: drop1.dropX; y: drop1.dropY }

                    ShapePath {
                        strokeColor: Theme.weatherRain
                        strokeWidth: 2
                        fillColor: "transparent"
                        capStyle: ShapePath.RoundCap
                        PathSvg { path: "M12.6 2.0 L11.4 5.2" }
                    }
                }

                Shape {
                    id: drop2
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer
                    antialiasing: true
                    smooth: true
                    property real dropX: 0
                    property real dropY: 0
                    transform: Translate { x: drop2.dropX; y: drop2.dropY }

                    ShapePath {
                        strokeColor: Theme.weatherRain
                        strokeWidth: 2
                        fillColor: "transparent"
                        capStyle: ShapePath.RoundCap
                        PathSvg { path: "M16.6 2.0 L15.4 5.2" }
                    }
                }
            }

            SequentialAnimation {
                id: rainCloudLoop
                loops: Animation.Infinite
                NumberAnimation {
                    target: rainCloud; property: "floatY"
                    to: -1.0 * root.amp; duration: 1200; easing.type: Easing.InOutSine
                }
                NumberAnimation {
                    target: rainCloud; property: "floatY"
                    to: 0; duration: 1200; easing.type: Easing.InOutSine
                }
            }

            SequentialAnimation {
                id: rainDrop0Loop
                ParallelAnimation {
                    loops: Animation.Infinite
                    NumberAnimation { target: drop0; property: "dropY"; from: -2.0 * root.amp; to: 3.6 * root.amp; duration: 900 }
                    NumberAnimation { target: drop0; property: "dropX"; from: 0.7 * root.amp; to: -1.3 * root.amp; duration: 900 }
                    SequentialAnimation {
                        NumberAnimation { target: drop0; property: "opacity"; from: 0.0; to: 1.0; duration: 180; easing.type: Easing.OutQuad }
                        PauseAnimation { duration: 480 }
                        NumberAnimation { target: drop0; property: "opacity"; from: 1.0; to: 0.0; duration: 240; easing.type: Easing.InQuad }
                    }
                }
            }

            SequentialAnimation {
                id: rainDrop1Loop
                PauseAnimation { duration: 300 }
                ParallelAnimation {
                    loops: Animation.Infinite
                    NumberAnimation { target: drop1; property: "dropY"; from: -2.0 * root.amp; to: 3.6 * root.amp; duration: 900 }
                    NumberAnimation { target: drop1; property: "dropX"; from: 0.7 * root.amp; to: -1.3 * root.amp; duration: 900 }
                    SequentialAnimation {
                        NumberAnimation { target: drop1; property: "opacity"; from: 0.0; to: 1.0; duration: 180; easing.type: Easing.OutQuad }
                        PauseAnimation { duration: 480 }
                        NumberAnimation { target: drop1; property: "opacity"; from: 1.0; to: 0.0; duration: 240; easing.type: Easing.InQuad }
                    }
                }
            }

            SequentialAnimation {
                id: rainDrop2Loop
                PauseAnimation { duration: 600 }
                ParallelAnimation {
                    loops: Animation.Infinite
                    NumberAnimation { target: drop2; property: "dropY"; from: -2.0 * root.amp; to: 3.6 * root.amp; duration: 900 }
                    NumberAnimation { target: drop2; property: "dropX"; from: 0.7 * root.amp; to: -1.3 * root.amp; duration: 900 }
                    SequentialAnimation {
                        NumberAnimation { target: drop2; property: "opacity"; from: 0.0; to: 1.0; duration: 180; easing.type: Easing.OutQuad }
                        PauseAnimation { duration: 480 }
                        NumberAnimation { target: drop2; property: "opacity"; from: 1.0; to: 0.0; duration: 240; easing.type: Easing.InQuad }
                    }
                }
            }

            ParallelAnimation {
                id: rainReturn
                NumberAnimation { target: rainCloud; property: "floatY"; to: 0; duration: root.returnDuration; easing.type: Easing.OutCubic }
                NumberAnimation { target: drop0; property: "dropX"; to: 0; duration: root.returnDuration; easing.type: Easing.OutCubic }
                NumberAnimation { target: drop0; property: "dropY"; to: 0; duration: root.returnDuration; easing.type: Easing.OutCubic }
                NumberAnimation { target: drop0; property: "opacity"; to: 1.0; duration: root.returnDuration; easing.type: Easing.OutCubic }
                NumberAnimation { target: drop1; property: "dropX"; to: 0; duration: root.returnDuration; easing.type: Easing.OutCubic }
                NumberAnimation { target: drop1; property: "dropY"; to: 0; duration: root.returnDuration; easing.type: Easing.OutCubic }
                NumberAnimation { target: drop1; property: "opacity"; to: 1.0; duration: root.returnDuration; easing.type: Easing.OutCubic }
                NumberAnimation { target: drop2; property: "dropX"; to: 0; duration: root.returnDuration; easing.type: Easing.OutCubic }
                NumberAnimation { target: drop2; property: "dropY"; to: 0; duration: root.returnDuration; easing.type: Easing.OutCubic }
                NumberAnimation { target: drop2; property: "opacity"; to: 1.0; duration: root.returnDuration; easing.type: Easing.OutCubic }
            }
        }
    }

    // ========================================================================
    // 5. STORM: tense cloud drift + immediate double lightning flash
    // ========================================================================
    Component {
        id: stormComponent

        Item {
            anchors.fill: parent

            function startAnim() {
                stormReturn.stop();
                stormCloudLoop.restart();
                stormBoltLoop.restart();
            }

            function returnToRest() {
                stormCloudLoop.stop();
                stormBoltLoop.stop();
                if (!root.visible) {
                    stormReturn.stop();
                    stormCloud.driftX = 0;
                    stormBolt.opacity = 1.0;
                    stormBolt.scale = 1.0;
                    return;
                }
                stormReturn.restart();
            }

            Shape {
                id: stormCloud
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                antialiasing: true
                smooth: true

                property real driftX: 0
                transform: Translate { x: stormCloud.driftX }

                ShapePath {
                    strokeColor: Theme.weatherCloud
                    strokeWidth: 2
                    fillColor: Theme.weatherCloudFill
                    capStyle: ShapePath.RoundCap
                    joinStyle: ShapePath.RoundJoin
                    PathSvg {
                        path: "M17 14.5H8a4.8 4.8 0 1 1 4.5-6.3h1.3a3.3 3.3 0 1 1 3.2 6.3Z"
                    }
                }
            }

            Shape {
                id: stormBolt
                anchors.fill: parent
                transformOrigin: Item.Center
                preferredRendererType: Shape.CurveRenderer
                antialiasing: true
                smooth: true

                ShapePath {
                    strokeColor: Theme.weatherBolt
                    strokeWidth: 2
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap
                    joinStyle: ShapePath.RoundJoin
                    PathSvg {
                        path: "M13 11.2 L10.2 16.2 L13.8 16.2 L11.2 21.2"
                    }
                }
            }

            SequentialAnimation {
                id: stormCloudLoop
                loops: Animation.Infinite
                NumberAnimation {
                    target: stormCloud; property: "driftX"
                    to: -0.8 * root.amp; duration: 650; easing.type: Easing.InOutSine
                }
                NumberAnimation {
                    target: stormCloud; property: "driftX"
                    to: 0.8 * root.amp; duration: 1300; easing.type: Easing.InOutSine
                }
                NumberAnimation {
                    target: stormCloud; property: "driftX"
                    to: 0; duration: 650; easing.type: Easing.InOutSine
                }
            }

            SequentialAnimation {
                id: stormBoltLoop
                loops: Animation.Infinite
                // Immediate crisp double flash on hover enter (~140ms)
                NumberAnimation { target: stormBolt; property: "opacity"; to: 0.35; duration: 90; easing.type: Easing.OutQuad }
                ParallelAnimation {
                    NumberAnimation { target: stormBolt; property: "opacity"; to: 1.0; duration: 60 }
                    NumberAnimation { target: stormBolt; property: "scale"; to: 1.0 + (0.08 * root.amp); duration: 60 }
                }
                ParallelAnimation {
                    NumberAnimation { target: stormBolt; property: "opacity"; to: 0.42; duration: 75 }
                    NumberAnimation { target: stormBolt; property: "scale"; to: 1.0; duration: 75 }
                }
                ParallelAnimation {
                    NumberAnimation { target: stormBolt; property: "opacity"; to: 1.0; duration: 55 }
                    NumberAnimation { target: stormBolt; property: "scale"; to: 1.0 + (0.06 * root.amp); duration: 55 }
                }
                ParallelAnimation {
                    NumberAnimation { target: stormBolt; property: "opacity"; to: 0.4; duration: 260; easing.type: Easing.OutQuad }
                    NumberAnimation { target: stormBolt; property: "scale"; to: 1.0; duration: 260; easing.type: Easing.OutQuad }
                }
                PauseAnimation { duration: 2200 }
            }

            ParallelAnimation {
                id: stormReturn
                NumberAnimation { target: stormCloud; property: "driftX"; to: 0; duration: root.returnDuration; easing.type: Easing.OutCubic }
                NumberAnimation { target: stormBolt; property: "opacity"; to: 1.0; duration: root.returnDuration; easing.type: Easing.OutCubic }
                NumberAnimation { target: stormBolt; property: "scale"; to: 1.0; duration: root.returnDuration; easing.type: Easing.OutCubic }
            }
        }
    }

    // ========================================================================
    // 6. CLEAR-NIGHT: pendular moon rock (±5°) + 2 staggered 4-point stars
    // ========================================================================
    Component {
        id: clearNightComponent

        Item {
            anchors.fill: parent

            function startAnim() {
                nightReturn.stop();
                moonRockLoop.restart();
                star1Loop.restart();
                star2Loop.restart();
            }

            function returnToRest() {
                moonRockLoop.stop();
                star1Loop.stop();
                star2Loop.stop();
                if (!root.visible) {
                    nightReturn.stop();
                    moonShape.rotation = 0;
                    starOne.scale = 1.0; starOne.opacity = 1.0;
                    starTwo.scale = 1.0; starTwo.opacity = 1.0;
                    return;
                }
                nightReturn.restart();
            }

            Shape {
                id: moonShape
                anchors.fill: parent
                transformOrigin: Item.Center
                preferredRendererType: Shape.CurveRenderer
                antialiasing: true
                smooth: true

                ShapePath {
                    strokeColor: Theme.weatherMoon
                    strokeWidth: 2
                    fillColor: Theme.weatherMoonFill
                    capStyle: ShapePath.RoundCap
                    joinStyle: ShapePath.RoundJoin
                    PathSvg {
                        path: "M11.5 4.2a6.2 6.2 0 0 0 8.5 8.5 7.6 7.6 0 1 1-8.5-8.5Z"
                    }
                }
            }

            Shape {
                id: starOne
                x: 15.2
                y: 2.2
                width: 6
                height: 6
                transformOrigin: Item.Center
                preferredRendererType: Shape.CurveRenderer
                antialiasing: true
                smooth: true

                ShapePath {
                    strokeColor: "transparent"
                    strokeWidth: 0
                    fillColor: Theme.weatherMoon
                    PathSvg {
                        path: "M3 0.6 L3.65 2.35 L5.4 3 L3.65 3.65 L3 5.4 L2.35 3.65 L0.6 3 L2.35 2.35 Z"
                    }
                }
            }

            Shape {
                id: starTwo
                x: 18.0
                y: 7.4
                width: 4.4
                height: 4.4
                transformOrigin: Item.Center
                preferredRendererType: Shape.CurveRenderer
                antialiasing: true
                smooth: true

                ShapePath {
                    strokeColor: "transparent"
                    strokeWidth: 0
                    fillColor: Theme.weatherMoon
                    PathSvg {
                        path: "M2.2 0.4 L2.68 1.72 L4.0 2.2 L2.68 2.68 L2.2 4.0 L1.72 2.68 L0.4 2.2 L1.72 1.72 Z"
                    }
                }
            }

            SequentialAnimation {
                id: moonRockLoop
                loops: Animation.Infinite
                NumberAnimation {
                    target: moonShape; property: "rotation"
                    to: 5 * root.amp; duration: 750; easing.type: Easing.InOutSine
                }
                NumberAnimation {
                    target: moonShape; property: "rotation"
                    to: -5 * root.amp; duration: 1500; easing.type: Easing.InOutSine
                }
                NumberAnimation {
                    target: moonShape; property: "rotation"
                    to: 0; duration: 750; easing.type: Easing.InOutSine
                }
            }

            SequentialAnimation {
                id: star1Loop
                loops: Animation.Infinite
                ParallelAnimation {
                    NumberAnimation { target: starOne; property: "scale"; to: 1.0 + (0.15 * root.amp); duration: 500; easing.type: Easing.InOutSine }
                    NumberAnimation { target: starOne; property: "opacity"; to: 1.0; duration: 500; easing.type: Easing.InOutSine }
                }
                ParallelAnimation {
                    NumberAnimation { target: starOne; property: "scale"; to: 1.0 - (0.22 * root.amp); duration: 1000; easing.type: Easing.InOutSine }
                    NumberAnimation { target: starOne; property: "opacity"; to: 0.35; duration: 1000; easing.type: Easing.InOutSine }
                }
                ParallelAnimation {
                    NumberAnimation { target: starOne; property: "scale"; to: 1.0; duration: 500; easing.type: Easing.InOutSine }
                    NumberAnimation { target: starOne; property: "opacity"; to: 1.0; duration: 500; easing.type: Easing.InOutSine }
                }
            }

            SequentialAnimation {
                id: star2Loop
                loops: Animation.Infinite
                ParallelAnimation {
                    NumberAnimation { target: starTwo; property: "scale"; to: 1.0 - (0.22 * root.amp); duration: 550; easing.type: Easing.InOutSine }
                    NumberAnimation { target: starTwo; property: "opacity"; to: 0.35; duration: 550; easing.type: Easing.InOutSine }
                }
                ParallelAnimation {
                    NumberAnimation { target: starTwo; property: "scale"; to: 1.0 + (0.15 * root.amp); duration: 1100; easing.type: Easing.InOutSine }
                    NumberAnimation { target: starTwo; property: "opacity"; to: 1.0; duration: 1100; easing.type: Easing.InOutSine }
                }
                ParallelAnimation {
                    NumberAnimation { target: starTwo; property: "scale"; to: 1.0; duration: 550; easing.type: Easing.InOutSine }
                    NumberAnimation { target: starTwo; property: "opacity"; to: 1.0; duration: 550; easing.type: Easing.InOutSine }
                }
            }

            ParallelAnimation {
                id: nightReturn
                NumberAnimation { target: moonShape; property: "rotation"; to: 0; duration: root.returnDuration; easing.type: Easing.OutCubic }
                NumberAnimation { target: starOne; property: "scale"; to: 1.0; duration: root.returnDuration; easing.type: Easing.OutCubic }
                NumberAnimation { target: starOne; property: "opacity"; to: 1.0; duration: root.returnDuration; easing.type: Easing.OutCubic }
                NumberAnimation { target: starTwo; property: "scale"; to: 1.0; duration: root.returnDuration; easing.type: Easing.OutCubic }
                NumberAnimation { target: starTwo; property: "opacity"; to: 1.0; duration: root.returnDuration; easing.type: Easing.OutCubic }
            }
        }
    }
}
