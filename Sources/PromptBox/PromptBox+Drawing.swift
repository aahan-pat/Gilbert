import AppKit

/// How the text looks: colors, markers and the lines above the typing line.
extension PromptBox {
    func applyConfiguration() {
        style = TextStyle(configuration)
        let width = configuration.textWidth
        transcript.view.wrapWidth = width
        attachmentView.wrapWidth = width
        usageView.wrapWidth = width
        status.view.wrapWidth = width
        marker.wrapWidth = style.indent
        textView.wrapWidth = width - style.indent
        textView.defaultParagraphStyle = style.paragraph
        caret.setFrameSize(NSSize(width: caret.frame.width, height: style.caretHeight))
        transcript.use(style: style)
        status.use(style: style, words: configuration.waitingWords)
        applyColors()
        textView.textStorage?.setAttributes(
            style.attributes, range: NSRange(location: 0, length: textView.string.utf16.count))
        colorTyping()
        updateLayout()
        scrollToEnd()
    }

    /// Shows a command in its own color, so it's clear it won't be sent as a question.
    func colorTyping() {
        let color = Command(textView.string) == nil ? style.color : configuration.commandColor
        textView.textStorage?.addAttribute(
            .foregroundColor, value: color,
            range: NSRange(location: 0, length: textView.string.utf16.count))
        // Otherwise the next letter would copy the color of the one before it.
        textView.typingAttributes = style.attributes
    }

    func applyColors() {
        let attributes = style.attributes
        textView.typingAttributes = attributes
        var dimmed = attributes
        dimmed[.foregroundColor] = style.dimmed
        marker.show(NSAttributedString(string: configuration.questionMarker, attributes: dimmed))
        drawAttachment()
        drawUsage()
        caret.color = style.color
        scrollView.scrollerKnobStyle = style.color.isBright ? .light : .dark
    }

    func updateAttachment() {
        drawAttachment()
        updateLayout()
        scrollToEnd()
    }

    private func drawAttachment() {
        var attributes = style.attributes
        attributes[.foregroundColor] =
            attachment == nil ? style.accent : style.dimmed
        attributes[.paragraphStyle] = style.markedParagraph
        let line = attachmentText.map {
            configuration.attachmentMarker + "\t" + style.drawable($0)
        }
        attachmentView.show(NSAttributedString(string: line ?? "", attributes: attributes))
    }

    func drawUsage() {
        var attributes = style.attributes
        attributes[.paragraphStyle] = style.indentedParagraph
        attributes[.foregroundColor] =
            switch usage?.tone {
            case .warning: configuration.warningColor
            case .faded: style.dimmed
            case .normal, nil: style.color
            }
        usageView.show(
            NSAttributedString(string: style.drawable(usage?.text ?? ""), attributes: attributes))
    }
}
