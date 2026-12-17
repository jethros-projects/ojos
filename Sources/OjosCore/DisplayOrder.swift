import CoreGraphics

package struct DisplayOrigin: Codable, Equatable {
    package let x: Int32
    package let y: Int32

    package init(x: Int32, y: Int32) {
        self.x = x
        self.y = y
    }
}

extension Display {
    package var frame: CGRect? {
        guard let origin else { return nil }
        return CGRect(x: Int(origin.x), y: Int(origin.y), width: mode.width, height: mode.height)
    }
}

package struct DisplayOrder: Equatable {
    package let vertical: Bool
    package let ids: [Display.ID]

    package func moving(_ id: Display.ID, to index: Int) -> DisplayOrder? {
        guard let from = ids.firstIndex(of: id), ids.indices.contains(index), index != from else { return nil }
        var updated = ids
        updated.insert(updated.remove(at: from), at: index)
        return DisplayOrder(vertical: vertical, ids: updated)
    }
}

package struct DisplayAlignment {
    package let position: Int
    package let limits: ClosedRange<Int>
    package let start: Int
    package let center: Int
    package let end: Int

    package func dragged(by distance: CGFloat, scale: CGFloat) -> Int {
        guard scale > 0 else { return position }
        let proposed = CGFloat(position) + distance / scale
        let nearest = [start, center, end].filter(limits.contains).min {
            abs(CGFloat($0) - proposed) < abs(CGFloat($1) - proposed)
        }
        if let nearest, abs(CGFloat(nearest) - proposed) * scale <= 4 { return nearest }
        return min(max(Int(proposed.rounded()), limits.lowerBound), limits.upperBound)
    }
}

extension Setup {
    package var order: DisplayOrder? {
        let frames = displays.compactMap { display in display.frame.map { (id: display.id, frame: $0) } }
        guard frames.count > 1, frames.count == displays.count else { return nil }
        for vertical in [false, true] {
            let sorted = frames.sorted { vertical ? $0.frame.minY < $1.frame.minY : $0.frame.minX < $1.frame.minX }
            let joined = zip(sorted, sorted.dropFirst()).allSatisfy { a, b in
                let first = a.frame, second = b.frame
                if vertical {
                    return first.maxY == second.minY && first.minX < second.maxX && second.minX < first.maxX
                }
                return first.maxX == second.minX && first.minY < second.maxY && second.minY < first.maxY
            }
            if joined { return DisplayOrder(vertical: vertical, ids: sorted.map { $0.id }) }
        }
        return nil
    }

    package func alignment(for id: Display.ID) -> DisplayAlignment? {
        guard let order, let index = order.ids.firstIndex(of: id),
              let main = order.ids.firstIndex(where: { self[$0]?.main == true }), index != main,
              let frame = self[id]?.frame else { return nil }
        func span(_ rect: CGRect) -> Range<Int> {
            order.vertical ? Int(rect.minX)..<Int(rect.maxX) : Int(rect.minY)..<Int(rect.maxY)
        }
        let current = span(frame)
        let step = index < main ? 1 : -1
        guard let neighbour = self[order.ids[index + step]]?.frame else { return nil }
        let reference = span(neighbour)
        var lower = reference.lowerBound - current.count + 1
        var upper = reference.upperBound - 1
        if order.ids.indices.contains(index - step), let other = self[order.ids[index - step]]?.frame {
            lower = max(lower, span(other).lowerBound - current.count + 1)
            upper = min(upper, span(other).upperBound - 1)
        }
        let start = reference.lowerBound
        let end = reference.upperBound - current.count
        return DisplayAlignment(position: current.lowerBound, limits: lower...upper,
                                start: start, center: (start + end) / 2, end: end)
    }

    package func aligning(_ id: Display.ID, at position: Int) -> Setup? {
        guard let alignment = alignment(for: id), alignment.limits.contains(position),
              let value = Int32(exactly: position), value != alignment.position,
              let index = displays.firstIndex(where: { $0.id == id }),
              let origin = displays[index].origin else { return nil }
        var result = self
        result.displays[index].origin = order?.vertical == true
            ? DisplayOrigin(x: value, y: origin.y) : DisplayOrigin(x: origin.x, y: value)
        return result
    }

    func arranged(_ order: DisplayOrder, fittingSavedModes: Bool = false) throws -> Setup {
        guard Set(order.ids) == id, order.ids.count == displays.count,
              let main = displays.firstIndex(where: \.main), let anchor = displays[main].origin,
              let index = order.ids.firstIndex(of: displays[main].id) else {
            throw OjosError("The display arrangement changed. Try again.")
        }
        var result = self
        result.displays[main].origin = DisplayOrigin(x: 0, y: 0)
        for step in [-1, 1] {
            var previous = index
            while order.ids.indices.contains(previous + step) {
                let next = previous + step
                guard let neighbour = result[order.ids[previous]]?.frame,
                      let i = displays.firstIndex(where: { $0.id == order.ids[next] }),
                      let frame = displays[i].frame else {
                    throw OjosError("The display arrangement changed. Try again.")
                }
                let x: CGFloat, y: CGFloat
                if order.vertical {
                    x = aligned(frame.minX - CGFloat(anchor.x), size: frame.width, beside: neighbour.minX...neighbour.maxX)
                    y = step > 0 ? neighbour.maxY : neighbour.minY - frame.height
                } else {
                    x = step > 0 ? neighbour.maxX : neighbour.minX - frame.width
                    y = aligned(frame.minY - CGFloat(anchor.y), size: frame.height, beside: neighbour.minY...neighbour.maxY)
                }
                guard let x = Int32(exactly: x), let y = Int32(exactly: y) else {
                    throw OjosError("This display arrangement can’t be moved.")
                }
                result.displays[i].origin = DisplayOrigin(x: x, y: y)
                previous = next
            }
        }
        guard result.order == order else {
            throw OjosError("These displays wouldn’t touch. Adjust their alignment in System Settings first.")
        }
        return result

        func aligned(_ offset: CGFloat, size: CGFloat, beside edge: ClosedRange<CGFloat>) -> CGFloat {
            guard fittingSavedModes else { return offset }
            return min(max(offset, edge.lowerBound - size + 1), edge.upperBound - 1)
        }
    }

    package func arrangementDifference(from live: Setup) -> String? {
        guard let order, let current = live.order else { return nil }
        guard order == current else { return "The displays are in a different order." }
        guard let main = live.displays.first(where: \.main), let anchor = self[main.id]?.origin else { return nil }
        func offset(_ point: DisplayOrigin) -> Int { Int(order.vertical ? point.x : point.y) }
        for screen in live.displays {
            guard let saved = self[screen.id]?.origin, let actual = screen.origin else { continue }
            if abs(offset(saved) - offset(anchor) - offset(actual)) > 1 {
                return order.vertical ? "The horizontal alignment has changed." : "The vertical alignment has changed."
            }
        }
        return nil
    }

    func sameGeometry(as other: Setup) -> Bool {
        id == other.id && displays.allSatisfy { screen in
            guard let next = other[screen.id] else { return false }
            return screen.main == next.main && screen.origin == next.origin
        }
    }

    func withOrigins(from other: Setup) -> Setup {
        var result = self
        for i in displays.indices { result.displays[i].origin = other[displays[i].id]?.origin }
        return result
    }

    func applying(_ modes: [Display], order: DisplayOrder?, alignment: Setup? = nil) -> [Display] {
        if let order {
            var target = self
            for i in target.displays.indices {
                let id = target.displays[i].id
                if let change = modes.first(where: { $0.id == id }) { target.displays[i].mode = change.mode }
            }
            if let alignment, let arranged = try? target.withOrigins(from: alignment).arranged(order) {
                return arranged.displays
            }
            if let arranged = try? target.arranged(order) { return arranged.displays }
        }
        return modes.map { screen in
            var target = screen
            target.origin = nil
            return target
        }
    }

    mutating func clearOrigins() {
        for index in displays.indices { displays[index].origin = nil }
    }
}
