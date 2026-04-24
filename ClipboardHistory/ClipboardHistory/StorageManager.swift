import Foundation

class StorageManager {
    private let fileName = "clipboard_history.json"
    
    private var fileURL: URL? {
        let fileManager = FileManager.default
        guard let documentsDir = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return nil
        }
        
        let appDir = documentsDir.appendingPathComponent("ClipboardHistory")
        if !fileManager.fileExists(atPath: appDir.path) {
            do {
                try fileManager.createDirectory(at: appDir, withIntermediateDirectories: true, attributes: nil)
            } catch {
                print("Failed to create app directory: \(error)")
                return nil
            }
        }
        
        return appDir.appendingPathComponent(fileName)
    }
    
    func saveItems(_ items: [ClipboardItem]) {
        guard let fileURL = fileURL else { return }
        
        do {
            let data = try JSONEncoder().encode(items)
            try data.write(to: fileURL)
        } catch {
            print("Failed to save items: \(error)")
        }
    }
    
    func loadItems() -> [ClipboardItem] {
        guard let fileURL = fileURL else { return [] }
        
        do {
            let data = try Data(contentsOf: fileURL)
            return try JSONDecoder().decode([ClipboardItem].self, from: data)
        } catch {
            print("Failed to load items: \(error)")
            return []
        }
    }
}
