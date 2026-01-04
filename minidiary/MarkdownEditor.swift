import SwiftUI
import AppKit

struct MarkdownEditor: NSViewRepresentable {
    @Binding var text: String
    
    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.drawsBackground = false
        scrollView.hasVerticalScroller = true
        
        let textView = InteractiveTextView()
        textView.isRichText = false
        textView.allowsUndo = true
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        
        textView.backgroundColor = .clear
        textView.textColor = NSColor(white: 0.9, alpha: 1.0)
        textView.font = NSFont.monospacedSystemFont(ofSize: 14, weight: .regular)
        textView.insertionPointColor = NSColor.white
        
        // Configuration du padding interne (v0.7.0)
        textView.textContainerInset = NSSize(width: 20, height: 40)
        
        textView.delegate = context.coordinator
        
        textView.onTextChange = {
            context.coordinator.updateBinding(from: textView)
        }
        
        scrollView.documentView = textView
        return scrollView
    }
    
    func updateNSView(_ nsView: NSScrollView, context: Context) {
        guard let textView = nsView.documentView as? InteractiveTextView else { return }
        
        if textView.string != text {
            let selectedRange = textView.selectedRange()
            textView.string = text
            if selectedRange.location + selectedRange.length <= text.count {
                textView.setSelectedRange(selectedRange)
            }
            context.coordinator.applyStyles(to: textView)
        }
    }
    
    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }
    
    class Coordinator: NSObject, NSTextViewDelegate {
        var parent: MarkdownEditor
        
        // --- Couleurs Dracula ---
        let colorText = NSColor(white: 0.9, alpha: 1.0)
        let colorPurple = NSColor(red: 0.74, green: 0.58, blue: 0.98, alpha: 1.0) // #BD93F9
        let colorOrange = NSColor(red: 1.00, green: 0.72, blue: 0.42, alpha: 1.0) // #FFB86C
        let colorYellow = NSColor(red: 0.94, green: 0.98, blue: 0.55, alpha: 1.0) // #F1FA8C (Italic)
        let colorGreen  = NSColor(red: 0.31, green: 0.81, blue: 0.50, alpha: 1.0) // #50FA7B
        let colorPink   = NSColor(red: 1.00, green: 0.47, blue: 0.77, alpha: 1.0) // #FF79C6
        let colorDone   = NSColor(red: 0.31, green: 0.81, blue: 0.50, alpha: 0.6)
        let colorComment = NSColor(red: 0.38, green: 0.45, blue: 0.64, alpha: 1.0)
        
        init(_ parent: MarkdownEditor) {
            self.parent = parent
        }
        
        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else { return }
            updateBinding(from: textView)
        }
        
        func updateBinding(from textView: NSTextView) {
            parent.text = textView.string
            applyStyles(to: textView)
        }
        
        func applyStyles(to textView: NSTextView) {
            guard let storage = textView.textStorage else { return }
            let string = textView.string
            let fullRange = NSRange(location: 0, length: storage.length)
            
            storage.removeAttribute(.foregroundColor, range: fullRange)
            storage.removeAttribute(.font, range: fullRange)
            storage.removeAttribute(.strikethroughStyle, range: fullRange)
            
            let baseFont = NSFont.monospacedSystemFont(ofSize: 14, weight: .regular)
            storage.addAttribute(.foregroundColor, value: colorText, range: fullRange)
            storage.addAttribute(.font, value: baseFont, range: fullRange)
            
            // 1. Titres (# Titre)
            applyRegex("^#{1,6}\\s.*$", in: string, storage: storage) {
                [.foregroundColor: self.colorPurple, .font: NSFont.monospacedSystemFont(ofSize: 16, weight: .bold)]
            }
            
            // 2. Gras (**Gras**)
            applyRegex("\\*\\*.*?\\*\\*", in: string, storage: storage) {
                [.foregroundColor: self.colorOrange, .font: NSFont.monospacedSystemFont(ofSize: 14, weight: .bold)]
            }
            
            // 3. Italique (*Italique*)
            applyRegex("(?<!\\*)\\*(?!\\*)(.+?)(?<!\\*)\\*(?!\\*)", in: string, storage: storage) {
                let italicFont = NSFontManager.shared.convert(baseFont, toHaveTrait: .italicFontMask)
                return [.foregroundColor: self.colorYellow, .font: italicFont]
            }
            
            // 4. Bold Italic (***Bold Italic***) - NOUVEAU
            // Placé APRES le gras et l'italique pour surcharger le style si nécessaire
            applyRegex("(?<!\\*)\\*\\*\\*(?!\\*)(.+?)(?<!\\*)\\*\\*\\*(?!\\*)", in: string, storage: storage) {
                // Combinaison des traits Bold + Italic
                let font = NSFontManager.shared.convert(baseFont, toHaveTrait: [.boldFontMask, .italicFontMask])
                // J'utilise la couleur Orange (comme le gras) pour garder la cohérence, mais tu peux changer
                return [.foregroundColor: self.colorOrange, .font: font]
            }
            
            // 5. Blockquotes (> Citation)
            // Regex : Commence par > suivi de n'importe quoi jusqu'à la fin de la ligne
            applyRegex("^>.*$", in: string, storage: storage) {
                let italicFont = NSFontManager.shared.convert(baseFont, toHaveTrait: .italicFontMask)
                return [.foregroundColor: self.colorComment, .font: italicFont]
            }
            
            // 6. Séparateur horizontal (---)
            // Regex : Une ligne qui ne contient que 3 tirets ou plus
            applyRegex("^(?:---+|___+|\\*\\*\\*+)$", in: string, storage: storage) {
                [.foregroundColor: self.colorComment, .font: NSFont.monospacedSystemFont(ofSize: 14, weight: .bold)]
            }
            
            // 6. Code Inline (`Code`)
            applyRegex("`[^`]*`", in: string, storage: storage) {
                [.foregroundColor: self.colorGreen]
            }
            
            // 7. Listes & Checkboxes
            applyRegex("-\\s\\[ \\]", in: string, storage: storage) {
                [.foregroundColor: self.colorPink, .font: NSFont.monospacedSystemFont(ofSize: 14, weight: .bold)]
            }
            
            applyRegex("-\\s\\[x\\].*$", in: string, storage: storage) {
                [
                    .foregroundColor: self.colorDone,
                    .strikethroughStyle: NSUnderlineStyle.single.rawValue
                ]
            }
            
            // 8. Blocs de code
            let blockPattern = "```[\\s\\S]*?```"
            if let regex = try? NSRegularExpression(pattern: blockPattern, options: []) {
                regex.enumerateMatches(in: string, options: [], range: fullRange) { match, _, _ in
                    guard let match = match else { return }
                    let blockRange = match.range
                    let blockString = (string as NSString).substring(with: blockRange)
                    
                    let keywords = "\\b(func|var|let|if|else|return|struct|class|import|true|false|nil|public|private)\\b"
                    self.applyRegex(keywords, in: blockString, rangeOffset: blockRange.location, storage: storage) {
                        [.foregroundColor: self.colorPink]
                    }
                    
                    let types = "\\b[A-Z][a-zA-Z0-9_]*\\b"
                    self.applyRegex(types, in: blockString, rangeOffset: blockRange.location, storage: storage) {
                        [.foregroundColor: self.colorPurple]
                    }
                    
                    let strings = "\".*?\""
                    self.applyRegex(strings, in: blockString, rangeOffset: blockRange.location, storage: storage) {
                        [.foregroundColor: self.colorGreen]
                    }
                }
            }
        }
        
        private func applyRegex(_ pattern: String, in text: String, rangeOffset: Int = 0, storage: NSTextStorage, attributes: () -> [NSAttributedString.Key: Any]) {
            guard let regex = try? NSRegularExpression(pattern: pattern, options: [.anchorsMatchLines]) else { return }
            let range = NSRange(location: 0, length: text.utf16.count)
            regex.enumerateMatches(in: text, options: [], range: range) { match, _, _ in
                guard let match = match else { return }
                let finalRange = NSRange(location: match.range.location + rangeOffset, length: match.range.length)
                storage.addAttributes(attributes(), range: finalRange)
            }
        }
    }
}

class InteractiveTextView: NSTextView {
    var onTextChange: (() -> Void)?
    
    override func mouseDown(with event: NSEvent) {
        let point = self.convert(event.locationInWindow, from: nil)
        let index = self.characterIndexForInsertion(at: point)
        
        if toggleCheckbox(at: index) {
            onTextChange?()
        } else {
            super.mouseDown(with: event)
        }
    }
    
    private func toggleCheckbox(at index: Int) -> Bool {
        guard index < self.string.count else { return false }
        
        let text = self.string as NSString
        let lineRange = text.lineRange(for: NSRange(location: index, length: 0))
        let lineString = text.substring(with: lineRange)
        
        let pattern = "-\\s\\[( |x)\\]"
        
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return false }
        
        if let match = regex.firstMatch(in: lineString, range: NSRange(location: 0, length: lineString.utf16.count)) {
            let checkboxRange = match.range
            let absoluteStart = lineRange.location + checkboxRange.location
            let absoluteEnd = absoluteStart + checkboxRange.length
            
            if index >= absoluteStart && index < absoluteEnd {
                let charIndex = absoluteStart + 3
                let charRange = NSRange(location: charIndex, length: 1)
                let currentChar = text.substring(with: charRange)
                let newChar = (currentChar == " ") ? "x" : " "
                
                if let storage = self.textStorage {
                    storage.replaceCharacters(in: charRange, with: newChar)
                    return true
                }
            }
        }
        return false
    }
}
