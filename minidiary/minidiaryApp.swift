import SwiftUI

@main
struct minidiaryApp: App {
    // On connecte notre AppDelegate personnalisé
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    
    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}

class AppDelegate: NSObject, NSApplicationDelegate {
    var floatingPanel: NSPanel!
    var statusItem: NSStatusItem!
    
    func applicationDidFinishLaunching(_ notification: Notification) {
        // 1. Configuration de la fenêtre flottante
        setupFloatingPanel()
        
        // 2. Configuration de l'icône dans la barre de menu
        setupStatusItem()
        
        // 3. Enregistrement du raccourci clavier
        HotKeyManager.shared.registerHotKey()
        
        // 4. Action quand le raccourci est pressé
        HotKeyManager.shared.onHotKeyAction = { [weak self] in
            self?.togglePanel()
        }
        
        // 5. Configuration du Hot Corner (NOUVEAU)
        HotCornerManager.shared.startMonitoring()
        HotCornerManager.shared.onCornerAction = { [weak self] in
            // Petit son système pour feedback auditif (optionnel mais sympa)
            NSSound.beep()
            self?.togglePanel()
        }
    }
    
    func setupFloatingPanel() {
        let initialSize = NSRect(x: 0, y: 0, width: 600, height: 400)
        
        floatingPanel = NSPanel(
            contentRect: initialSize,
            styleMask: [.titled, .nonactivatingPanel, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        
        floatingPanel.level = .floating
        floatingPanel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        floatingPanel.backgroundColor = NSColor(red: 0.157, green: 0.165, blue: 0.208, alpha: 1.0)
        
        floatingPanel.isMovableByWindowBackground = true
        floatingPanel.titlebarAppearsTransparent = true
        floatingPanel.titleVisibility = .hidden
        
        floatingPanel.standardWindowButton(.closeButton)?.isHidden = true
        floatingPanel.standardWindowButton(.miniaturizeButton)?.isHidden = true
        floatingPanel.standardWindowButton(.zoomButton)?.isHidden = true
        
        floatingPanel.isOpaque = false
        floatingPanel.hasShadow = true
        
        let hostingView = NSHostingView(rootView: ContentView())
        hostingView.frame = initialSize
        hostingView.autoresizingMask = [.width, .height]
        
        floatingPanel.contentView = hostingView
        floatingPanel.center()
    }
    
    func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        
        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "note.text", accessibilityDescription: "minidiary")
        }
        
        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "Afficher/Masquer", action: #selector(togglePanel), keyEquivalent: "o"))
        menu.addItem(NSMenuItem.separator())
        menu.addItem(NSMenuItem(title: "Quitter minidiary", action: #selector(quitApp), keyEquivalent: "q"))
        statusItem.menu = menu
    }
    
    @objc func togglePanel() {
        if floatingPanel.isVisible {
            floatingPanel.orderOut(nil)
        } else {
            floatingPanel.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            floatingPanel.center()
        }
    }
    
    @objc func quitApp() {
        NSApp.terminate(nil)
    }
}
