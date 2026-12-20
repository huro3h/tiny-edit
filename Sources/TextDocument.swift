import AppKit

@objc(TextDocument)
final class TextDocument: NSDocument, NSTextViewDelegate {
    static let typeName = "public.data"

    private var content = TextContent(text: "", encoding: .utf8(bom: false), lineEnding: .lf)
    private weak var textView: NSTextView?
    private var pendingHighlight: DispatchWorkItem?
    private var language: Language? {
        Languages.detect(fileName: fileURL?.lastPathComponent ?? displayName)
    }

    override class var autosavesInPlace: Bool { false }

    override func makeWindowControllers() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 820, height: 640),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.isRestorable = false
        window.appearance = NSAppearance(named: .darkAqua)
        window.minSize = NSSize(width: 320, height: 200)

        let scrollView = NSTextView.scrollableTextView()
        let textView = scrollView.documentView as! NSTextView
        configure(textView)
        scrollView.backgroundColor = Monokai.background
        textView.string = content.text
        textView.delegate = self
        window.contentView = scrollView
        self.textView = textView

        let controller = NSWindowController(window: window)
        controller.shouldCascadeWindows = true
        controller.windowFrameAutosaveName = "TinyEditDocumentWindow"
        addWindowController(controller)

        highlightNow()
        textView.setSelectedRange(NSRange(location: 0, length: 0))
        window.makeFirstResponder(textView)
    }

    private func configure(_ textView: NSTextView) {
        let font = NSFont.monospacedSystemFont(ofSize: 13, weight: .regular)
        textView.isRichText = false
        textView.importsGraphics = false
        textView.usesFontPanel = false
        textView.font = font
        textView.typingAttributes = [.font: font, .foregroundColor: Monokai.foreground]
        textView.drawsBackground = true
        textView.backgroundColor = Monokai.background
        textView.insertionPointColor = Monokai.cursor
        textView.selectedTextAttributes = [.backgroundColor: Monokai.selection]
        textView.allowsUndo = true
        textView.usesFindBar = true
        textView.isIncrementalSearchingEnabled = true
        textView.smartInsertDeleteEnabled = false
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.isAutomaticTextCompletionEnabled = false
        textView.isContinuousSpellCheckingEnabled = false
        textView.isGrammarCheckingEnabled = false
        textView.isAutomaticLinkDetectionEnabled = false
        textView.isAutomaticDataDetectionEnabled = false
        textView.inlinePredictionType = .no
        textView.textContainerInset = NSSize(width: 6, height: 8)
    }

    private func highlightNow() {
        pendingHighlight?.cancel()
        pendingHighlight = nil
        guard let textView, let storage = textView.textStorage else { return }
        if textView.hasMarkedText() {
            scheduleHighlight()
            return
        }
        let language = language
        SyntaxHighlighter.apply(language, to: storage)
        var parts = [content.encoding.label, content.lineEnding.rawValue]
        if let language { parts.append(language.name) }
        textView.window?.subtitle = parts.joined(separator: " · ")
    }

    private func scheduleHighlight() {
        pendingHighlight?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.highlightNow() }
        pendingHighlight = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15, execute: work)
    }

    func textDidChange(_ notification: Notification) {
        scheduleHighlight()
    }

    override var fileURL: URL? {
        didSet { if textView != nil { highlightNow() } }
    }

    func undoManager(for view: NSTextView) -> UndoManager? {
        undoManager
    }

    override func read(from data: Data, ofType typeName: String) throws {
        content = try TextCodec.decode(data)
        if let textView {
            textView.string = content.text
            undoManager?.removeAllActions()
            highlightNow()
        }
    }

    override func data(ofType typeName: String) throws -> Data {
        if let textView { content.text = textView.string }
        return try TextCodec.encode(content)
    }

    override func prepareSavePanel(_ savePanel: NSSavePanel) -> Bool {
        savePanel.nameFieldStringValue = fileURL?.lastPathComponent ?? displayName
        savePanel.isExtensionHidden = false
        savePanel.allowsOtherFileTypes = true
        return true
    }
}
