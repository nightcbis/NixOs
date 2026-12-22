import QtQuick
import qs.services

Item {
    id: graph
    required property var samples
    required property var series
    required property real peak
    required property var formatTick
    height: 85
    readonly property real bottomY: height - 19
    readonly property real plotWidth: width - Math.max(38, labels.implicitWidth + 9)
    function yFor(value) { return bottomY - value * (bottomY - 7) / peak }

    // Render axes independently, even before the sampler has produced data.
    component AxisLabel: Text {
        color: Theme.secondary
        font.family: "Roboto"
        font.pixelSize: 11
    }
    Item {
        id: labels
        implicitWidth: Math.max(low.implicitWidth, mid.implicitWidth, high.implicitWidth)
        width: implicitWidth
        anchors.right: parent.right
        component Tick: AxisLabel {
            required property real value
            anchors.right: parent.right
            y: graph.yFor(value) - height / 2
            text: graph.formatTick(value)
        }
        Tick { id: low; value: 0 }
        Tick { id: mid; value: graph.peak / 2 }
        Tick { id: high; value: graph.peak }
    }
    Repeater {
        model: 3
        Rectangle {
            required property int index
            width: graph.plotWidth
            height: 1
            y: Math.round(graph.yFor(index * graph.peak / 2))
            color: "#35ffffff"
        }
    }
    AxisLabel { anchors.bottom: parent.bottom; text: "60 s ago" }
    AxisLabel { anchors.bottom: parent.bottom; x: graph.plotWidth - width; text: "Now" }

    Canvas {
        id: plot
        anchors.fill: parent
        visible: graph.samples.length > 0
        onVisibleChanged: if (visible) requestPaint()
        Connections {
            target: graph
            function onSamplesChanged() { plot.requestPaint() }
            function onSeriesChanged() { plot.requestPaint() }
            function onPlotWidthChanged() { plot.requestPaint() }
            function onPeakChanged() { plot.requestPaint() }
        }
        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            const samples = graph.samples
            if (!samples.length) return
            const last = samples[samples.length - 1]
            const x = t => graph.plotWidth - (last.time - t) * graph.plotWidth / 60000
            for (const line of graph.series) {
                ctx.beginPath()
                ctx.moveTo(x(samples[0].time), graph.yFor(samples[0][line.key]))
                for (const point of samples) ctx.lineTo(x(point.time), graph.yFor(point[line.key]))
                ctx.lineWidth = 2
                ctx.lineJoin = "round"
                ctx.strokeStyle = line.color
                ctx.stroke()
                ctx.lineTo(graph.plotWidth, graph.bottomY)
                ctx.lineTo(x(samples[0].time), graph.bottomY)
                ctx.closePath()
                ctx.fillStyle = line.color
                ctx.globalAlpha = 0.15
                ctx.fill()
                ctx.globalAlpha = 1
                ctx.beginPath()
                ctx.arc(graph.plotWidth, graph.yFor(last[line.key]), 3, 0, Math.PI * 2)
                ctx.fill()
            }
        }
    }
}
