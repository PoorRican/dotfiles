pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire

// The PipeWire graph, as raw nodes and links. This file and InputMeter.qml are
// the only code that imports Quickshell.Services.Pipewire; everything else reads
// the graph through Audio.qml, so a test can replace these two files with fakes
// that feed the rest of the audio code a graph of its own.
//
// What a node is is told by `kindOf`; what is linked to what by `links` (one
// PwLink per channel, source -> target, with a state). Nothing here decides what
// is "in use" or "the default": Audio.qml does.
Singleton {
    id: root

    // Quickshell has synced with the PipeWire server.
    readonly property bool ready: Pipewire.ready

    // Every PwNode and every PwLink; the arrays change when one appears or goes.
    readonly property var nodes: Pipewire.nodes.values
    readonly property var links: Pipewire.links.values

    // The default sink and source PipeWire really uses now (null when none). Not
    // the preference: `preferred*` is what was asked for, which PipeWire follows
    // only while that node exists.
    readonly property var defaultSink: Pipewire.defaultAudioSink
    readonly property var defaultSource: Pipewire.defaultAudioSource
    readonly property var preferredSink: Pipewire.preferredDefaultAudioSink
    readonly property var preferredSource: Pipewire.preferredDefaultAudioSource

    // Properties, volume and mute of an unbound node are not valid, and neither is
    // the state of an unbound link: bind them all.
    PwObjectTracker {
        objects: root.nodes.concat(root.links)
    }

    // "sink" | "source" | "duplex" (a device that is both: Audio/Duplex)
    // "playback"      an application's audio output stream (Stream/Output/Audio)
    // "capture"       an application's audio input stream (Stream/Input/Audio)
    // "video-capture" an application's video input stream (Stream/Input/Video)
    // "video-source"  a camera or screen source (Video/Source)
    // "other"         anything else (drivers, MIDI, video sinks)
    //
    // Quickshell types audio nodes only; a video stream has type Untracked, so
    // those are told apart by their media.class (readable once the node is bound).
    function kindOf(node: var): string {
        switch (node.type) {
        case PwNodeType.AudioSink:
            return "sink";
        case PwNodeType.AudioSource:
            return "source";
        case PwNodeType.AudioDuplex:
            return "duplex";
        case PwNodeType.AudioOutStream:
            return "playback";
        case PwNodeType.AudioInStream:
            return "capture";
        case PwNodeType.VideoSource:
            return "video-source";
        }
        const mediaClass = (node.properties ?? {})["media.class"];
        if (mediaClass === "Stream/Input/Video")
            return "video-capture";
        if (mediaClass === "Video/Source")
            return "video-source";
        return "other";
    }

    // The link carries data now (PipeWire's Active; Paused is a connected stream
    // that is idle, for example corked).
    function linkActive(link: var): bool {
        return link.state === PwLinkState.Active;
    }

    // Asks PipeWire to make `node` the default sink / source. Only the streams that
    // follow the default move with it.
    function setDefaultSink(node: var): void {
        Pipewire.preferredDefaultAudioSink = node;
    }

    function setDefaultSource(node: var): void {
        Pipewire.preferredDefaultAudioSource = node;
    }

    // Moves one running stream (a node of kind "playback" or "capture") to
    // `target` (a sink or a source). Quickshell cannot make or break links, so this
    // asks the PulseAudio compatibility layer of PipeWire, whose stream index is the
    // node's object.serial: `pactl move-sink-input <serial> <sink name>`.
    function moveStream(node: var, target: var): void {
        const verb = kindOf(node) === "playback" ? "move-sink-input" : "move-source-output";
        const serial = String((node.properties ?? {})["object.serial"] ?? "");
        if (serial === "") {
            console.warn("cbox PipeGraph: stream " + node.name + " has no object.serial; not moved");
            return;
        }
        const job = mover.createObject(root, { command: ["pactl", verb, serial, target.name] });
        job.running = true;
    }

    Component {
        id: mover

        Process {
            id: job

            property int code: -1
            property bool exited: false
            property bool drained: false

            // Logs a failure (with what the command said) once it has exited and its
            // error output has been read, then goes.
            function settle(): void {
                if (!exited || !drained)
                    return;
                if (code !== 0)
                    console.warn("cbox PipeGraph: `" + command.join(" ") + "` exited with " + code + ": " + errors.text.trim());
                destroy();
            }

            stderr: StdioCollector {
                id: errors

                onStreamFinished: {
                    job.drained = true;
                    job.settle();
                }
            }

            onExited: (exitCode, status) => {
                job.code = exitCode;
                job.exited = true;
                job.settle();
            }
        }
    }
}
