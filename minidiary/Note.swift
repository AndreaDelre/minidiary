import Foundation

struct Note: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var content: String
    var createdAt: Date = Date()
    var filename: String = "" // Nouveau : on stocke le nom du fichier lié
}
