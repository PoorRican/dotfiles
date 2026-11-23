import QtQuick
import QtQuick.Shapes
import qs

// The Lacquer style board: every item of qs.deco in the current palette, laid out like the approved mockup's
// components board, with the sheets and ornaments of the later mockup round.
// It is a plain Item (3440 x 1800) for checking the look; nothing in the shell loads it. Render it with a scratch
// entry file in the shell's root that puts `Board {}` in a Window and calls `grabToImage` (deco/README.md).
//
// Translucency blends over the faux windows drawn here, but nothing is blurred: the compositor does that. The faux
// windows belong to the board, not to any item.

Item {
    id: board

    width: 3440
    height: 1800

    component Caption: RoleText {
        role: "caption"
        color: Theme.mutedT
    }

    component Note: RoleText {
        role: "note"
        color: Theme.fg2
        wrapMode: Text.WordWrap
    }

    component Rule: Item {
        id: rule

        property string num: ""
        property string title: ""

        height: 16

        RoleText {
            id: n
            role: "heading"
            text: rule.num
            color: Theme.accT
        }

        RoleText {
            id: t
            x: n.width + 16
            role: "heading"
            text: rule.title
            color: Theme.fg
        }

        Rectangle {
            x: t.x + t.width + 16
            y: 7
            width: Math.max(0, rule.width - x)
            height: 1
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Theme.edge }
                GradientStop { position: 1; color: Theme.alpha(Theme.edge, 0) }
            }
        }
    }

    // A faux window under the glass (board only).
    component FauxWindow: Item {
        id: win

        property bool active: false
        property string kind: "code"

        CutShape {
            anchors.fill: parent
            fillColor: Theme.bg
            frame: "secondary"
            lineColor: win.active ? Theme.accentDim : Theme.edge
        }

        Column {
            x: 40
            y: 36
            spacing: 14
            opacity: win.active ? 1 : 0.66

            Repeater {
                model: win.kind === "code" ? [[0.22, true], [0.62, false], [0.48, false], [0.70, false], [0.26, true], [0.55, false], [0.40, false], [0.66, false], [0.34, false], [0.55, false], [0.44, false], [0.62, false]] : [[0.3, false], [0.8, false], [0.6, false], [0.9, false]]

                delegate: Rectangle {
                    required property var modelData

                    width: (win.width - 80) * modelData[0]
                    height: 6
                    color: modelData[1] ? Theme.accent : Theme.fg2
                    opacity: modelData[1] ? 0.8 : 0.5
                }
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.wall
    }

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: Theme.alpha(Theme.accent, 0.05) }
            GradientStop { position: 0.45; color: Theme.alpha(Theme.accent, 0) }
        }
    }

    RoleText {
        x: 60
        y: 36
        role: "heading"
        font.pixelSize: 28
        font.letterSpacing: 28 * 0.56
        text: "Lacquer"
        color: Theme.fg
    }

    RoleText {
        x: 62
        y: 84
        role: "heading"
        text: "Core primitives and controls  ·  theme " + Theme.themeName
        color: Theme.accT
    }

    // the eight palette colours
    Row {
        x: 3440 - 60 - width
        y: 34
        spacing: 16

        Repeater {
            model: ["bg", "bgAlt", "edge", "fg", "muted", "accent", "accentDim", "urgent"]

            delegate: Column {
                required property string modelData

                spacing: 8

                CutShape {
                    width: 38
                    height: 38
                    stair: true
                    fillColor: Theme[modelData]
                    frame: "secondary"
                    anchors.horizontalCenter: parent.horizontalCenter
                }

                Caption {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: modelData
                    font.pixelSize: 9
                    font.letterSpacing: 9 * 0.14
                }
            }
        }
    }

    // ---- 01 buttons --------------------------------------------------------
    Rule { x: 60; y: 150; width: 760; num: "01"; title: "Buttons" }

    Repeater {
        model: ["primary", "quiet"]

        delegate: Item {
            id: btnRow

            required property string modelData
            required property int index

            Repeater {
                model: [["normal", false, false, true], ["hover", true, false, true], ["pressed", false, true, true], ["disabled", false, false, false]]

                delegate: Column {
                    required property var modelData
                    required property int index

                    x: 60 + index * 190
                    y: 194 + btnRow.index * 100
                    spacing: 14

                    Button {
                        width: 168
                        size: "large"
                        label: btnRow.modelData === "primary" ? "Apply" : "Cancel"
                        kind: btnRow.modelData
                        hot: parent.modelData[1]
                        down: parent.modelData[2]
                        enabled: parent.modelData[3]
                    }

                    Caption {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: parent.modelData[0]
                    }
                }
            }
        }
    }

    Note {
        x: 60
        y: 400
        width: 760
        text: "Hover lifts the fill, pressed sinks the label by 1 px, disabled drops to the edge colour. No glow, no halo: states are fills and one line."
    }

    Button { x: 60; y: 450; label: "Compact"; kind: "primary" }
    Button { x: 190; y: 450; label: "Regular"; size: "regular" }
    Button { x: 320; y: 450; label: "Pin"; toggled: true }
    Button { x: 410; y: 450; label: "Delete"; danger: true }
    Button { x: 530; y: 450; label: "Marked"; marked: true }
    Button { x: 660; y: 450; width: 22; height: 22; label: "x" }
    Button { x: 700; y: 450; width: 56; label: "\uf04b"; role: "icon" }
    Button { x: 60; y: 520; label: "Dismiss"; kind: "ghost" }
    Button { x: 190; y: 520; label: "Sessions"; kind: "ghost"; toggled: true }
    Button { x: 330; y: 520; label: "Marked"; kind: "ghost"; marked: true }
    Button { x: 460; y: 520; label: "Delete"; kind: "ghost"; danger: true }
    Button { x: 590; y: 520; label: "Off"; kind: "ghost"; enabled: false }
    Button { x: 700; y: 520; width: 28; label: "\uf00d"; role: "icon"; kind: "ghost"; flat: true }

    // ---- 02 toggle, slider, choice -----------------------------------------
    Rule { x: 900; y: 150; width: 720; num: "02"; title: "Toggle, slider, choice" }

    Column {
        x: 900; y: 198; spacing: 12
        Toggle { checked: true }
        Caption { text: "on" }
    }

    Column {
        x: 1000; y: 198; spacing: 12
        Toggle { checked: false }
        Caption { text: "off" }
    }

    Column {
        x: 1100; y: 198; spacing: 12
        Toggle { checked: false; enabled: false }
        Caption { text: "disabled" }
    }

    Column {
        x: 1250; y: 192; spacing: 6
        Slider { width: 330; value: 0.34 }
        Caption { text: "slider · 34%" }
    }

    Column {
        x: 900; y: 298; spacing: 12
        Choice { cellWidth: 96; value: "regular"; options: [{ value: "compact", label: "Compact" }, { value: "regular", label: "Regular" }, { value: "roomy", label: "Roomy" }] }
        Caption { text: "three-way choice" }
    }

    Column {
        x: 1300; y: 298; spacing: 12
        Choice { cellWidth: 96; value: "compact"; options: [{ value: "compact", label: "Compact" }, { value: "regular", label: "Regular" }, { value: "roomy", label: "Roomy" }] }
        Caption { text: "first selected" }
    }

    Column {
        x: 900; y: 394; spacing: 12
        Choice {
            value: "solid-gold"
            options: [{ value: "solid-gold", label: "solid-gold", swatch: [Theme.accent, Theme.bg] }, { value: "sourcerer", label: "sourcerer", swatch: ["#16a085", "#2b2c2b"] }]
        }
        Caption { text: "auto-width cells with swatches" }
    }

    Column {
        x: 1300; y: 394; spacing: 12
        Slider { width: 330; value: 0.8; live: false }
        Caption { text: "not live" }
    }

    Note {
        x: 900
        y: 470
        width: 700
        text: "Controls use the stair cut. Knob and thumb are the same 45° diamond; the chosen cell is solid accent."
    }

    // ---- 03 workspace widget (composed from CutShape) -------------------------
    Rule { x: 1700; y: 150; width: 760; num: "03"; title: "Cells from the primitives" }

    Repeater {
        model: [["active", 1], ["occupied", 2], ["empty", 4], ["urgent", 6]]

        delegate: Item {
            id: cell

            required property var modelData
            required property int index

            x: 1700 + index * 190
            y: 214
            width: 64
            height: 64

            CutShape {
                anchors.fill: parent
                stair: true
                fillColor: cell.modelData[0] === "active" ? Theme.accent : (cell.modelData[0] === "urgent" ? Theme.urg14 : "transparent")
                frame: cell.modelData[0] === "urgent" ? "secondary" : "none"
                lineColor: Theme.urgent
            }

            Rectangle {
                visible: cell.modelData[0] === "occupied" || cell.modelData[0] === "urgent"
                x: 26
                y: 52
                width: 12
                height: 2
                color: cell.modelData[0] === "urgent" ? Theme.urgent : Theme.accentDim
            }

            RoleText {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: cell.modelData[0] === "occupied" || cell.modelData[0] === "urgent" ? -4 : 0
                role: "label"
                text: cell.modelData[1]
                font.pixelSize: 28
                font.letterSpacing: 0
                color: cell.modelData[0] === "active" ? Theme.bg : (cell.modelData[0] === "occupied" ? Theme.fg : (cell.modelData[0] === "empty" ? Theme.mutedT : Theme.urgT))
                font.weight: cell.modelData[0] === "active" || cell.modelData[0] === "urgent" ? 700 : (cell.modelData[0] === "occupied" ? 600 : 500)
            }

            Caption {
                y: 78
                text: cell.modelData[0]
                color: Theme.fg
            }
        }
    }

    // ---- 04 corner family and line system ----------------------------------------
    Rule { x: 2540; y: 150; width: 840; num: "04"; title: "Corner family and line system" }

    CutShape { x: 2540; y: 200; width: 150; height: 96; fillColor: Theme.glassSheet; frame: "secondary"; lineColor: Theme.lit }
    Caption { x: 2540; y: 310; text: "16 · cut"; color: Theme.fg }
    Note { x: 2540; y: 328; width: 150; text: "windows, panel, drop-downs, popups" }

    CutShape { x: 2740; y: 218; width: 110; height: 60; cut: 8; fillColor: Theme.alpha(Theme.ink, 0.6); frame: "secondary" }
    Caption { x: 2740; y: 310; text: "8 · cut"; color: Theme.fg }
    Note { x: 2740; y: 328; width: 150; text: "cards, inputs, tool line" }

    CutShape { x: 2900; y: 228; width: 104; height: 40; stair: true; frame: "secondary"; lineColor: Theme.accent }
    Caption { x: 2900; y: 310; text: "8 · stair"; color: Theme.fg }
    Note { x: 2900; y: 328; width: 150; text: "buttons, toggles, chips, workspace cells" }

    CutShape {
        x: 3090; y: 200; width: 100; height: 90
        points: [[0, 56], [28, 56], [28, 28], [56, 28], [56, 0], [100, 0], [100, 90], [0, 90]]
        frame: "secondary"; lineColor: Theme.accent
    }
    Shape {
        x: 3090; y: 200
        preferredRendererType: Shape.CurveRenderer
        Band { polygons: [[[0, 56], [56, 0], [56, 1], [1, 56]]]; color: Theme.alpha(Theme.accentDim, 0.9) }
    }
    Caption { x: 3090; y: 310; text: "stair on the diagonal"; color: Theme.fg }
    Note { x: 3090; y: 328; width: 220; text: "the same cut as two steps; the inner corners sit on the 45° diagonal (shown 7× here)" }

    CutShape { x: 2540; y: 420; width: 220; height: 110; fillColor: Theme.glassSheet; frame: "primary" }
    Caption { x: 2540; y: 548; text: "primary"; color: Theme.fg }
    Note { x: 2540; y: 566; width: 220; text: "2 px accent, 3 px gap, 1 px accentDim. Focus surfaces only." }

    CutShape { x: 2800; y: 420; width: 220; height: 110; fillColor: Theme.glassSheet; frame: "secondary" }
    Caption { x: 2800; y: 548; text: "secondary"; color: Theme.fg }
    Note { x: 2800; y: 566; width: 220; text: "1 px edge colour. Everything else." }

    CutShape { x: 3060; y: 420; width: 220; height: 110; fillColor: Theme.glassSheet; frame: "secondary"; lit: "right" }
    Caption { x: 3060; y: 548; text: "lit edge"; color: Theme.fg }
    Note { x: 3060; y: 566; width: 220; text: "The secondary line, lit on a sheet's leading edge (right here)." }

    // ---- 05 switcher on glass over faux windows -------------------------------------
    Rule { x: 60; y: 636; width: 2200; num: "05"; title: "Glass sheet and cards, over faux windows" }

    Item {
        id: scene

        x: 60
        y: 676
        width: 2200
        height: 440
        clip: true

        FauxWindow { x: 0; y: 0; width: 1090; height: 440; active: true }
        FauxWindow { x: 1110; y: 0; width: 1090; height: 440; kind: "page" }

        GlassSheet {
            x: 100
            y: 60
            width: 3 * 540 + 2 * 36 + 2 * 36
            height: 320
            frame: "primary"
            lit: "top"
            elevation: 2

            Repeater {
                model: [["Obsidian", "Logs/2026-11-22.md — project-kairos", false], ["Firefox", "Kairos / Collector lag — Grafana", true], ["Ghostty", "collector.rs — nvim", false]]

                delegate: Card {
                    id: card

                    required property var modelData
                    required property int index

                    x: 36 + index * (540 + 36)
                    y: 36
                    width: 540
                    height: 248
                    selected: modelData[2]

                    Rectangle {
                        x: 20
                        y: 20
                        width: parent.width - 40
                        height: 130
                        color: Theme.bg
                        border.width: 1
                        border.color: card.selected ? Theme.accentDim : Theme.edge

                        Rectangle { x: 0; y: 0; width: parent.width; height: 22; color: Theme.bgAlt }
                        Rectangle { x: 24; y: 40; width: 120; height: 6; color: Theme.accent; opacity: 0.8 }
                        Rectangle { x: 24; y: 58; width: 260; height: 6; color: Theme.fg2; opacity: 0.5 }
                        Rectangle { x: 24; y: 76; width: 200; height: 6; color: Theme.fg2; opacity: 0.5 }
                        Rectangle { x: 24; y: 94; width: 300; height: 6; color: Theme.fg2; opacity: 0.5 }
                    }

                    RoleText {
                        x: 20
                        y: 170
                        role: "label"
                        font.letterSpacing: 12 * 0.3
                        text: card.modelData[0]
                        color: card.selected ? Theme.accT : Theme.fg2
                    }

                    RoleText {
                        x: 20
                        y: 196
                        role: "subtitle"
                        text: card.modelData[1]
                        color: card.selected ? Theme.fg : Theme.fg2
                    }
                }
            }
        }
    }

    // ---- 06 sheets: bar, drop-down, panel, popups ------------------------------------
    Rule { x: 60; y: 1146; width: 2200; num: "06"; title: "Sheets: the bar and its drop-down as one polygon, panel, popups" }

    Item {
        id: sheets

        x: 60
        y: 1186
        width: 2200
        height: 330
        clip: true

        readonly property var barShape: Deco.barOutline(2200, [{ kind: "crown" }, { kind: "drop", x0: 1760, x1: 2160, bottom: 204 }])

        FauxWindow { x: 0; y: 44; width: 1090; height: 286; active: true }
        FauxWindow { x: 1110; y: 44; width: 1090; height: 286; kind: "page" }

        // the bar: ONE polygon (crown and drop-down included), elevation 1; lines drawn per group of sides
        GlassSheet {
            id: barSheet

            width: 2200
            height: 205
            elevation: 1
            frame: "none"
            points: sheets.barShape.points
            sides: sheets.barShape.sides

            CutShape {
                width: 2200; height: 205
                points: sheets.barShape.points; sides: sheets.barShape.sides
                attached: "top left right crown drop"
                frame: "secondary"; lineColor: Theme.rimQ
            }

            CutShape {
                width: 2200; height: 205
                points: sheets.barShape.points; sides: sheets.barShape.sides
                attached: "top left right bar drop"
                frame: "secondary"; lineColor: Theme.accentDim
            }

            CutShape {
                width: 2200; height: 205
                points: sheets.barShape.points; sides: sheets.barShape.sides
                attached: "top left right bar crown"
                frame: "secondary"; lineColor: Theme.lit
                fadeFrom: "top"; fadeStart: 50; fadeLength: 40; fadeAlpha: 0.8
            }

            Inlay { x: 560; y: 0; width: 296; direction: "right" }
            Inlay { x: 1344; y: 0; width: 360; direction: "left" }

            RoleText { x: 1100 - 24 - implicitWidth; y: 1; role: "display"; text: "21:42" }
            RoleText { x: 1100 + 24; y: 14; role: "heading"; text: "Sun 22 Nov"; color: Theme.accT }
            Sunburst { x: 1092; y: 60; width: 16; height: 1; rays: false; arc: false; discRadius: 8 }

            RoleText { x: 1760 + 26; y: 58; role: "label"; text: "Output"; color: Theme.fg2 }
            Rectangle { x: 1760 + 100; y: 64; width: 274; height: 1; color: Theme.edge }
            RoleText { x: 1760 + 34; y: 92; role: "value"; text: "Built-in Audio Analog Stereo"; color: Theme.fg }
            RoleText { x: 1760 + 34; y: 118; role: "note"; text: "Headphones"; color: Theme.mutedT }
            Slider { x: 1760 + 26; y: 152; width: 348; value: 0.34 }
        }

        // a panel: primary pair, lit on the right
        GlassSheet {
            x: 12
            y: 70
            width: 420
            height: 240
            frame: "primary"
            lit: "right"
            elevation: 2

            RoleText { x: 26; y: 18; role: "tab"; text: "executive-assistant"; color: Theme.accT }
            RoleText { x: 250; y: 18; role: "tab"; text: "today"; color: Theme.fg2 }
            Rectangle { x: 24; y: 46; width: parent.width - 48; height: 1; color: Theme.edge }
            DiamondMark { x: 26 + 70; y: 50; size: 7 }
            RoleText { x: 26; y: 74; width: 360; role: "body"; wrapMode: Text.WordWrap; text: "Three items are still open: the collector upgrade, the Btrfs snapshot review."; color: Theme.fg }
        }

        // popups: secondary lit left; critical with the urgent pair
        GlassSheet {
            x: 1240
            y: 70
            width: 440
            height: 84
            elevation: 3
            lit: "left"

            RoleText { x: 26; y: 18; role: "label"; text: "Btrfs Watch"; color: Theme.accT }
            RoleText { x: 26; y: 40; role: "title"; text: "Snapshot 142 created"; color: Theme.fg }
        }

        GlassSheet {
            x: 1240
            y: 70 + 84 + 26
            width: 440
            height: 70
            elevation: 3
            frame: "primary"
            accentColor: Theme.urgent
            dimColor: Theme.alpha(Theme.urgent, 0.55)
            lit: "left"
            tint: Theme.glassCritical

            RoleText { x: 26; y: 14; role: "label"; text: "Proton Bridge"; color: Theme.urgT }
            RoleText { x: 26; y: 34; role: "title"; text: "Credentials unavailable"; color: Theme.fg }
        }
    }

    // ---- 07 ornament -----------------------------------------------------------------
    Rule { x: 2340; y: 636; width: 1040; num: "07"; title: "Ornament: the five places" }

    Column {
        x: 2340
        y: 680
        spacing: 18

        Item {
            width: 700
            height: 44
            Inlay { width: 700; direction: "right" }
        }
        Item {
            width: 700
            height: 44
            Inlay { width: 700; direction: "left" }
        }
    }

    Caption { x: 3060; y: 690; text: "inlay · right"; }
    Caption { x: 3060; y: 734; text: "inlay · left"; }

    Row {
        x: 2340
        y: 790
        spacing: 36

        Column {
            spacing: 10
            DiamondMark { kind: "solid" }
            Caption { text: "solid" }
        }
        Column {
            spacing: 10
            DiamondMark { kind: "hollow"; color: Theme.accentDim }
            Caption { text: "hollow" }
        }
        Column {
            spacing: 10
            DiamondMark { kind: "rising" }
            Caption { text: "rising" }
        }
        Column {
            spacing: 10
            Row {
                spacing: 16
                Icon { name: "memory" }
                Icon { glyph: "\uf2db" }
                Icon { glyph: "\uf06e"; color: Theme.urgT }
                Icon { glyph: "\uf131"; color: Theme.mutedT }
                Icon { glyph: "\uf07b"; color: Theme.accentDim }
            }
            Caption { text: "icons: drawn memory, glyphs" }
        }
    }

    Item {
        x: 2340
        y: 880
        width: 356
        height: 130

        Sunburst { width: 356; height: 120 }
        Caption { y: 124; text: "sunburst · calendar" }
    }

    Item {
        x: 2740
        y: 880
        width: 340
        height: 130

        Sunburst { y: 8; x: 0; width: 340; height: 100; discRadius: 12; innerRadius: 18; rayLength: 170; shortRayLength: 120; arcRadius: 19 }
        Caption { y: 124; text: "sunburst · crown hover" }
    }

    Item {
        x: 3140
        y: 840
        Skyscraper { drawScale: 0.5 }
        Caption { y: 270; text: "skyscraper" }
    }

    // ---- 08 type -------------------------------------------------------------------------
    Rule { x: 2340; y: 1146; width: 1040; num: "08"; title: "Type roles" }

    Column {
        x: 2340
        y: 1186
        spacing: 8

        Repeater {
            model: [
                ["display", "21:42"], ["numeral", "2026"], ["heading", "Settings"], ["tab", "executive-assistant"], ["buttonLarge", "Apply"], ["button", "Cancel"],
                ["label", "Model"], ["caption", "Slider · 34%"], ["title", "Snapshot 142 created"], ["subtitle", "Kairos / Collector lag"], ["body", "Three items are still open today."],
                ["value", "31.2G   34%"], ["note", "Hover lifts the fill, pressed sinks it."], ["code", "~/wikis/project-kairos  collector.rs"], ["icon", "\uf2db \uf06e \uf131 \uf07b"]
            ]

            delegate: Row {
                required property var modelData

                spacing: 20

                Caption {
                    width: 100
                    anchors.verticalCenter: parent.verticalCenter
                    text: parent.modelData[0]
                }

                RoleText {
                    anchors.verticalCenter: parent.verticalCenter
                    role: parent.modelData[0]
                    text: parent.modelData[1]
                    color: Theme.fg
                }
            }
        }
    }
}
