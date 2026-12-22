import QtQuick
import QtQuick.Shapes
import qs.services

// Leave the top edge open. The two curves meet the bar horizontally.
Shape {
    id: surface
    // Continue the taskbar gradient in screen coordinates across the join.
    component JoinedGradient: LinearGradient {
        required property real start
        required property real span
        x1: start
        x2: start + span
        y1: 0
        y2: 0
        GradientStop { position: 0; color: Theme.edge.color }
        GradientStop { position: 0.24; color: Theme.middle.color }
        GradientStop { position: 0.5; color: Theme.center.color }
        GradientStop { position: 0.76; color: Theme.middle.color }
        GradientStop { position: 1; color: Theme.edge.color }
    }
    required property real flare
    required property real gradientStart
    required property real barWidth
    readonly property real corner: Math.min(Prefs.data.radius, height / 2)
    readonly property real leftEdge: flare + 0.5
    readonly property real rightEdge: width - leftEdge
    visible: height > 1
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
        strokeWidth: 1
        strokeColor: Theme.divider
        fillGradient: JoinedGradient {
            start: surface.gradientStart
            span: surface.barWidth
        }
        startX: 0; startY: 0.5
        PathQuad { controlX: surface.leftEdge; controlY: 0.5; x: surface.leftEdge; y: surface.flare }
        PathLine { x: surface.leftEdge; y: surface.height - surface.corner }
        PathQuad { controlX: surface.leftEdge; controlY: surface.height - 0.5; x: surface.leftEdge + surface.corner; y: surface.height - 0.5 }
        PathLine { x: surface.rightEdge - surface.corner; y: surface.height - 0.5 }
        PathQuad { controlX: surface.rightEdge; controlY: surface.height - 0.5; x: surface.rightEdge; y: surface.height - surface.corner }
        PathLine { x: surface.rightEdge; y: surface.flare }
        PathQuad { controlX: surface.rightEdge; controlY: 0.5; x: surface.width; y: 0.5 }
    }
}
