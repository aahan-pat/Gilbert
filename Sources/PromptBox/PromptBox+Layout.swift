import AppKit

/// Where the textbox goes on screen, and where each piece goes inside it.
extension PromptBox {
    // MARK: - Position

    func place(textStart: NSPoint, within area: NSRect) {
        self.area = area
        origin = origin(textStart: textStart, within: area)
        updateLayout()
        scrollToEnd()
    }

    /// Only repositions the window, unless the room above it changed enough to show
    /// more or fewer lines.
    func move(textStart: NSPoint, within area: NSRect) {
        let newOrigin = origin(textStart: textStart, within: area)
        guard newOrigin != origin || area != self.area else { return }
        // Someone reading earlier lines keeps their place; someone typing stays at the end.
        let wasAtEnd = isAtEnd
        origin = newOrigin
        self.area = area
        guard windowFrame().size != panel.frame.size else {
            panel.setFrameOrigin(newOrigin)
            return
        }
        resize()
        if wasAtEnd { scrollToEnd() }
    }

    /// The window corner that puts the first letter's baseline at `textStart`, moved if
    /// needed to keep the text on screen with room for a few lines.
    func origin(textStart: NSPoint, within area: NSRect) -> NSPoint {
        let roomForLines = configuration.lineHeight * 3 + Self.inset * 2
        // Rounded to half points, a Retina pixel, like the image, so the two don't jitter.
        let x = ((textStart.x - Self.inset) * 2).rounded() / 2
        let y = ((textStart.y - Self.inset + style.font.descender.rounded()) * 2).rounded() / 2
        return NSPoint(
            x: max(area.minX, min(x, area.maxX - width)),
            y: max(area.minY, min(y, area.maxY - roomForLines)))
    }

    /// The usable part of the screen at, or closest to, a point.
    static func visibleArea(around point: NSPoint) -> NSRect? {
        func distance(_ frame: NSRect) -> Double {
            let x = max(frame.minX - point.x, 0, point.x - frame.maxX)
            let y = max(frame.minY - point.y, 0, point.y - frame.maxY)
            return x * x + y * y
        }
        return NSScreen.screens.min { distance($0.frame) < distance($1.frame) }?.visibleFrame
    }

    // MARK: - Layout

    func updateLayout() {
        resize()
        updateCaret()
        updateScrollCatcher()
    }

    /// Height of everything, including what is scrolled out of view.
    private var documentHeight: Double {
        let typing = isAnswering ? 0 : textView.textHeight
        return typingTop + max(configuration.lineHeight, typing) + Self.inset * 2
    }

    private var transcriptHeight: Double { transcript.isEmpty ? 0 : transcript.view.textHeight }

    /// Where the line being typed starts.
    private var typingTop: Double {
        attachmentTop + (attachmentText == nil ? 0 : attachmentView.textHeight)
    }

    private var attachmentTop: Double {
        transcriptHeight + (usage == nil || isAnswering ? 0 : usageView.textHeight)
    }

    /// Grows upward from the origin until the line limit, then stops and scrolls.
    private func windowFrame() -> NSRect {
        func height(lines: Int) -> Double {
            Double(lines) * configuration.lineHeight + Self.inset * 2
        }
        // Capped first: before the first placement the area is too large for a whole number.
        let room = Int(
            min(
                (area.maxY - origin.y - Self.inset * 2) / configuration.lineHeight,
                Double(configuration.maxLines)))
        var y = origin.y
        var limit = height(lines: max(1, min(configuration.maxLines, room)))
        if hasConversation, !isFollowing, documentHeight > limit {
            // Near the top of the screen, make room for an answer by growing down as well.
            // Text that follows the cursor can't, as it would cover the cursor.
            limit = height(lines: max(1, configuration.maxLines))
            y = max(area.minY, min(y, area.maxY - min(documentHeight, limit)))
        }
        return NSRect(x: origin.x, y: y, width: width, height: min(documentHeight, limit))
    }

    func resize() {
        let frame = windowFrame()
        let visible = NSRect(origin: .zero, size: frame.size)
        panel.setFrame(frame, display: true)
        scrollView.frame = visible

        let line = configuration.lineHeight + Self.inset * 2
        let bottom = typingTop
        let textWidth = configuration.textWidth + Self.inset * 2
        document.frame = NSRect(x: 0, y: 0, width: width, height: documentHeight)
        // Frames overlap by the inset, which only holds glow, so lines stay evenly spaced.
        transcript.view.frame = NSRect(
            x: 0, y: 0, width: textWidth, height: transcriptHeight + Self.inset * 2)
        attachmentView.frame = NSRect(
            x: 0, y: attachmentTop, width: textWidth,
            height: bottom - attachmentTop + Self.inset * 2)
        usageView.frame = NSRect(
            x: 0, y: transcriptHeight, width: textWidth,
            height: attachmentTop - transcriptHeight + Self.inset * 2)
        usageView.isHidden = usage == nil || isAnswering
        attachmentView.isHidden = attachmentText == nil
        marker.frame = NSRect(
            x: 0, y: bottom, width: style.indent + Self.inset * 2, height: line)
        textView.frame = NSRect(
            x: style.indent, y: bottom, width: textWidth - style.indent,
            height: documentHeight - bottom)
        status.view.frame = NSRect(x: 0, y: bottom, width: textWidth, height: line)
        transcript.view.isHidden = transcript.isEmpty
        marker.isHidden = isAnswering
        textView.isHidden = isAnswering
        fadeEdges()
    }
}
