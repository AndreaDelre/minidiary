import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var notesManager: NotesManager
    
    var body: some View {
        Form {
            Section(header: Text("Stockage des Notes")) {
                Text("Choisissez un dossier pour sauvegarder vos notes au format Markdown (.md).")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .padding(.bottom, 5)
                
                HStack {
                    if let url = notesManager.storageURL {
                        Image(systemName: "folder.fill")
                        Text(url.path)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    } else {
                        Image(systemName: "internaldrive.fill")
                        Text("Stockage interne (Défaut)")
                            .foregroundColor(.secondary)
                    }
                    
                    Spacer()
                    
                    Button("Choisir un dossier...") {
                        notesManager.pickFolder()
                    }
                }
                .padding()
                .background(Color(NSColor.controlBackgroundColor))
                .cornerRadius(8)
            }
            
            Section {
                Text("minidiary v1.0.0")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding()
        .frame(width: 500, height: 200)
    }
}
