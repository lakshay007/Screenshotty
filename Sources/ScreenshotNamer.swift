import AppKit
import FoundationModels
import Vision

/// Suggests a file name for a screenshot from what it shows.
///
/// Everything runs on this Mac: Vision reads the text, and Apple Intelligence's on-device model
/// (`SystemLanguageModel`) writes the name, looking at the image too on macOS 27 and later.
/// Nothing is sent to Private Cloud Compute or any other server.
enum ScreenshotNamer {
    /// Why names can't be suggested on this Mac, or nil if they can.
    static var unavailableReason: String? {
        guard #available(macOS 26, *) else { return "Needs macOS 26 or later" }
        switch SystemLanguageModel.default.availability {
        case .available: return nil
        case .unavailable(.appleIntelligenceNotEnabled): return "Turn on Apple Intelligence to use this"
        case .unavailable(.modelNotReady): return "Apple Intelligence is still downloading"
        case .unavailable(.deviceNotEligible): return "This Mac doesn't support Apple Intelligence"
        case .unavailable: return "Apple Intelligence isn't available"
        }
    }

    /// A file name (without extension) for the screenshot, or nil if there is too little to go on.
    static func suggestName(for image: NSImage) async -> String? {
        guard #available(macOS 26, *), SystemLanguageModel.default.isAvailable,
              let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil)
        else { return nil }

        let text = await Task.detached(priority: .userInitiated) { recognizeText(in: cgImage) }.value
        do {
            guard let title = try await generateTitle(text: text, image: cgImage) else { return nil }
            return fileName(from: title)
        } catch {
            // Includes guardrail refusals: keep the name macOS gave the file.
            log.error("could not name screenshot: \(String(describing: error), privacy: .public)")
            return nil
        }
    }

    // MARK: Text

    /// Below this much text, a name from the text alone would be a guess.
    private static let minimumTextLength = 20

    private static func recognizeText(in image: CGImage) -> String {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        request.automaticallyDetectsLanguage = true
        try? VNImageRequestHandler(cgImage: image).perform([request])
        let lines = (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }
        // Enough to name it, and well inside the model's context.
        return String(lines.joined(separator: "\n").prefix(1500))
    }

    // MARK: Model

    private static let instructions = """
        You write file names for screenshots. Reply with 2 to 6 words in Title Case that say what the \
        screenshot shows, most specific first.
        If it shows an identity document, card, ticket, bill, certificate or form that belongs to a person, \
        start with that person's name, then the document's own name, for example "Priya Sharma Passport" or \
        "Amit Gupta Electricity Bill". Use the document's specific name, reading it from any language printed \
        on it, rather than a generic one like "ID Card".
        Otherwise name the page, product, place, topic or error shown.
        The OCR text is reliable for words and names; the image shows what kind of thing it is.
        Leave out app chrome (menus, buttons, clocks) and generic words like Screenshot, Screen, Image, App or Window.
        """

    @available(macOS 26, *)
    private static func generateTitle(text: String, image: CGImage) async throws -> String? {
        // A schema without the @Generable macro, which needs full Xcode to compile.
        let schema = try GenerationSchema(root: DynamicGenerationSchema(
            name: "ScreenshotName",
            properties: [.init(name: "title", description: "2 to 6 words in Title Case.",
                               schema: DynamicGenerationSchema(type: String.self))]),
                                          dependencies: [])
        let session = LanguageModelSession(instructions: Instructions(instructions))
        let options = GenerationOptions(temperature: 0.2, maximumResponseTokens: 40)

        // The image API exists only in the macOS 27 SDK, which needs the Swift 6.4 compiler.
        #if compiler(>=6.4)
        if #available(macOS 27, *), SystemLanguageModel.default.capabilities.contains(.vision) {
            let response = try await session.respond(schema: schema, options: options) {
                "Name this screenshot. Its visible text, read by OCR:\n\(text)"
                Attachment(image)
            }
            return try response.content.value(forProperty: "title")
        }
        #endif

        guard text.count >= minimumTextLength else { return nil }
        let response = try await session.respond(schema: schema, options: options) {
            "Name a screenshot whose visible text is:\n\(text)"
        }
        return try response.content.value(forProperty: "title")
    }

    // MARK: File name

    private static let maximumLength = 60
    private static let meaningless: Set<String> = ["", "screenshot", "screen", "image", "unknown", "untitled"]

    /// Makes the model's title safe to use as a file name, or nil if it says nothing useful.
    static func fileName(from title: String) -> String? {
        var name = title
        if let ext = Screenshot.imageExtensions.first(where: { name.lowercased().hasSuffix("." + $0) }) {
            name.removeLast(ext.count + 1)
        }
        name = name.replacingOccurrences(of: "[/:\\\\]", with: "-", options: .regularExpression)
        name = name.unicodeScalars.filter { !CharacterSet.controlCharacters.contains($0) }.map(String.init).joined()
        name = name.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
        // Also strips leading dots, which would hide the file.
        name = name.trimmingCharacters(in: CharacterSet.whitespaces.union(.punctuationCharacters))
        if name.count > maximumLength {
            name = String(name.prefix(maximumLength))
            if let lastSpace = name.lastIndex(of: " ") { name = String(name[..<lastSpace]) }
        }
        return meaningless.contains(name.lowercased()) ? nil : name
    }
}
