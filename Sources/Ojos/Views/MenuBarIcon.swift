import AppKit

extension NSImage {
    @MainActor static let ojosMenuBar: NSImage = {
        let image = NSImage(size: NSSize(width: 20, height: 16), flipped: true) { bounds in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            let back = CGRect(x: 0.5, y: 0.5, width: 13.5, height: 10)
            let front = CGRect(x: 6, y: 5.5, width: 13.5, height: 10)
            func tile(_ rect: CGRect, inset: CGFloat = 0) -> CGPath {
                CGPath(roundedRect: rect.insetBy(dx: inset, dy: inset), cornerWidth: 2.25 - inset,
                       cornerHeight: 2.25 - inset, transform: nil)
            }
            context.setFillColor(NSColor.black.cgColor)
            context.saveGState()
            context.addRect(bounds)
            context.addPath(tile(front, inset: -1.5))
            context.clip(using: .evenOdd)
            context.addPath(tile(back))
            context.fillPath()
            context.restoreGState()
            context.addPath(tile(front))
            context.fillPath()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Ojos"
        return image
    }()
}
