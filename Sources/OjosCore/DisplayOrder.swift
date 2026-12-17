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

    func arranged(_ order: DisplayOrder) throws -> Setup {
        guard Set(order.ids) == id, order.ids.count == displays.count,
              let main = displays.first(where: \.main), let anchor = main.origin,
              let index = order.ids.firstIndex(of: main.id) else {
            throw OjosError("The display arrangement changed. Try again.")
        }
        var result = self
        let offsets = order.ids.compactMap { self[$0] }.map { order.vertical ? $0.mode.height : $0.mode.width }
        guard offsets.allSatisfy({ $0 > 0 && $0 <= Int32.max }) else { throw OjosError("Invalid display size.") }
        var offset = -offsets.prefix(index).reduce(0, +)
        for (id, size) in zip(order.ids, offsets) {
            guard let i = displays.firstIndex(where: { $0.id == id }), let old = displays[i].origin,
                  let x = Int32(exactly: order.vertical ? Int(old.x) - Int(anchor.x) : offset),
                  let y = Int32(exactly: order.vertical ? offset : Int(old.y) - Int(anchor.y)) else {
                throw OjosError("This display arrangement can’t be moved.")
            }
            result.displays[i].origin = DisplayOrigin(x: x, y: y)
            offset += size
        }
        guard result.order == order else {
            throw OjosError("These displays wouldn’t touch. Adjust their alignment in System Settings first.")
        }
        return result
    }

    package func orderDiffers(from live: Setup) -> Bool {
        guard let order, let current = live.order else { return false }
        return order != current
    }

    func sameGeometry(as other: Setup) -> Bool {
        id == other.id && displays.allSatisfy { screen in
            guard let next = other[screen.id] else { return false }
            return screen.main == next.main && screen.origin == next.origin
        }
    }

    func applying(_ modes: [Display], order: DisplayOrder?, alignment: Setup? = nil) throws -> [Display] {
        guard let order else {
            return modes.map { screen in
                var target = screen
                target.origin = nil
                return target
            }
        }
        var target = self
        for i in target.displays.indices {
            let id = target.displays[i].id
            if let change = modes.first(where: { $0.id == id }) { target.displays[i].mode = change.mode }
            if let alignment { target.displays[i].origin = alignment[id]?.origin }
        }
        return try target.arranged(order).displays
    }

    mutating func clearOrigins() {
        for index in displays.indices { displays[index].origin = nil }
    }
}
