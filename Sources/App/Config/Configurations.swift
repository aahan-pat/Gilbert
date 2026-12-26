import AppKit
import Assistant
import Overlay
import Prompt
import Settings

extension Settings {
    /// The values in the Config folder, used until something is changed in the menu.
    @MainActor static var fromConfig: Settings {
        var settings = Settings()
        settings.imageScale = ImageSettings.imageScale
        settings.isPixelArt = ImageSettings.isPixelArt
        settings.distanceRight = ImageSettings.distanceRight
        settings.distanceBelow = ImageSettings.distanceBelow
        settings.chaseSpeed = ImageSettings.chaseSpeed
        settings.steadiness = ImageSettings.wobbleControl

        settings.font = TextSettings.fontName
        settings.fontSize = TextSettings.fontSize
        settings.lineHeight = TextSettings.lineHeight
        settings.textWidth = TextSettings.textWidth
        settings.maxLines = TextSettings.maxLines
        settings.followsCursor = TextSettings.followsCursor
        settings.dimmedOpacity = TextSettings.dimmedOpacity
        settings.glowStrength = TextSettings.glowStrength
        settings.textColor = TextSettings.textColor.hex
        settings.accentColor = TextSettings.accentColor.hex
        settings.commandColor = TextSettings.commandColor.hex

        settings.shortcut = TextSettings.shortcut
        settings.catKey = TextSettings.catKey
        settings.sendKey = TextSettings.sendKey
        settings.closeKey = TextSettings.closeKey
        settings.newKey = TextSettings.newKey
        settings.settingsKey = TextSettings.settingsKey
        settings.questionMarker = TextSettings.questionMarker
        settings.answerMarker = TextSettings.answerMarker
        settings.highlightMarker = TextSettings.highlightMarker
        settings.waitingWords = TextSettings.waitingWords.joined(separator: ", ")
        settings.showsUsage = AssistantSettings.showsUsage
        settings.usesHighlightedText = AssistantSettings.usesHighlightedText
        settings.highlightLimit = AssistantSettings.highlightLimit
        settings.errorMessage = AssistantSettings.errorMessage

        settings.model = AssistantSettings.model
        settings.effort = AssistantSettings.effort
        settings.quietMinutes = AssistantSettings.quietMinutes
        settings.instructions = AssistantSettings.instructions
        settings.seesSessions = AssistantSettings.seesSessions
        return settings
    }

    @MainActor func overlay(image: NSImage?) -> CursorOverlay.Configuration {
        var configuration = CursorOverlay.Configuration()
        configuration.isHidden = !showsImage
        configuration.offset = CGSize(width: distanceRight, height: distanceBelow)
        configuration.stiffness = chaseSpeed
        configuration.damping = steadiness
        configuration.scale = imageScale
        if let image {
            configuration.image = image
            configuration.size = ImageSettings.imageSize
            configuration.isPixelArt = isPixelArt
        }
        return configuration
    }

    @MainActor var promptBox: PromptBox.Configuration {
        var configuration = PromptBox.Configuration()
        configuration.fontName = font.isEmpty ? nil : font
        configuration.fontSize = fontSize
        configuration.lineHeight = lineHeight
        configuration.textWidth = textWidth
        configuration.maxLines = maxLines
        configuration.textColor = NSColor(hex: textColor) ?? .white
        configuration.accentColor = NSColor(hex: accentColor) ?? .systemPink
        configuration.commandColor = NSColor(hex: commandColor) ?? .systemBlue
        configuration.warningColor = TextSettings.warningColor
        // A key that can't be read keeps its usual one, so nothing stops working.
        configuration.keys.send = Shortcut(sendKey) ?? configuration.keys.send
        configuration.keys.close = Shortcut(closeKey) ?? configuration.keys.close
        configuration.keys.newConversation = Shortcut(newKey)
        configuration.keys.settings = Shortcut(settingsKey)
        configuration.dimmedOpacity = dimmedOpacity
        configuration.glowStrength = glowStrength
        configuration.questionMarker = questionMarker
        configuration.answerMarker = answerMarker
        configuration.attachmentMarker = highlightMarker
        configuration.waitingMarkers = TextSettings.waitingMarkers
        let words = waitingWords.split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        if !words.isEmpty { configuration.waitingWords = words }
        return configuration
    }

    var claude: ClaudeCode.Configuration {
        var configuration = ClaudeCode.Configuration()
        configuration.locations = AssistantSettings.claudeLocations
        configuration.model = model
        configuration.effort = effort
        configuration.instructions = instructions
        configuration.idleTime = .seconds(quietMinutes * 60)
        return configuration
    }
}
