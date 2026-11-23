pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import "geometry.mjs" as Geo
import qs

// The soft shadow of a sheet, drawn without any blur: twelve filled rings around
// the sheet's shape, each a little more transparent the further out, which add up
// to the gaussian falloff of a blurred copy (geometry.mjs: shadowLayers). Nothing
// is drawn inside the shape, and no pixel is more opaque than Theme.shadowAlphaMax
// (0.45), under the compositor's blur threshold (Theme.blurAlphaThreshold) and the
// glass tint (0.78).
//
// The item is the box of the sheet; the shadow reaches `reachLeft`... beyond it,
// so the window that holds the sheet needs that margin (GlassSheet reports it).
// Elevation 1 is the bar, 2 the panel, drop-downs and switcher, 3 popups
// (Theme.elevation). A sheet with explicit `points` gets a symmetric shadow.
Item {
    id: root

    property int elevation: 2
    property var cuts: ({ tl: Theme.cut, tr: Theme.cut, br: Theme.cut, bl: Theme.cut })
    property var points: null
    property color color: Theme.shadow

    readonly property var spec: Theme.elevation(root.elevation)
    readonly property var reach: root.points !== null ? Geo.shadowReach(root.spec.blur, 0, 0) : Geo.shadowReach(root.spec.blur, root.spec.dx, root.spec.dy)
    readonly property real reachLeft: root.reach.left
    readonly property real reachTop: root.reach.top
    readonly property real reachRight: root.reach.right
    readonly property real reachBottom: root.reach.bottom

    readonly property var built: root.points !== null
        ? Geo.outlineShadow(root.points, root.spec.blur, root.spec.opacity, 12, root.reachLeft, root.reachTop)
        : Geo.shadowLayers(Math.round(root.width), Math.round(root.height), root.cuts, root.spec.blur, root.spec.dx, root.spec.dy, root.spec.opacity, 12, root.reachLeft, root.reachTop)

    // The highest alpha of any shadow pixel.
    readonly property real peak: root.built.peak

    component Layer: Band {
        required property int k

        polygons: root.built.layers[k].polygons
        color: Theme.alpha(root.color, root.built.layers[k].alpha)
    }

    Shape {
        x: -root.reachLeft
        y: -root.reachTop
        width: root.width + root.reachLeft + root.reachRight
        height: root.height + root.reachTop + root.reachBottom
        preferredRendererType: Shape.CurveRenderer

        Layer { k: 0 }
        Layer { k: 1 }
        Layer { k: 2 }
        Layer { k: 3 }
        Layer { k: 4 }
        Layer { k: 5 }
        Layer { k: 6 }
        Layer { k: 7 }
        Layer { k: 8 }
        Layer { k: 9 }
        Layer { k: 10 }
        Layer { k: 11 }
    }
}
