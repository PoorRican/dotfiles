import QtQuick
import qs
import qs.deco

// The heading of a settings section: its title in tracked capitals (role `heading`)
// and a hairline that fades out to the right. SettingsSection puts one on top of
// its rows; the title is the section's `title`.
Item {
    id: root

    property alias text: title.text

    implicitWidth: 440
    implicitHeight: 44
    width: parent ? parent.width : implicitWidth

    RoleText {
        id: title

        x: 16
        y: 14
        role: "heading"
        color: Theme.fg
    }

    Rectangle {
        x: title.x + title.width + 14
        y: 21
        width: Math.max(0, root.width - x - 12)
        height: 1
        gradient: Gradient {
            orientation: Gradient.Horizontal

            GradientStop { position: 0; color: Theme.edge }
            GradientStop { position: 1; color: Theme.alpha(Theme.edge, 0) }
        }
    }
}
