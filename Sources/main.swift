import AppKit

final class DocumentController: NSDocumentController {
    override var defaultType: String? { TextDocument.typeName }

    override func documentClass(forType typeName: String) -> AnyClass? {
        TextDocument.self
    }

    override func typeForContents(of url: URL) throws -> String {
        TextDocument.typeName
    }

    override func openDocument(
        withContentsOf url: URL,
        display displayDocument: Bool,
        completionHandler: @escaping (NSDocument?, Bool, Error?) -> Void
    ) {
        super.openDocument(withContentsOf: url, display: displayDocument) { document, alreadyOpen, error in
            completionHandler(document, alreadyOpen, error)
            if error != nil { AppDelegate.quitIfIdleLater() }
        }
    }

    override func removeDocument(_ document: NSDocument) {
        super.removeDocument(document)
        if documents.isEmpty { AppDelegate.quitIfIdleLater() }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let recentMenu = NSMenu(title: "最近使った項目を開く")

    func applicationWillFinishLaunching(_ notification: Notification) {
        UserDefaults.standard.register(defaults: ["NSQuitAlwaysKeepsWindows": false])
        NSApp.mainMenu = buildMainMenu()
    }

    func applicationShouldOpenUntitledFile(_ sender: NSApplication) -> Bool {
        RunLoop.main.perform(inModes: [.default]) { self.showOpenPanel() }
        return false
    }

    private func showOpenPanel() {
        NSApp.activate()
        let controller = NSDocumentController.shared
        controller.beginOpenPanel { urls in
            guard let urls, !urls.isEmpty else {
                AppDelegate.quitIfIdleLater()
                return
            }
            for url in urls {
                controller.openDocument(withContentsOf: url, display: true) { _, _, error in
                    if let error { NSApp.presentError(error) }
                }
            }
        }
    }

    static func quitIfIdleLater() {
        RunLoop.main.perform(inModes: [.default]) {
            let hasWindow = NSApp.windows.contains { $0.isVisible }
            if NSDocumentController.shared.documents.isEmpty && !hasWindow {
                NSApp.terminate(nil)
            }
        }
    }

    @objc private func openOther(_ sender: Any?) {
        showOpenPanel()
    }

    @objc private func openRecent(_ sender: NSMenuItem) {
        guard let url = sender.representedObject as? URL else { return }
        NSDocumentController.shared.openDocument(withContentsOf: url, display: true) { _, _, error in
            if let error { NSApp.presentError(error) }
        }
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        guard menu === recentMenu else { return }
        menu.removeAllItems()
        let urls = NSDocumentController.shared.recentDocumentURLs
        for url in urls {
            let item = NSMenuItem(title: url.lastPathComponent, action: #selector(openRecent(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = url
            item.toolTip = url.path
            item.image = NSWorkspace.shared.icon(forFile: url.path)
            item.image?.size = NSSize(width: 16, height: 16)
            menu.addItem(item)
        }
        if !urls.isEmpty { menu.addItem(.separator()) }
        menu.addItem(NSMenuItem(
            title: "メニューを消去",
            action: #selector(NSDocumentController.clearRecentDocuments(_:)),
            keyEquivalent: ""
        ))
    }

    private func buildMainMenu() -> NSMenu {
        let appName = ProcessInfo.processInfo.processName
        let main = NSMenu()

        let app = NSMenu()
        app.addItem(withTitle: "\(appName) について", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        app.addItem(.separator())
        app.addItem(withTitle: "\(appName) を隠す", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        let hideOthers = app.addItem(withTitle: "ほかを隠す", action: #selector(NSApplication.hideOtherApplications(_:)), keyEquivalent: "h")
        hideOthers.keyEquivalentModifierMask = [.command, .option]
        app.addItem(withTitle: "すべてを表示", action: #selector(NSApplication.unhideAllApplications(_:)), keyEquivalent: "")
        app.addItem(.separator())
        app.addItem(withTitle: "\(appName) を終了", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        addSubmenu(app, title: appName, to: main)

        let file = NSMenu(title: "ファイル")
        let open = file.addItem(withTitle: "開く…", action: #selector(openOther(_:)), keyEquivalent: "o")
        open.target = self
        recentMenu.delegate = self
        let recent = file.addItem(withTitle: "最近使った項目を開く", action: nil, keyEquivalent: "")
        recent.submenu = recentMenu
        file.addItem(.separator())
        file.addItem(withTitle: "閉じる", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        file.addItem(withTitle: "保存", action: #selector(NSDocument.save(_:)), keyEquivalent: "s")
        let saveAs = file.addItem(withTitle: "別名で保存…", action: #selector(NSDocument.saveAs(_:)), keyEquivalent: "s")
        saveAs.keyEquivalentModifierMask = [.command, .shift]
        file.addItem(withTitle: "保存した状態に戻す", action: #selector(NSDocument.revertToSaved(_:)), keyEquivalent: "")
        addSubmenu(file, title: "ファイル", to: main)

        let edit = NSMenu(title: "編集")
        edit.addItem(withTitle: "取り消す", action: Selector(("undo:")), keyEquivalent: "z")
        let redo = edit.addItem(withTitle: "やり直す", action: Selector(("redo:")), keyEquivalent: "z")
        redo.keyEquivalentModifierMask = [.command, .shift]
        edit.addItem(.separator())
        edit.addItem(withTitle: "カット", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "コピー", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "ペースト", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "すべてを選択", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        edit.addItem(.separator())
        let find = NSMenu(title: "検索")
        addFindItem(find, "検索…", .showFindInterface, "f", [.command])
        addFindItem(find, "検索と置換…", .showReplaceInterface, "f", [.command, .option])
        addFindItem(find, "次を検索", .nextMatch, "g", [.command])
        addFindItem(find, "前を検索", .previousMatch, "g", [.command, .shift])
        addFindItem(find, "選択部分を検索に使用", .setSearchString, "e", [.command])
        addSubmenu(find, title: "検索", to: edit)
        addSubmenu(edit, title: "編集", to: main)

        let window = NSMenu(title: "ウインドウ")
        window.addItem(withTitle: "しまう", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        window.addItem(withTitle: "拡大/縮小", action: #selector(NSWindow.performZoom(_:)), keyEquivalent: "")
        window.addItem(.separator())
        window.addItem(withTitle: "すべてを手前に移動", action: #selector(NSApplication.arrangeInFront(_:)), keyEquivalent: "")
        addSubmenu(window, title: "ウインドウ", to: main)
        NSApp.windowsMenu = window

        return main
    }

    private func addSubmenu(_ submenu: NSMenu, title: String, to menu: NSMenu) {
        let item = menu.addItem(withTitle: title, action: nil, keyEquivalent: "")
        item.submenu = submenu
    }

    private func addFindItem(_ menu: NSMenu, _ title: String, _ action: NSTextFinder.Action, _ key: String, _ modifiers: NSEvent.ModifierFlags) {
        let item = menu.addItem(withTitle: title, action: #selector(NSTextView.performTextFinderAction(_:)), keyEquivalent: key)
        item.keyEquivalentModifierMask = modifiers
        item.tag = action.rawValue
    }
}

_ = DocumentController()
let delegate = AppDelegate()
let application = NSApplication.shared
application.delegate = delegate
application.setActivationPolicy(.regular)
application.run()
