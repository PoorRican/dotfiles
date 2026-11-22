pragma ComponentBehavior: Bound

import QtQuick

// One PipeWire node as the shell uses it: a device (sink, source) or an
// application's stream, with its label, volume and mute and, for a stream, the
// device it is connected to. Audio.qml makes one per node of PipeGraph.nodes;
// they stay the same objects while the node lives, so a view can hold on to one.
//
// Read-only except through setVolume() and setMuted().
QtObject {
    id: root

    // The raw PwNode.
    required property var modelData
    readonly property var node: modelData

    readonly property int id: node.id
    readonly property string name: node.name
    readonly property var props: node.properties ?? ({})

    // PipeGraph.kindOf: "sink" "source" "duplex" "playback" "capture" "video-capture" "video-source" "other".
    readonly property string kind: PipeGraph.kindOf(node)

    readonly property bool isOutput: kind === "sink" || kind === "duplex"
    readonly property bool isInput: kind === "source" || kind === "duplex"
    readonly property bool isStream: kind === "playback" || kind === "capture" || kind === "video-capture"

    // Quickshell's own level meter records as an application; it is not one.
    readonly property bool isMeter: props["application.name"] === "Quickshell Peak Detect"

    // Fully bound: volume, mute, properties and links can be trusted.
    readonly property bool ready: node.ready

    // ---- what to call it --------------------------------------------------------

    // Streams: the application. Devices: the description ("Radeon ... (HDMI)").
    readonly property string appName: props["application.name"] || props["application.process.binary"] || props["node.name"] || node.name
    // What the application says it is playing or recording (often empty or generic).
    readonly property string title: props["media.name"] ?? ""
    readonly property string label: isStream ? appName : (node.description || node.nickname || node.name)

    // The pulse index of a stream.
    readonly property int serial: Number(props["object.serial"] ?? -1)

    // An application can forbid moving its stream (PulseAudio's DONT_MOVE, PipeWire's
    // node.dont-reconnect); the pulse layer then refuses `move-sink-input`.
    readonly property bool movable: props["node.dont-reconnect"] !== "true"

    // ---- volume and mute ----------------------------------------------------------

    // 0..1 for a normal setting (above 1 is amplification), the scale `wpctl
    // get-volume` prints. 0 for a node without audio.
    readonly property real volume: node.audio ? node.audio.volume : 0
    readonly property bool muted: node.audio ? node.audio.muted : false

    function setVolume(value: real): void {
        if (node.audio)
            node.audio.volume = Math.max(0, value);
    }

    function setMuted(value: bool): void {
        if (node.audio)
            node.audio.muted = value;
    }

    function toggleMuted(): void {
        setMuted(!muted);
    }

    // ---- defaults -------------------------------------------------------------------

    // The default PipeWire really uses now (not the one asked for).
    readonly property bool isDefault: (isOutput && PipeGraph.defaultSink === node) || (isInput && PipeGraph.defaultSource === node)

    // ---- where a stream is connected ---------------------------------------------------

    // The link that connects this stream to a device: from a playback stream to a
    // sink, from a source to a capture stream. An active link beats an idle one.
    // null: not connected.
    readonly property var link: {
        const outgoing = kind === "playback";
        let best = null;
        for (const candidate of PipeGraph.links) {
            if ((outgoing ? candidate.source : candidate.target) !== node)
                continue;
            if (best === null || (!PipeGraph.linkActive(best) && PipeGraph.linkActive(candidate)))
                best = candidate;
        }
        return best;
    }

    // The node at the other end of that link.
    readonly property var peerNode: link === null ? null : (kind === "playback" ? link.target : link.source)

    // The stream is connected and data flows: a playback stream that plays, a
    // capture stream that records.
    readonly property bool active: link !== null && PipeGraph.linkActive(link)

    // The AudioNode of peerNode (null when unconnected or not a node of the graph).
    readonly property var peer: Audio.wrapperOf(peerNode)

    // What an active capture stream holds open:
    //   "microphone"  records from an audio source (a microphone, a line input)
    //   "video"       records from a video source (a camera, a screen cast)
    //   "output"      records what a sink or another stream plays: not a microphone
    //   ""            not a capture stream, not connected, or idle
    readonly property string holds: {
        if (isMeter || !active || peerNode === null)
            return "";
        if (kind === "video-capture")
            return "video";
        if (kind !== "capture")
            return "";
        const from = PipeGraph.kindOf(peerNode);
        return from === "source" || from === "duplex" ? "microphone" : "output";
    }
}
