import QtQuick
import "../../theme"

Text {
    id: root

    // Formal 5-role typography scale: "micro" | "caption" | "body" | "title" | "display"
    property string role: "body"
    property bool tabular: false
    property bool mono: false

    readonly property real roleSizePx: {
        if (mono) {
            if (role === "micro") {
                return Math.max(8, Math.round(Theme.monoFontSize - 1.5));
            }
            if (role === "caption") {
                return Math.max(9, Math.round(Theme.monoFontSize - 0.5));
            }
            if (role === "title") {
                return Theme.monoFontSize + 1;
            }
            if (role === "display") {
                return Theme.fontSizeDisplay;
            }
            return Theme.monoFontSize;
        }
        if (role === "micro") {
            return Theme.fontSizeMicro;
        }
        if (role === "caption") {
            return Theme.fontSizeCaption;
        }
        if (role === "title") {
            return Theme.fontSizeTitle;
        }
        if (role === "display") {
            return Theme.fontSizeDisplay;
        }
        return Theme.fontSizeBody;
    }

    readonly property int roleWeight: {
        if (role === "caption") {
            return Font.Normal;
        }
        if (role === "title" || role === "display") {
            return Font.DemiBold;
        }
        return Font.Medium;
    }

    readonly property real roleLetterSpacing: {
        if (role === "micro") {
            return 0.11; // +0.01em at 10.5px
        }
        if (role === "title") {
            return -0.13; // -0.01em at 13px
        }
        if (role === "display") {
            return -0.72; // -0.02em at 36px
        }
        return 0;
    }

    textFormat: Text.PlainText
    renderType: Theme.fontRenderType
    color: Theme.textPrimary
    font.family: mono ? Theme.monoFontFamily : Theme.fontFamily
    font.pointSize: roleSizePx * 0.75
    font.weight: roleWeight
    font.letterSpacing: roleLetterSpacing
    font.features: tabular ? ({ "tnum": 1 }) : ({})
}
