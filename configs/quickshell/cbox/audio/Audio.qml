pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

// The audio service the bar items, drop-downs, OSD and settings section share:
// the default output and input with their volume and mute, every output and input
// device, the applications' streams, and who holds a microphone or a camera.
// All of it is derived from PipeGraph.qml (the raw PipeWire graph), nothing here
// imports PipeWire.
//
// Devices and streams are AudioNode objects (audio/AudioNode.qml). They stay the
// same objects while the node lives and update in place, so views bind to them;
// the lists below are plain arrays that change when a node comes, goes or
// changes what it is.
//
// Three facts the UI keeps apart:
//   default device   which device new streams go to (PipeWire's real default)
//   a stream's device where a running stream actually is: after a change of
//                    default, streams pinned to another device stay there
//   muted / in use   a device's mute switch, and whether an application holds
//                    it open: a muted microphone can still be held
Singleton {
    id: root

    // The PipeWire graph has been read.
    readonly property bool ready: PipeGraph.ready

    // ---- devices -----------------------------------------------------------------

    // Every node of the graph as an AudioNode.
    property var all: []

    // Output and input devices, by name. No inputs is a normal state: [].
    readonly property var outputs: all.filter(n => n.isOutput).sort(byLabel)
    readonly property var inputs: all.filter(n => n.isInput).sort(byLabel)

    // The defaults PipeWire uses now; null when there is none (no input device).
    readonly property var defaultOutput: wrapperOf(PipeGraph.defaultSink)
    readonly property var defaultInput: wrapperOf(PipeGraph.defaultSource)

    // The device last asked for as default when PipeWire does not use it (it is
    // gone, or cannot be the default); null when there is nothing to tell.
    readonly property var wantedOutput: differing(wrapperOf(PipeGraph.preferredSink), defaultOutput)
    readonly property var wantedInput: differing(wrapperOf(PipeGraph.preferredSource), defaultInput)

    readonly property bool hasOutput: defaultOutput !== null
    readonly property bool hasInput: defaultInput !== null

    // 0 .. 1 (above 1 is amplification); 0 without a device.
    readonly property real outputVolume: defaultOutput !== null ? defaultOutput.volume : 0
    readonly property bool outputMuted: defaultOutput !== null && defaultOutput.muted
    readonly property real inputVolume: defaultInput !== null ? defaultInput.volume : 0
    // The default input's mute switch. Not "in use": see micInUse.
    readonly property bool inputMuted: defaultInput !== null && defaultInput.muted

    // ---- streams -------------------------------------------------------------------

    // Applications' audio output streams.
    readonly property var playbackStreams: all.filter(n => n.kind === "playback" && !n.isMeter).sort(byLabel)

    // Applications' audio and video input streams (the shell's own level meter is not one).
    readonly property var captureStreams: all.filter(n => (n.kind === "capture" || n.kind === "video-capture") && !n.isMeter).sort(byLabel)

    // The streams that have a volume of their own: audio playback and audio capture
    // (a video stream has none).
    readonly property var volumeStreams: playbackStreams.concat(captureStreams.filter(s => s.kind === "capture"))

    // Streams that play on a device other than the default output, and microphone
    // streams that record from a device other than the default input: still where
    // they were when the default changed. Each can be moved to the default.
    readonly property var strayPlayback: defaultOutput === null ? [] : playbackStreams.filter(s => s.active && s.peer !== null && s.peer !== defaultOutput)
    readonly property var strayCapture: defaultInput === null ? [] : captureStreams.filter(s => s.holds === "microphone" && s.peer !== null && s.peer !== defaultInput)

    // ---- who holds a microphone or a camera ------------------------------------------------

    // One entry per application and source it holds open right now:
    //   { app, what: "microphone" | "camera" | "screen" | "video", from, muted, streams }
    // `from` names the source; `muted` is that source's own mute switch (a muted
    // microphone is still held open). A capture stream counts when its link carries
    // data (PipeWire's Active); one that only records what a sink plays does not.
    readonly property var holders: {
        const groups = {};
        for (const stream of captureStreams) {
            if (stream.holds !== "microphone" && stream.holds !== "video")
                continue;
            const what = stream.holds === "video" ? videoWhat(stream.peer) : "microphone";
            const from = stream.peer !== null ? stream.peer.label : "";
            const key = stream.appName + "\u0000" + what + "\u0000" + from;
            if (groups[key] === undefined)
                groups[key] = { app: stream.appName, what: what, from: from, muted: stream.peer !== null && stream.peer.muted, streams: [] };
            groups[key].streams.push(stream);
        }
        return Object.keys(groups).sort().map(key => groups[key]);
    }

    readonly property bool micInUse: holders.some(h => h.what === "microphone")
    readonly property bool videoInUse: holders.some(h => h.what !== "microphone")
    readonly property bool capturing: holders.length > 0

    // ---- changes the OSD shows --------------------------------------------------------------

    // The default output's volume or mute, or the default input's mute, changed
    // on the device that was already the default (so not a switch of default, and
    // not the first reading): what = "output" | "input". Whoever made the change.
    signal adjusted(string what)

    // ---- actions -----------------------------------------------------------------------------

    // Adds `delta` (of full scale) to the output volume, in steps of 1 %, within 0..1.
    function stepOutputVolume(delta: real): void {
        const device = defaultOutput;
        if (device === null)
            return;
        const next = Math.round((device.volume + delta) * 100) / 100;
        device.setVolume(delta > 0 ? Math.max(device.volume, Math.min(1, next)) : Math.max(0, next));
    }

    function setOutputVolume(value: real): void {
        if (defaultOutput !== null)
            defaultOutput.setVolume(Math.max(0, Math.min(1, value)));
    }

    function setInputVolume(value: real): void {
        if (defaultInput !== null)
            defaultInput.setVolume(Math.max(0, Math.min(1, value)));
    }

    function toggleOutputMute(): void {
        if (defaultOutput !== null)
            defaultOutput.toggleMuted();
    }

    function toggleInputMute(): void {
        if (defaultInput !== null)
            defaultInput.toggleMuted();
    }

    // Makes `device` the default for new streams. Running streams that follow the
    // default move with it; streams pinned elsewhere stay (see strayPlayback).
    function setDefaultOutput(device: var): void {
        if (device !== null && device.isOutput)
            PipeGraph.setDefaultSink(device.node);
    }

    function setDefaultInput(device: var): void {
        if (device !== null && device.isInput)
            PipeGraph.setDefaultSource(device.node);
    }

    // Moves one running stream to `device` (a different thing from changing the default).
    // Refused (false) for a stream whose application forbids moving it.
    function moveStream(stream: var, device: var): bool {
        if (stream === null || device === null || !stream.movable)
            return false;
        PipeGraph.moveStream(stream.node, device.node);
        return true;
    }

    // ---- helpers -------------------------------------------------------------------------------

    // The AudioNode of a raw PwNode; null for null or a node not (yet) in `all`.
    function wrapperOf(node: var): var {
        if (node === null || node === undefined)
            return null;
        for (const candidate of all) {
            if (candidate.node === node)
                return candidate;
        }
        return null;
    }

    function differing(wanted: var, actual: var): var {
        return wanted !== null && wanted !== actual ? wanted : null;
    }

    function byLabel(a: var, b: var): int {
        return a.label.localeCompare(b.label) || a.id - b.id;
    }

    // What a video source is: its device API tells a camera.
    function videoWhat(source: var): string {
        if (source === null)
            return "video";
        const api = source.props["device.api"] ?? "";
        if (api === "v4l2" || api === "libcamera" || source.props["api.v4l2.cap.card"] !== undefined)
            return "camera";
        if (source.props["media.role"] === "Screen")
            return "screen";
        return "video";
    }

    function _collect(): void {
        const list = [];
        for (let i = 0; i < nodes.count; ++i)
            list.push(nodes.objectAt(i));
        all = list;
    }

    Instantiator {
        id: nodes

        model: ScriptModel {
            values: PipeGraph.nodes
        }
        delegate: AudioNode {}

        onObjectAdded: Qt.callLater(root._collect)
        onObjectRemoved: Qt.callLater(root._collect)
    }

    // ---- what changed, for the OSD ---------------------------------------------------------------

    // The last reading of the device that is the default now. An id of -1: no
    // reading yet (no default, or its node not fully bound).
    property int _outputId: -1
    property real _outputVolume: 0
    property bool _outputMuted: false
    property int _inputId: -1
    property bool _inputMuted: false

    function _sampleOutput(): void {
        const device = defaultOutput;
        if (device === null || !device.ready) {
            _outputId = -1;
            return;
        }
        const changed = _outputId === device.id && (device.muted !== _outputMuted || Math.abs(device.volume - _outputVolume) > 0.0005);
        _outputId = device.id;
        _outputVolume = device.volume;
        _outputMuted = device.muted;
        if (changed)
            adjusted("output");
    }

    function _sampleInput(): void {
        const device = defaultInput;
        if (device === null || !device.ready) {
            _inputId = -1;
            return;
        }
        const changed = _inputId === device.id && device.muted !== _inputMuted;
        _inputId = device.id;
        _inputMuted = device.muted;
        if (changed)
            adjusted("input");
    }

    // The default's node is fully bound: its volume and mute can be trusted. Until
    // then (just after start, or after a switch of the default) nothing is compared.
    readonly property bool outputBound: defaultOutput !== null && defaultOutput.ready
    readonly property bool inputBound: defaultInput !== null && defaultInput.ready

    onDefaultOutputChanged: _sampleOutput()
    onOutputVolumeChanged: _sampleOutput()
    onOutputMutedChanged: _sampleOutput()
    onOutputBoundChanged: _sampleOutput()
    onDefaultInputChanged: _sampleInput()
    onInputMutedChanged: _sampleInput()
    onInputBoundChanged: _sampleInput()
}
