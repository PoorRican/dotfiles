import QtQuick
import Quickshell.Services.Pipewire

// The live level of one audio node (the default input): the peak of its signal,
// 0..1, as PwNodePeakMonitor measures it. The monitor records from the node
// while `enabled`, so turn it on only while something shows the level: it opens
// a capture stream (which Audio.qml leaves out of the apps that hold a
// microphone) and keeps the device running.
QtObject {
    id: root

    // The raw PipeWire node (AudioNode.node) to measure; null: nothing to measure.
    property var node: null

    // Measure now. Off: no stream, and `level` is 0.
    property bool enabled: false

    // Peak of the loudest channel, 0..1; 0 while off. Quickshell reports it on the
    // same cube-root scale as PipeWire volumes (measured: a tone of amplitude 0.366
    // reads 0.715, 0.366^(1/3)), so level^3 is the linear amplitude.
    readonly property real level: monitor.enabled ? Math.min(1, monitor.peak) : 0

    readonly property PwNodePeakMonitor monitor: PwNodePeakMonitor {
        node: root.node
        enabled: root.enabled && root.node !== null
    }
}
