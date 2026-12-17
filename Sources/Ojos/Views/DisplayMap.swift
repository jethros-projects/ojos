import OjosCore
import SwiftUI

struct DisplayMap: View {
    let setup: Setup
    let live: Setup?
    let palette: SetupPalette
    let move: (Display.ID, Int, Setup) -> Void
    let align: (Display.ID, Int, Setup) -> Void
    @GestureState private var drag: (id: Display.ID, offset: CGSize)?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var source: Setup { live ?? setup }
    private var order: DisplayOrder? { source.order }
    private var caption: String { live == nil ? "As saved" : "Right now" }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(caption).fontWeight(.bold)
                Spacer()
                if live?.order != nil { Text("Drag displays to reorder or align") }
            }
            .foregroundStyle(.secondary)
            GeometryReader { bounds in
                let layout = MapLayout(setup: source, size: bounds.size)
                let destination = drag.flatMap { layout.destination(for: $0.id, offset: $0.offset) }
                let preview = drag.flatMap { layout.alignment(for: $0.id, offset: $0.offset, in: source) }
                ForEach(layout.tiles) { tile in
                    let active = drag?.id == tile.id
                    tileView(tile, layout: layout)
                        .opacity(!active && destination == tile.index ? 0.55 : 1)
                        .scaleEffect(active && preview == nil && !reduceMotion ? 1.04 : 1)
                        .position(x: tile.frame.midX, y: tile.frame.midY)
                        .offset(active ? preview?.offset ?? drag?.offset ?? .zero : .zero)
                        .zIndex(active ? 1 : 0)
                }
                .animation(reduceMotion ? nil : .snappy, value: order)
            }
            .frame(height: order?.vertical == true ? 208 : 114)
        }
        .font(.caption)
        .padding(.vertical, 10)
    }

    @ViewBuilder
    private func tileView(_ tile: MapLayout.Tile, layout: MapLayout) -> some View {
        let screen = tile.display
        let diagram = diagram(screen, width: tile.frame.width)
            .frame(width: tile.frame.width, height: tile.frame.height)
            .overlay(alignment: .top) {
                Text(screen.shortName).foregroundStyle(.secondary).lineLimit(1)
                    .offset(y: tile.frame.height + 6)
            }
            .contentShape(Rectangle())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(screen.shortName) at \(screen.mode.resolution)")
        if let live, let order = live.order {
            diagram
                .help(screen.main ? "Drag to reorder. The main display stays anchored." :
                    "Drag to reorder or align, or right-click to move this display.")
                .gesture(DragGesture(minimumDistance: 5, coordinateSpace: .global)
                    .updating($drag) { value, state, _ in state = (tile.id, value.translation) }
                    .onEnded { value in
                        if let index = layout.destination(for: tile.id, offset: value.translation) {
                            move(tile.id, index, live)
                        } else if let preview = layout.alignment(for: tile.id, offset: value.translation, in: live) {
                            align(tile.id, preview.position, live)
                        }
                    })
                .contextMenu {
                    Button(order.vertical ? "Move Up" : "Move Left") { move(tile.id, tile.index - 1, live) }
                        .disabled(tile.index == 0)
                    Button(order.vertical ? "Move Down" : "Move Right") { move(tile.id, tile.index + 1, live) }
                        .disabled(tile.index == order.ids.count - 1)
                    if !screen.main {
                        Divider()
                        alignmentActions(tile.id, live: live, vertical: order.vertical)
                    }
                }
                .accessibilityValue("Position \(tile.index + 1) of \(order.ids.count)")
                .accessibilityAdjustableAction { direction in
                    move(tile.id, tile.index + (direction == .increment ? 1 : -1), live)
                }
                .accessibilityActions { alignmentActions(tile.id, live: live, vertical: order.vertical) }
        } else {
            diagram
        }
    }

    @ViewBuilder
    private func alignmentActions(_ id: Display.ID, live: Setup, vertical: Bool) -> some View {
        if let axis = live.alignment(for: id) {
            Button(vertical ? "Move Left" : "Move Up") {
                align(id, max(axis.limits.lowerBound, axis.position - 25), live)
            }.disabled(axis.position == axis.limits.lowerBound)
            Button(vertical ? "Move Right" : "Move Down") {
                align(id, min(axis.limits.upperBound, axis.position + 25), live)
            }.disabled(axis.position == axis.limits.upperBound)
            Button(vertical ? "Align Left" : "Align Top") { align(id, axis.start, live) }
                .disabled(!axis.limits.contains(axis.start))
            Button(vertical ? "Center Horizontally" : "Center Vertically") { align(id, axis.center, live) }
                .disabled(!axis.limits.contains(axis.center))
            Button(vertical ? "Align Right" : "Align Bottom") { align(id, axis.end, live) }
                .disabled(!axis.limits.contains(axis.end))
        }
    }

    private func diagram(_ display: Display, width: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: 7)
        let changed = setup[display.id]?.mode.matches(display.mode) == false
        return ZStack {
            if live == nil {
                shape.strokeBorder(.secondary.opacity(0.5), style: StrokeStyle(lineWidth: 1.5, dash: [4]))
            } else {
                shape.fill(palette.display)
                    .overlay(shape.stroke(changed ? .orange : palette.bezel, lineWidth: 2.5))
                    .shadow(color: .black.opacity(0.2), radius: 7, y: 5)
            }
            Text(width < 64 ? "\(display.mode.width)" : display.mode.resolution)
                .bold().lineLimit(1).minimumScaleFactor(0.6)
                .foregroundStyle(live == nil ? Color.secondary : .white)
                .shadow(color: live == nil ? .clear : .black.opacity(0.35), radius: 1, y: 1)
        }
    }
}

private struct MapLayout {
    struct Tile: Identifiable {
        let display: Display
        let index: Int
        let frame: CGRect
        var id: Display.ID { display.id }
    }

    let tiles: [Tile]
    let vertical: Bool
    let scale: CGFloat

    init(setup: Setup, size: CGSize) {
        let order = setup.order
        let displays = order?.ids.compactMap { setup[$0] } ?? setup.displays
        let positioned = displays.allSatisfy { $0.frame != nil }
        let stacked = order?.vertical == true
        vertical = stacked
        var cursor = 0
        let frames = displays.map { screen in
            if positioned, let frame = screen.frame { return frame }
            defer { cursor += screen.mode.width }
            return CGRect(x: cursor, y: 0, width: screen.mode.width, height: screen.mode.height)
        }
        let bounds = frames.reduce(CGRect.null) { $0.union($1) }
        let gaps = CGFloat(max(0, frames.count - 1))
        let gap = min(stacked ? 30 : 14, (stacked ? size.height : size.width) / CGFloat(frames.count + 1))
        let dx = stacked || (positioned && order == nil) ? 0 : gap
        let dy = stacked ? gap : 0
        let scale = max(0, min((size.width * 0.9 - gaps * dx) / max(1, bounds.width),
                               (size.height - 22 - gaps * dy) / max(1, bounds.height)))
        self.scale = scale
        let left = (size.width - bounds.width * scale - gaps * dx) / 2
        let top = (size.height - 22 - bounds.height * scale - gaps * dy) / 2
        tiles = displays.enumerated().map { index, display in
            let frame = frames[index]
            let rect = CGRect(x: left + (frame.minX - bounds.minX) * scale + CGFloat(index) * dx,
                              y: top + (frame.minY - bounds.minY) * scale + CGFloat(index) * dy,
                              width: frame.width * scale, height: frame.height * scale)
            return Tile(display: display, index: index, frame: rect)
        }
    }

    func alignment(for id: Display.ID, offset: CGSize, in setup: Setup) -> (position: Int, offset: CGSize)? {
        let across = vertical ? offset.width : offset.height
        let along = vertical ? offset.height : offset.width
        guard abs(across) > abs(along), destination(for: id, offset: offset) == nil,
              let axis = setup.alignment(for: id) else { return nil }
        let position = axis.dragged(by: across, scale: scale)
        let delta = CGFloat(position - axis.position) * scale
        return (position, CGSize(width: vertical ? delta : 0, height: vertical ? 0 : delta))
    }

    func destination(for id: Display.ID, offset: CGSize) -> Int? {
        guard let source = tiles.first(where: { $0.id == id }) else { return nil }
        func center(_ tile: Tile) -> CGFloat { vertical ? tile.frame.midY : tile.frame.midX }
        let position = center(source) + (vertical ? offset.height : offset.width)
        let nearest = tiles.min { abs(center($0) - position) < abs(center($1) - position) }
        return nearest?.id == id ? nil : nearest?.index
    }
}
