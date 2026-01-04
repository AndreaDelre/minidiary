import SwiftUI

struct ContentView: View {
    @StateObject var notesManager = NotesManager()
    @State private var selectedNoteId: UUID?
    
    // Offset visuel pour l'effet "Sticky"
    @State private var dragOffset: CGFloat = 0
    
    // États indépendants pour le survol
    @State private var isHoveringTrash = false
    @State private var isHoveringPlus = false
    
    // Moniteur d'événements pour le scroll
    @State private var eventMonitor: Any?
    
    let backgroundColor = Color(red: 40/255, green: 42/255, blue: 53/255)
    
    var currentIndex: Int {
        notesManager.notes.firstIndex(where: { $0.id == selectedNoteId }) ?? 0
    }
    
    var body: some View {
        ZStack {
            // COUCHE 1 : Le Fond
            backgroundColor.edgesIgnoringSafeArea(.all)
            
            // COUCHE 2 : Le Slider de Notes
            GeometryReader { geometry in
                HStack(spacing: 0) {
                    ForEach($notesManager.notes) { $note in
                        MarkdownEditor(text: $note.content)
                            .edgesIgnoringSafeArea(.all)
                            .frame(width: geometry.size.width, height: geometry.size.height)
                    }
                }
                .offset(x: (-CGFloat(currentIndex) * geometry.size.width) + dragOffset)
                .animation(.spring(response: 0.5, dampingFraction: 0.8), value: selectedNoteId)
                .animation(.interactiveSpring(), value: dragOffset)
            }
            .zIndex(0)
            
            // COUCHE 3 : Interface Utilisateur (HUD)
            VStack {
                // --- HAUT DROITE : Compteur ---
                HStack {
                    Spacer()
                    if let currentNote = notesManager.notes.first(where: { $0.id == selectedNoteId }) {
                        Text("\(currentNote.content.count) chars")
                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                            .foregroundColor(.white.opacity(0.6))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.black.opacity(0.3))
                            .cornerRadius(4)
                    }
                }
                .padding(.top, 4)
                .padding(.trailing, 10)
                
                Spacer()
                
                // --- BAS : Navigation Minimaliste ---
                ZStack(alignment: .bottom) {
                    
                    // 1. Les Points (Centrés et Toujours visibles)
                    HStack(spacing: 8) {
                        ForEach(notesManager.notes) { note in
                            Circle()
                                .fill(selectedNoteId == note.id ? Color.white : Color.white.opacity(0.2))
                                .frame(width: 6, height: 6)
                                .onTapGesture {
                                    withAnimation { selectedNoteId = note.id }
                                }
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.bottom, 15)
                    .allowsHitTesting(true)
                    
                    // 2. Bouton "Poubelle" (Gauche) - Survol Indépendant
                    HStack {
                        Button(action: deleteCurrentNote) {
                            Image(systemName: "trash")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(.white.opacity(0.8))
                                .padding(8)
                                .background(Color.black.opacity(0.3))
                                .cornerRadius(4)
                        }
                        .buttonStyle(.plain)
                        .padding(.leading, 10)
                        .padding(.bottom, 10)
                        // Opacité 0.01 pour rester interactif
                        .opacity(isHoveringTrash ? 1 : 0.01)
                        .onHover { hovering in
                            withAnimation(.easeInOut(duration: 0.2)) {
                                isHoveringTrash = hovering
                            }
                        }
                        
                        Spacer()
                    }
                    
                    // 3. Bouton "+" (Droite) - Survol Indépendant
                    HStack {
                        Spacer()
                        Button(action: createNewNote) {
                            Image(systemName: "plus")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(.white.opacity(0.8))
                                .padding(8)
                                .background(Color.black.opacity(0.3))
                                .cornerRadius(4)
                        }
                        .buttonStyle(.plain)
                        .padding(.trailing, 10)
                        .padding(.bottom, 10)
                        .opacity(isHoveringPlus ? 1 : 0.01)
                        .onHover { hovering in
                            withAnimation(.easeInOut(duration: 0.2)) {
                                isHoveringPlus = hovering
                            }
                        }
                    }
                }
            }
            .zIndex(100)
        }
        .frame(width: 600, height: 400)
        .onAppear {
            if selectedNoteId == nil, let first = notesManager.notes.first {
                selectedNoteId = first.id
            }
            setupScrollMonitor()
        }
        .onDisappear {
            if let monitor = eventMonitor {
                NSEvent.removeMonitor(monitor)
            }
        }
    }
    
    // --- Logique Métier Modifiée ---
    
    func createNewNote() {
        // On garde l'ID actuel pour savoir où insérer
        let currentId = selectedNoteId
        
        // On appelle la nouvelle méthode du manager (voir NotesManager.swift)
        notesManager.addNote(after: currentId)
        
        // On sélectionne la nouvelle note (insérée à index + 1)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            withAnimation {
                if let currentId = currentId,
                   let index = notesManager.notes.firstIndex(where: { $0.id == currentId }) {
                    // La nouvelle note est juste après
                    let newIndex = index + 1
                    if newIndex < notesManager.notes.count {
                        selectedNoteId = notesManager.notes[newIndex].id
                    }
                } else {
                    // Fallback si pas de note sélectionnée
                    selectedNoteId = notesManager.notes.last?.id
                }
            }
        }
    }
    
    func deleteCurrentNote() {
        guard let idToDelete = selectedNoteId,
              let index = notesManager.notes.firstIndex(where: { $0.id == idToDelete }) else { return }
        
        var nextSelectId: UUID? = nil
        
        if notesManager.notes.count > 1 {
            if index == notesManager.notes.count - 1 {
                nextSelectId = notesManager.notes[index - 1].id
            } else {
                nextSelectId = notesManager.notes[index + 1].id
            }
        }
        
        withAnimation {
            notesManager.deleteNote(id: idToDelete)
            
            if let nextId = nextSelectId {
                selectedNoteId = nextId
            } else {
                notesManager.addNote()
                selectedNoteId = notesManager.notes.first?.id
            }
        }
    }
    
    // --- Logique du Swipe (Ton code original préservé) ---
    
    func setupScrollMonitor() {
        // print("🔧 DEBUG: Scroll Monitor V2 Initialisé") // Debug retiré pour prod
        
        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { event in
            
            if abs(event.scrollingDeltaY) > abs(event.scrollingDeltaX) {
                return event
            }
            
            let delta = event.scrollingDeltaX * 2.0
            if abs(delta) < 0.1 { return nil }
            
            DispatchQueue.main.async {
                withAnimation(.interactiveSpring()) {
                    self.dragOffset += delta
                }
                
                let threshold: CGFloat = 1.0
                
                if self.dragOffset > threshold {
                    if self.currentIndex > 0 {
                        self.goToNote(at: self.currentIndex - 1)
                        self.resetOffset()
                    }
                }
                else if self.dragOffset < -threshold {
                    if self.currentIndex < self.notesManager.notes.count - 1 {
                        self.goToNote(at: self.currentIndex + 1)
                        self.resetOffset()
                    }
                }
            }
            
            if event.phase == .ended || event.phase == .cancelled {
                DispatchQueue.main.async {
                    self.resetOffset()
                }
            }

            return event
        }
    }
    
    func resetOffset() {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
            self.dragOffset = 0
        }
    }
    
    func goToNote(at index: Int) {
        if index >= 0 && index < notesManager.notes.count {
            let note = notesManager.notes[index]
            withAnimation {
                selectedNoteId = note.id
            }
        }
    }
}

#Preview {
    ContentView()
}
