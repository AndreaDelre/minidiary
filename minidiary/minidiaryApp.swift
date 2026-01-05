import SwiftUI

// Instance partagée unique
let globalNotesManager = NotesManager()

@main
struct minidiaryApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    
    var body: some Scene {
        // On laisse une scène vide pour satisfaire SwiftUI,
        // mais on gère l'affichage manuellement dans AppDelegate.
        Settings {
            EmptyView()
        }
    }
}

class AppDelegate: NSObject, NSApplicationDelegate {
    var floatingPanel: NSPanel!
    var settingsWindow: NSWindow? // <--- Variable pour garder la fenêtre de réglages en mémoire
    var statusItem: NSStatusItem!
    
    func applicationDidFinishLaunching(_ notification: Notification) {
        setupFloatingPanel()
        setupStatusItem()
        HotKeyManager.shared.registerHotKey()
        HotKeyManager.shared.onHotKeyAction = { [weak self] in
            self?.togglePanel()
        }
        HotCornerManager.shared.startMonitoring()
        HotCornerManager.shared.onCornerAction = { [weak self] in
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
        
        // On injecte le manager global ici
        let contentView = ContentView()
            .environmentObject(globalNotesManager)
            
        let hostingView = NSHostingView(rootView: contentView)
        hostingView.frame = initialSize
        hostingView.autoresizingMask = [.width, .height]
        
        floatingPanel.contentView = hostingView
        floatingPanel.center()
    }
    
    func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "heart.text.clipboard.fill", accessibilityDescription: "minidiary")
        }
        
        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "Afficher/Masquer", action: #selector(togglePanel), keyEquivalent: "o"))
        menu.addItem(NSMenuItem.separator())
        menu.addItem(NSMenuItem(title: "Réglages...", action: #selector(openSettings), keyEquivalent: ","))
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
    
    // --- NOUVELLE GESTION DES RÉGLAGES ---
    @objc func openSettings() {
        // 1. On active l'app pour être sûr que la fenêtre s'affiche au premier plan
        NSApp.activate(ignoringOtherApps: true)
        
        // 2. Si la fenêtre n'existe pas encore, on la crée
        if settingsWindow == nil {
            let settingsView = SettingsView()
                .environmentObject(globalNotesManager)
                .frame(width: 500, height: 300) // On force une taille correcte
            
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 500, height: 300),
                styleMask: [.titled, .closable, .miniaturizable], // Fenêtre standard avec croix de fermeture
                backing: .buffered,
                defer: false
            )
            window.title = "Réglages"
            window.center()
            window.contentView = NSHostingView(rootView: settingsView)
            window.isReleasedWhenClosed = false // Important : ne pas détruire la fenêtre quand on la ferme (pour pouvoir la rouvrir)
            settingsWindow = window
        }
        
        // 3. On l'affiche
        settingsWindow?.makeKeyAndOrderFront(nil)
    }
    
    @objc func quitApp() {
        NSApp.terminate(nil)
    }
}
