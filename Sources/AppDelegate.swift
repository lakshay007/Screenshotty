import AppKit
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem!
    private var watcher: ScreenshotWatcher!
    private let previewPanel = PreviewPanelController()

    private let folderItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let privacyItem = NSMenuItem(title: "Open Privacy Settings…",
                                         action: #selector(openPrivacySettings), keyEquivalent: "")
    private let loginItem = NSMenuItem(title: "Launch at Login",
                                       action: #selector(toggleLaunchAtLogin), keyEquivalent: "")
    private let namingItem = NSMenuItem(title: "Name Screenshots by Content",
                                        action: #selector(toggleNaming), keyEquivalent: "")
    private let namingStatusItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let thumbnailItem = NSMenuItem(title: "Turn Off macOS Floating Thumbnail",
                                           action: #selector(turnOffFloatingThumbnail), keyEquivalent: "")

    private static let namingKey = "nameScreenshots"
    private var namingEnabled: Bool {
        get { UserDefaults.standard.object(forKey: Self.namingKey) as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: Self.namingKey) }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        setUpStatusItem()
        watcher = ScreenshotWatcher { [weak self] screenshot in
            guard let self else { return }
            log.info("copied \(screenshot.url.lastPathComponent, privacy: .public)")
            screenshot.copyToClipboard()
            let naming = self.namingEnabled && ScreenshotNamer.unavailableReason == nil
            self.previewPanel.show(screenshot, naming: naming)
            if naming { self.name(screenshot) }
        }
        watcher.start()
        enableLaunchAtLoginOnFirstRun()
        // After launch finishes, so the menu bar icon is already there behind the question.
        DispatchQueue.main.async { FloatingThumbnail.askToTurnOffOnce() }
    }

    // MARK: Menu

    private func setUpStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = NSImage(systemSymbolName: "camera.viewfinder",
                                           accessibilityDescription: "Screenshotty")
        let menu = NSMenu()
        menu.delegate = self
        menu.addItem(folderItem)
        menu.addItem(privacyItem)
        menu.addItem(thumbnailItem)
        menu.addItem(.separator())
        menu.addItem(namingItem)
        menu.addItem(namingStatusItem)
        menu.addItem(loginItem)
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit Screenshotty", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        statusItem.menu = menu
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        // Pick up folder access that was granted in System Settings since the last attempt.
        if !watcher.isWatching { watcher.start() }

        let folder = (watcher.folder.path as NSString).abbreviatingWithTildeInPath
        folderItem.title = watcher.isWatching ? "Watching \(folder)" : "No access to \(folder)"
        privacyItem.isHidden = watcher.isWatching
        thumbnailItem.isHidden = !FloatingThumbnail.isOn
        loginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off

        let namingProblem = ScreenshotNamer.unavailableReason
        namingItem.isEnabled = namingProblem == nil
        namingItem.state = namingEnabled && namingProblem == nil ? .on : .off
        namingStatusItem.title = namingProblem ?? ""
        namingStatusItem.isHidden = namingProblem == nil
        namingStatusItem.indentationLevel = 1
    }

    // MARK: Naming

    @objc private func toggleNaming() {
        namingEnabled.toggle()
    }

    /// Renames the screenshot after what it shows, in the background. The clipboard and card don't wait for it.
    private func name(_ screenshot: Screenshot) {
        let originalName = screenshot.url.lastPathComponent
        Task { @MainActor [weak self] in
            let started = Date()
            let title = await ScreenshotNamer.suggestName(for: screenshot.image)
            guard let self else { return }
            // Deleted from the card while the name was being worked out.
            if let title, !screenshot.isTrashed,
               screenshot.rename(to: title, reserve: { self.watcher.ignore(fileName: $0) }) {
                let seconds = Date().timeIntervalSince(started)
                // The new name describes the screenshot's content, so keep it out of shared logs.
                log.info("renamed \(originalName, privacy: .public) to \(screenshot.url.lastPathComponent, privacy: .private) in \(seconds, format: .fixed(precision: 2), privacy: .public)s")
            }
            self.previewPanel.namingFinished(for: screenshot)
        }
    }

    @objc private func turnOffFloatingThumbnail() {
        FloatingThumbnail.turnOff()
    }

    @objc private func openPrivacySettings() {
        let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_FilesAndFolders")!
        NSWorkspace.shared.open(url)
    }

    // MARK: Launch at login

    @objc private func toggleLaunchAtLogin() {
        setLaunchAtLogin(SMAppService.mainApp.status != .enabled)
    }

    private func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            log.info("launch at login turned \(enabled ? "on" : "off", privacy: .public)")
        } catch {
            log.error("could not change launch at login: \(error.localizedDescription, privacy: .public)")
            NSSound.beep()
        }
    }

    /// Turns launch at login on once, for the installed copy only (not for builds run from the project folder).
    private func enableLaunchAtLoginOnFirstRun() {
        let key = "didEnableLaunchAtLogin"
        guard Bundle.main.bundlePath.hasPrefix("/Applications/"),
              !UserDefaults.standard.bool(forKey: key)
        else { return }
        UserDefaults.standard.set(true, forKey: key)
        setLaunchAtLogin(true)
    }
}
