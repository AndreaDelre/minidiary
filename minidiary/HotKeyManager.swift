import Carbon
import SwiftUI

class HotKeyManager {
    static let shared = HotKeyManager()
    var onHotKeyAction: (() -> Void)?
    private var hotKeyRef: EventHotKeyRef?

    private init() {}

    func registerHotKey() {
        // Définition du raccourci : Cmd + Ctrl + Opt + Space
        // Codes: cmdKey=55, optionKey=58, controlKey=59.
        // Modifiers Carbon: cmdKey + optionKey + controlKey
        // Space key code = 49
        
        let modifiers = cmdKey | optionKey | controlKey
        let keyID = UInt32(kVK_Space)
        
        var gMyHotKeyID = EventHotKeyID()
        gMyHotKeyID.signature = OSType("swat".asUInt32) // Signature unique
        gMyHotKeyID.id = 1
        
        var eventType = EventTypeSpec()
        eventType.eventClass = OSType(kEventClassKeyboard)
        eventType.eventKind = OSType(kEventHotKeyPressed)
        
        // Installation du handler d'événement
        InstallEventHandler(GetApplicationEventTarget(), { (nextHandler, theEvent, userData) -> OSStatus in
            HotKeyManager.shared.onHotKeyAction?()
            return noErr
        }, 1, &eventType, nil, nil)
        
        // Enregistrement du raccourci
        RegisterEventHotKey(keyID, UInt32(modifiers), gMyHotKeyID, GetApplicationEventTarget(), 0, &hotKeyRef)
    }
}

// Extension pour convertir string en OSType (nécessaire pour Carbon)
extension String {
    var asUInt32: UInt32 {
        var result: UInt32 = 0
        for char in self.utf8 {
            result = result << 8 + UInt32(char)
        }
        return result
    }
}
