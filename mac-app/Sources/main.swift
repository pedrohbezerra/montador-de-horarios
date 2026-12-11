import Cocoa
import WebKit
import UniformTypeIdentifiers

final class AppDelegate: NSObject, NSApplicationDelegate, WKScriptMessageHandler, WKUIDelegate, WKNavigationDelegate, NSWindowDelegate {
    var window: NSWindow!
    var web: WKWebView!

    let dataDir: URL = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir = base.appendingPathComponent("Montador de Horarios", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }()

    func applicationDidFinishLaunching(_ notification: Notification) {
        buildMenu()

        let config = WKWebViewConfiguration()
        let uc = WKUserContentController()
        uc.add(self, name: "bridge")
        if let url = Bundle.main.url(forResource: "ponte", withExtension: "js"),
           let src = try? String(contentsOf: url, encoding: .utf8) {
            uc.addUserScript(WKUserScript(source: src, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        }
        config.userContentController = uc

        web = WKWebView(frame: .zero, configuration: config)
        web.uiDelegate = self
        web.navigationDelegate = self
        web.setValue(false, forKey: "drawsBackground")

        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1280, height: 840),
                          styleMask: [.titled, .closable, .miniaturizable, .resizable],
                          backing: .buffered, defer: false)
        window.title = "Montador de Horários"
        window.minSize = NSSize(width: 720, height: 520)
        window.contentView = web
        window.delegate = self
        window.center()
        window.setFrameAutosaveName("JanelaPrincipal")
        window.makeKeyAndOrderFront(nil)

        if let page = Bundle.main.url(forResource: "index", withExtension: "html") {
            web.loadFileURL(page, allowingReadAccessTo: page.deletingLastPathComponent())
        }
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    // Garante que a última alteração seja gravada antes de fechar.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let web = web else { return .terminateNow }
        web.callAsyncJavaScript("if (typeof doSave === 'function') { clearTimeout(saveTimer); await doSave(); }",
                                arguments: [:], in: nil, in: .page) { _ in
            sender.reply(toApplicationShouldTerminate: true)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { sender.reply(toApplicationShouldTerminate: true) }
        return .terminateLater
    }

    // MARK: ponte com a página

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let body = message.body as? [String: Any],
              let id = body["id"] as? Int,
              let op = body["op"] as? String else { return }
        let args = body["args"] as? [String: Any] ?? [:]

        switch op {
        case "dbGet":
            let file = fileFor(args["path"] as? String ?? "estado")
            if let txt = try? String(contentsOf: file, encoding: .utf8) {
                reply(id, true, txt)
            } else if let seed = Bundle.main.url(forResource: "estado-inicial", withExtension: "json"),
                      let txt = try? String(contentsOf: seed, encoding: .utf8) {
                reply(id, true, (try? jsonString(["json": txt, "updatedAt": 0])) ?? NSNull())
            } else {
                reply(id, true, NSNull())
            }
        case "dbSet":
            let file = fileFor(args["path"] as? String ?? "estado")
            let json = args["json"] as? String ?? ""
            do {
                if FileManager.default.fileExists(atPath: file.path) {
                    let backup = file.deletingPathExtension().appendingPathExtension("anterior.json")
                    try? FileManager.default.removeItem(at: backup)
                    try? FileManager.default.copyItem(at: file, to: backup)
                }
                try json.write(to: file, atomically: true, encoding: .utf8)
                reply(id, true, NSNull())
            } catch {
                reply(id, false, ["code": "unavailable", "message": error.localizedDescription])
            }
        case "save":
            let name = args["filename"] as? String ?? "arquivo"
            guard let b64 = args["b64"] as? String, let data = Data(base64Encoded: b64) else {
                reply(id, false, ["code": "bad_request", "message": "Arquivo inválido"]); return
            }
            let panel = NSSavePanel()
            panel.nameFieldStringValue = name
            panel.canCreateDirectories = true
            panel.directoryURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            panel.beginSheetModal(for: window) { resp in
                guard resp == .OK, let url = panel.url else {
                    self.reply(id, false, ["code": "declined", "message": "Cancelado"]); return
                }
                do {
                    try data.write(to: url, options: .atomic)
                    self.reply(id, true, ["status": "saved"])
                    NSWorkspace.shared.activateFileViewerSelecting([url])
                } catch {
                    self.reply(id, false, ["code": "unavailable", "message": error.localizedDescription])
                }
            }
        default:
            reply(id, false, ["code": "unavailable", "message": "Operação desconhecida"])
        }
    }

    func fileFor(_ path: String) -> URL {
        let safe = path.replacingOccurrences(of: "/", with: "-").filter { $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" }
        return dataDir.appendingPathComponent((safe.isEmpty ? "estado" : safe) + ".json")
    }

    func jsonString(_ value: Any) throws -> String {
        let data = try JSONSerialization.data(withJSONObject: value, options: [.fragmentsAllowed])
        return String(data: data, encoding: .utf8) ?? "null"
    }

    func reply(_ id: Int, _ ok: Bool, _ value: Any) {
        let payload = (try? jsonString(value)) ?? "null"
        web.evaluateJavaScript("window.__bridgeReply(\(id), \(ok ? "true" : "false"), \(payload))", completionHandler: nil)
    }

    // MARK: escolher arquivo (Carregar cópia)

    func webView(_ webView: WKWebView, runOpenPanelWith parameters: WKOpenPanelParameters,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping ([URL]?) -> Void) {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = parameters.allowsMultipleSelection
        panel.canChooseDirectories = false
        panel.allowedContentTypes = [.json]
        panel.beginSheetModal(for: window) { resp in
            completionHandler(resp == .OK ? panel.urls : nil)
        }
    }

    // Links externos abrem no navegador padrão.
    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        if let url = navigationAction.request.url, let scheme = url.scheme, scheme == "http" || scheme == "https",
           navigationAction.navigationType == .linkActivated {
            NSWorkspace.shared.open(url)
            decisionHandler(.cancel)
            return
        }
        decisionHandler(.allow)
    }

    // MARK: menus (necessários para copiar, colar e desfazer nos campos)

    func buildMenu() {
        let main = NSMenu()
        let appItem = NSMenuItem(); main.addItem(appItem)
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "Sobre o Montador de Horários", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Ocultar Montador de Horários", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Mostrar pasta dos dados", action: #selector(showData), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Sair do Montador de Horários", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu

        let editItem = NSMenuItem(); main.addItem(editItem)
        let edit = NSMenu(title: "Editar")
        edit.addItem(withTitle: "Desfazer", action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: "Refazer", action: Selector(("redo:")), keyEquivalent: "Z")
        edit.addItem(.separator())
        edit.addItem(withTitle: "Recortar", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copiar", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Colar", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Selecionar tudo", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = edit

        let viewItem = NSMenuItem(); main.addItem(viewItem)
        let view = NSMenu(title: "Visualizar")
        view.addItem(withTitle: "Aumentar", action: #selector(zoomIn), keyEquivalent: "+")
        view.addItem(withTitle: "Diminuir", action: #selector(zoomOut), keyEquivalent: "-")
        view.addItem(withTitle: "Tamanho real", action: #selector(zoomReset), keyEquivalent: "0")
        viewItem.submenu = view

        let winItem = NSMenuItem(); main.addItem(winItem)
        let win = NSMenu(title: "Janela")
        win.addItem(withTitle: "Minimizar", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        win.addItem(withTitle: "Zoom", action: #selector(NSWindow.performZoom(_:)), keyEquivalent: "")
        winItem.submenu = win
        NSApp.windowsMenu = win

        NSApp.mainMenu = main
    }

    @objc func showData() { NSWorkspace.shared.open(dataDir) }
    @objc func zoomIn() { web.pageZoom = min(2.0, web.pageZoom + 0.1) }
    @objc func zoomOut() { web.pageZoom = max(0.6, web.pageZoom - 0.1) }
    @objc func zoomReset() { web.pageZoom = 1.0 }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.regular)
app.run()
