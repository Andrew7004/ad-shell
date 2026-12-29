import QtQuick
import "../../theme"

// Starts a window's enter animation only once frames are flowing.
// Mapping a fresh layer surface takes ~100 ms and its first frame stalls another
// ~50 ms; an enter animation started in Component.onCompleted is mostly over by
// then and looks like a stutter. arm() waits two rendered frames, then emits ready().
// Runs only between an open and the animation's start: no idle cost.
FrameAnimation {
    id: gate

    property int frames: 0
    signal ready()

    function arm() {
        frames = 0;
        if (Theme.motionEnabled) {
            gate.start();
        } else {
            gate.ready();
        }
    }

    running: false
    onTriggered: {
        frames++;
        if (frames >= 2) {
            gate.stop();
            gate.ready();
        }
    }
}
