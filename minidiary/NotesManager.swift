import Foundation
import Combine
import SwiftUI

class NotesManager: ObservableObject {
    @Published var notes: [Note] = []
    
    init() {
        load()
    }
    
    func addNote(after previousId: UUID? = nil) {
        let newNote = Note(content: "# Nouvelle Note\n\n")
        
        // Si on a un ID et qu'on le trouve dans la liste
        if let previousId = previousId,
           let index = notes.firstIndex(where: { $0.id == previousId }) {
            // On insère juste après (index + 1)
            notes.insert(newNote, at: index + 1)
        } else {
            // Sinon (liste vide ou pas de sélection), on ajoute à la fin
            notes.append(newNote)
        }
        save()
    }
    
    func deleteNote(id: UUID) {
        notes.removeAll(where: { $0.id == id })
        save()
    }
    // -----------------------------
    
    func updateNote(id: UUID, content: String) {
        if let index = notes.firstIndex(where: { $0.id == id }) {
            notes[index].content = content
            save()
        }
    }
    
    private func save() {
        if let encoded = try? JSONEncoder().encode(notes) {
            UserDefaults.standard.set(encoded, forKey: "savedNotes_v2")
        }
    }
    
    private func load() {
        if let data = UserDefaults.standard.data(forKey: "savedNotes_v2"),
           let decoded = try? JSONDecoder().decode([Note].self, from: data) {
            notes = decoded
        } else {
            if let oldContent = UserDefaults.standard.string(forKey: "savedNoteContent") {
                notes = [Note(content: oldContent)]
            } else {
                notes = [Note(content: "# Mon Mini Diary\n\nBienvenue !")]
            }
        }
    }
}
