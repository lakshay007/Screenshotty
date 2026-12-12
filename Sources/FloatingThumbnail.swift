import AppKit

/// macOS's own floating thumbnail (⌘⇧5 → Options → Show Floating Thumbnail). While it's on, macOS holds each
/// screenshot back for about 5 seconds before saving the file, and its preview sits in the corner the card uses.
enum FloatingThumbnail {
    private static let domain = "com.apple.screencapture" as CFString
    private static let key = "show-thumbnail" as CFString
    private static let askedKey = "didAskAboutFloatingThumbnail"

    /// macOS shows the thumbnail unless the setting says otherwise.
    static var isOn: Bool {
        CFPreferencesAppSynchronize(domain)
        return (CFPreferencesCopyAppValue(key, domain) as? NSNumber)?.boolValue ?? true
    }

    /// Writes the same setting as the checkbox in the Screenshot app's Options menu.
    static func turnOff() {
        CFPreferencesSetAppValue(key, kCFBooleanFalse, domain)
        CFPreferencesAppSynchronize(domain)
        log.info("turned off the floating thumbnail")
    }

    /// Asks once, the first time the app runs with the thumbnail on. After that the menu offers it instead.
    static func askToTurnOffOnce() {
        guard isOn, !UserDefaults.standard.bool(forKey: askedKey) else { return }
        UserDefaults.standard.set(true, forKey: askedKey)

        let alert = NSAlert()
        alert.messageText = "Turn off macOS’s floating thumbnail?"
        alert.informativeText = """
            While it’s on, macOS waits about 5 seconds before saving each screenshot, so Screenshotty \
            can’t copy or name it until then, and two previews show up in the corner.

            You can turn it back on any time in the Screenshot app (⌘⇧5) under Options.
            """
        alert.addButton(withTitle: "Turn Off")
        alert.addButton(withTitle: "Keep It On")
        NSApp.activate(ignoringOtherApps: true)
        if alert.runModal() == .alertFirstButtonReturn { turnOff() }
    }
}
