import Cocoa

class HotCornerManager {
    static let shared = HotCornerManager()
    
    // Action à déclencher
    var onCornerAction: (() -> Void)?
    
    private var monitor: Any?
    private let cornerSize: CGFloat = 20.0 // La zone active (20x20 pixels dans le coin)
    private var isTriggered = false // Verrou pour éviter les déclenchements multiples
    
    private init() {}
    
    func startMonitoring() {
        // Surveillance globale des mouvements de souris
        // Note: Cela nécessite que l'app soit autorisée dans "Accessibilité" pour fonctionner parfaitement en background,
        // mais NSEvent.mouseLocation fonctionne souvent sans.
        monitor = NSEvent.addGlobalMonitorForEvents(matching: .mouseMoved) { [weak self] _ in
            self?.checkCursorPosition()
        }
        
        // Surveillance locale (quand l'app est active)
        NSEvent.addLocalMonitorForEvents(matching: .mouseMoved) { [weak self] event in
            self?.checkCursorPosition()
            return event
        }
    }
    
    private func checkCursorPosition() {
        // On récupère la position absolue de la souris sur l'écran
        let mouseLocation = NSEvent.mouseLocation
        
        // On récupère l'écran principal
        guard let screen = NSScreen.main else { return }
        
        // Calcul des coordonnées du coin BAS-DROITE
        // Sur macOS, l'origine (0,0) est en bas à gauche de l'écran.
        // Donc Bas-Droite = X maximum, Y minimum.
        
        let screenWidth = screen.frame.width
        // let screenHeight = screen.frame.height // Pas besoin pour le bas
        
        // Est-on dans le coin ? (X > Largeur - 20   ET   Y < 20)
        let isInCorner = mouseLocation.x >= (screenWidth - cornerSize) && mouseLocation.y <= cornerSize
        
        if isInCorner {
            if !isTriggered {
                isTriggered = true
                // Action !
                DispatchQueue.main.async {
                    self.onCornerAction?()
                }
            }
        } else {
            // On réarme le déclencheur quand on sort de la zone
            if isTriggered {
                isTriggered = false
            }
        }
    }
    
    func stopMonitoring() {
        if let monitor = monitor {
            NSEvent.removeMonitor(monitor)
            self.monitor = nil
        }
    }
}
