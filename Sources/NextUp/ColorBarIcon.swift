import AppKit
import NextUpCore

enum ColorBarIcon {
    /// Renders a crisp Retina vertical rounded pill in the given calendar color.
    static func makeBar(color: CalendarRGBAColor, width: CGFloat = 6, height: CGFloat = 13) -> NSImage {
        let size = NSSize(width: width, height: height)
        let image = NSImage(size: size, flipped: false) { _ in
            let barWidth: CGFloat = 3
            let x = floor((width - barWidth) / 2)
            let rect = NSRect(x: x, y: 0, width: barWidth, height: height)
            let path = NSBezierPath(roundedRect: rect, xRadius: barWidth / 2, yRadius: barWidth / 2)
            NSColor(
                srgbRed: color.red,
                green: color.green,
                blue: color.blue,
                alpha: max(0.85, color.alpha)
            ).setFill()
            path.fill()
            return true
        }
        image.isTemplate = false
        return image
    }

    /// Renders a thicker template vertical rounded pill that adapts to the menu bar text color.
    static func makeMenuBarPill(width: CGFloat = 8, height: CGFloat = 13) -> NSImage {
        let size = NSSize(width: width, height: height)
        let image = NSImage(size: size, flipped: false) { _ in
            let barWidth: CGFloat = 4
            let x = floor((width - barWidth) / 2)
            let rect = NSRect(x: x, y: 0, width: barWidth, height: height)
            let path = NSBezierPath(roundedRect: rect, xRadius: barWidth / 2, yRadius: barWidth / 2)
            NSColor.black.setFill()
            path.fill()
            return true
        }
        image.isTemplate = true
        return image
    }

    /// Monochrome SF Symbol calendar icon used when no timed events remain today.
    static func fallbackCalendarIcon() -> NSImage? {
        guard let image = NSImage(systemSymbolName: "calendar", accessibilityDescription: "NextUp") else {
            return nil
        }
        let config = NSImage.SymbolConfiguration(pointSize: 13.5, weight: .regular)
        let configured = image.withSymbolConfiguration(config) ?? image
        configured.isTemplate = true
        return configured
    }
}
