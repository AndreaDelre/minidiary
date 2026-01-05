import Foundation
import Combine
import SwiftUI

class NotesManager: NSObject, ObservableObject, NSFilePresenter {
    @Published var notes: [Note] = []
    
    // Dossier surveillé
    @Published var storageURL: URL? {
        didSet {
            if oldValue != storageURL {
                if oldValue != nil { NSFileCoordinator.removeFilePresenter(self) }
                if storageURL != nil { NSFileCoordinator.addFilePresenter(self) }
            }
        }
    }
    
    // --- SÉCURITÉ CONCURRENCE ---
    private var isRemoteLoading = false // Vrai si on charge depuis le disque
    private var lastLocalEditTime: Date = Date.distantPast // Heure de la dernière frappe clavier
    // ----------------------------
    
    private var cancellables = Set<AnyCancellable>()
    
    // NSFilePresenter Setup
    var presentedItemURL: URL? { return storageURL }
    lazy var presentedItemOperationQueue: OperationQueue = {
        let q = OperationQueue()
        q.maxConcurrentOperationCount = 1
        return q
    }()
    
    func presentedSubitemDidChange(at url: URL) {
        // Si le fichier change sur le disque, on recharge
        // print("🔄 Changement externe détecté : \(url.lastPathComponent)")
        DispatchQueue.main.async {
            self.loadFromFolder()
        }
    }
    
    override init() {
        super.init()
        restoreAccessToFolder()
        load()
        
        // 1. DÉTECTION IMMÉDIATE DE L'ORIGINE DU CHANGEMENT
        // On écoute chaque changement de 'notes' sans délai
        $notes
            .dropFirst()
            .sink { [weak self] _ in
                guard let self = self else { return }
                // Si ce n'est pas un chargement du disque, c'est l'utilisateur qui tape !
                if !self.isRemoteLoading {
                    self.lastLocalEditTime = Date()
                }
            }
            .store(in: &cancellables)
        
        // 2. DÉCLENCHEUR DE SAUVEGARDE (Retardé)
        $notes
            .debounce(for: 1.0, scheduler: RunLoop.main) // On attend 1s de pause
            .sink { [weak self] _ in
                self?.save()
            }
            .store(in: &cancellables)
    }
    
    deinit {
        NSFileCoordinator.removeFilePresenter(self)
    }
    
    // --- GESTION DOSSIER ---
    
    func pickFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = "Choisir ce dossier"
        if panel.runModal() == .OK, let url = panel.url {
            setStorageFolder(url)
        }
    }
    
    func setStorageFolder(_ url: URL) {
        do {
            let bookmark = try url.bookmarkData(options: .withSecurityScope, includingResourceValuesForKeys: nil, relativeTo: nil)
            UserDefaults.standard.set(bookmark, forKey: "storageFolderBookmark")
            if url.startAccessingSecurityScopedResource() {
                self.storageURL = url
                self.loadFromFolder()
            }
        } catch {
            print("Erreur bookmark : \(error)")
        }
    }
    
    private func restoreAccessToFolder() {
        guard let data = UserDefaults.standard.data(forKey: "storageFolderBookmark") else { return }
        var isStale = false
        do {
            let url = try URL(resolvingBookmarkData: data, options: .withSecurityScope, relativeTo: nil, bookmarkDataIsStale: &isStale)
            if url.startAccessingSecurityScopedResource() {
                self.storageURL = url
            }
        } catch {
            print("Erreur restauration : \(error)")
        }
    }
    
    // --- ACTIONS ---
    
    func addNote(after previousId: UUID? = nil) {
        lastLocalEditTime = Date() // Action utilisateur
        
        let baseTitle = "Nouvelle Note"
        let uniqueTitle = getUniqueTitle(base: baseTitle)
        let content = "# \(uniqueTitle)\n\n"
        let filename = "\(uniqueTitle).md"
        let newNote = Note(content: content, filename: filename)
        
        if let previousId = previousId, let index = notes.firstIndex(where: { $0.id == previousId }) {
            notes.insert(newNote, at: index + 1)
        } else {
            notes.append(newNote)
        }
        
        save() // Sauvegarde immédiate
    }
    
    private func getUniqueTitle(base: String) -> String {
        var title = base
        var counter = 1
        while isTitleTaken(title) {
            title = "\(base) \(counter)"
            counter += 1
        }
        return title
    }
    
    private func isTitleTaken(_ title: String) -> Bool {
        if notes.contains(where: { extractTitle(from: $0.content) == title }) { return true }
        if let folder = storageURL {
            let fileURL = folder.appendingPathComponent("\(title).md")
            if FileManager.default.fileExists(atPath: fileURL.path) { return true }
        }
        return false
    }
    
    func deleteNote(id: UUID) {
        lastLocalEditTime = Date() // Action utilisateur
        
        if let folder = storageURL, let note = notes.first(where: { $0.id == id }) {
            let fileURL = folder.appendingPathComponent(note.filename)
            let coordinator = NSFileCoordinator(filePresenter: self)
            var error: NSError?
            coordinator.coordinate(writingItemAt: fileURL, options: .forDeleting, error: &error) { url in
                try? FileManager.default.removeItem(at: url)
            }
        }
        notes.removeAll(where: { $0.id == id })
    }
    
    func archiveNote(id: UUID) {
        lastLocalEditTime = Date() // Action utilisateur
        
        if let folder = storageURL, let note = notes.first(where: { $0.id == id }) {
            let sourceURL = folder.appendingPathComponent(note.filename)
            let archiveFolder = folder.appendingPathComponent("Archive")
            let destinationURL = archiveFolder.appendingPathComponent(note.filename)
            
            let coordinator = NSFileCoordinator(filePresenter: self)
            var error: NSError?
            coordinator.coordinate(writingItemAt: sourceURL, options: .forMoving, error: &error) { url in
                do {
                    if !FileManager.default.fileExists(atPath: archiveFolder.path) {
                        try FileManager.default.createDirectory(at: archiveFolder, withIntermediateDirectories: true)
                    }
                    try FileManager.default.moveItem(at: url, to: destinationURL)
                } catch {
                    print("Erreur archive : \(error)")
                }
            }
        }
        notes.removeAll(where: { $0.id == id })
    }
    
    // --- LOAD / SAVE ---
    
    private func load() {
        if storageURL != nil { loadFromFolder() } else { loadFromUserDefaults() }
    }
    
    private func save() {
        if storageURL != nil { saveToFolder() } else { saveToUserDefaults() }
    }
    
    private func extractTitle(from content: String) -> String {
        let firstLine = content.components(separatedBy: .newlines).first ?? ""
        let title = firstLine.replacingOccurrences(of: "# ", with: "").trimmingCharacters(in: .whitespaces)
        let clean = title.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: "-")
        return clean.isEmpty ? "Sans titre" : clean
    }
    
    // Chargement intelligent
    func loadFromFolder() {
        guard let folder = storageURL else { return }
        
        // 🚨 VERROUILLAGE : On signale que c'est un chargement disque
        self.isRemoteLoading = true
        
        let coordinator = NSFileCoordinator(filePresenter: self)
        var error: NSError?
        coordinator.coordinate(readingItemAt: folder, options: [], error: &error) { url in
            do {
                let fileURLs = try FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: [.creationDateKey])
                let mdFiles = fileURLs.filter { $0.pathExtension == "md" }
                
                var newNotes: [Note] = []
                var hasChanges = false
                
                for fileURL in mdFiles {
                    guard let content = try? String(contentsOf: fileURL, encoding: .utf8) else { continue }
                    let fileName = fileURL.lastPathComponent
                    let attributes = try? FileManager.default.attributesOfItem(atPath: fileURL.path)
                    let creationDate = attributes?[.creationDate] as? Date ?? Date()
                    
                    if let existingIndex = self.notes.firstIndex(where: { $0.filename == fileName }) {
                        let existingNote = self.notes[existingIndex]
                        if existingNote.content != content {
                            var updated = existingNote
                            updated.content = content
                            newNotes.append(updated)
                            hasChanges = true
                        } else {
                            newNotes.append(existingNote)
                        }
                    } else {
                        let id = UUID()
                        newNotes.append(Note(id: id, content: content, createdAt: creationDate, filename: fileName))
                        hasChanges = true
                    }
                }
                
                if newNotes.count != self.notes.count { hasChanges = true }
                
                if hasChanges {
                    self.notes = newNotes.sorted(by: { $0.filename.localizedStandardCompare($1.filename) == .orderedAscending })
                }
            } catch {
                print("Erreur lecture : \(error)")
            }
        }
        
        // 🚨 DÉVERROUILLAGE : On relâche un peu après pour être sûr que les sinks sont passés
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            self.isRemoteLoading = false
        }
    }
    
    private func saveToFolder() {
        guard let folder = storageURL else { return }
        
        for i in notes.indices {
            let note = notes[i]
            let title = extractTitle(from: note.content)
            let newFilename = "\(title).md"
            let fileURL = folder.appendingPathComponent(note.filename.isEmpty ? newFilename : note.filename)
            
            // --- PROTECTION CONTRE L'ÉCRASEMENT ---
            // On vérifie la date de modification du fichier sur le disque.
            if let attributes = try? FileManager.default.attributesOfItem(atPath: fileURL.path),
               let fileModDate = attributes[.modificationDate] as? Date {
                
                // Si le fichier sur le disque est PLUS RÉCENT que la dernière fois que TU as tapé
                // C'est qu'Obsidian (ou autre) a écrit dedans entre temps.
                // ON NE SAUVEGARDE PAS (On refuse d'écraser le travail d'autrui).
                if fileModDate > lastLocalEditTime {
                    // print("🛑 Sauvegarde annulée : Le fichier disque est plus récent que l'édition locale.")
                    continue
                }
            }
            // --------------------------------------

            // Logique de renommage
            if !note.filename.isEmpty && note.filename != newFilename {
                let oldURL = folder.appendingPathComponent(note.filename)
                let newURL = folder.appendingPathComponent(newFilename)
                
                if !FileManager.default.fileExists(atPath: newURL.path) {
                    let coordinator = NSFileCoordinator(filePresenter: self)
                    var error: NSError?
                    coordinator.coordinate(writingItemAt: oldURL, options: .forMoving, error: &error) { url in
                        try? FileManager.default.moveItem(at: url, to: newURL)
                    }
                    notes[i].filename = newFilename
                    saveContent(note: notes[i], to: newURL)
                } else {
                    saveContent(note: note, to: oldURL)
                }
            } else {
                if notes[i].filename.isEmpty {
                    var finalName = newFilename
                    if FileManager.default.fileExists(atPath: folder.appendingPathComponent(finalName).path) {
                        finalName = "\(UUID().uuidString).md"
                    }
                    notes[i].filename = finalName
                }
                let targetURL = folder.appendingPathComponent(notes[i].filename)
                saveContent(note: notes[i], to: targetURL)
            }
        }
    }
    
    private func saveContent(note: Note, to url: URL) {
        // Smart Save : Si contenu identique, on ne touche pas
        if let existingContent = try? String(contentsOf: url, encoding: .utf8), existingContent == note.content {
            return
        }
        
        let coordinator = NSFileCoordinator(filePresenter: self)
        var error: NSError?
        coordinator.coordinate(writingItemAt: url, options: [], error: &error) { writingURL in
            do {
                try note.content.write(to: writingURL, atomically: true, encoding: .utf8)
            } catch {
                print("Erreur écriture : \(error)")
            }
        }
    }
    
    // --- LEGACY ---
    private func loadFromUserDefaults() {
        if let data = UserDefaults.standard.data(forKey: "savedNotes_v2"), let decoded = try? JSONDecoder().decode([Note].self, from: data) {
            notes = decoded
        } else {
            notes = [Note(content: "# Mon Mini Diary\n\nBienvenue !", filename: "Mon Mini Diary.md")]
        }
    }
    private func saveToUserDefaults() {
        if let encoded = try? JSONEncoder().encode(notes) {
            UserDefaults.standard.set(encoded, forKey: "savedNotes_v2")
        }
    }
}
