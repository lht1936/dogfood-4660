import Foundation
import Cocoa

class ClipboardManager: ObservableObject {
    @Published var items: [ClipboardItem] = []
    @Published var filteredItems: [ClipboardItem] = []
    @Published var favorites: [ClipboardItem] = []
    @Published var searchText: String = "" {
        didSet {
            filterItems()
        }
    }
    
    private let maxItems = 100
    private var lastChangeCount: Int = 0
    private var timer: Timer?
    private let storageManager = StorageManager()
    
    init() {
        items = storageManager.loadItems()
        favorites = items.filter { $0.isFavorite }
        filterItems()
        lastChangeCount = NSPasteboard.general.changeCount
        startMonitoring()
    }
    
    func startMonitoring() {
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            self?.checkClipboard()
        }
    }
    
    func stopMonitoring() {
        timer?.invalidate()
        timer = nil
    }
    
    private func checkClipboard() {
        let pasteboard = NSPasteboard.general
        let currentChangeCount = pasteboard.changeCount
        
        guard currentChangeCount != lastChangeCount else { return }
        
        lastChangeCount = currentChangeCount
        
        if let content = pasteboard.string(forType: .string) {
            if !content.isEmpty {
                addItem(content: content)
            }
        }
    }
    
    func addItem(content: String) {
        if let existingIndex = items.firstIndex(where: { $0.content == content }) {
            var existingItem = items[existingIndex]
            items.remove(at: existingIndex)
            
            if existingItem.isPinned {
                items.insert(existingItem, at: 0)
            } else {
                let newItem = ClipboardItem(content: content, isFavorite: existingItem.isFavorite)
                insertSorted(newItem)
            }
        } else {
            let newItem = ClipboardItem(content: content)
            insertSorted(newItem)
        }
        
        if items.count > maxItems {
            let nonPinnedItems = items.filter { !$0.isPinned }
            if nonPinnedItems.count > 0, let index = items.lastIndex(where: { !$0.isPinned }) {
                items.remove(at: index)
            }
        }
        
        saveItems()
        filterItems()
    }
    
    private func insertSorted(_ item: ClipboardItem) {
        if item.isPinned {
            let pinnedEnd = items.firstIndex { !$0.isPinned } ?? items.count
            items.insert(item, at: pinnedEnd)
        } else {
            items.insert(item, at: 0)
        }
    }
    
    func copyToClipboard(item: ClipboardItem) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(item.content, forType: .string)
        
        lastChangeCount = pasteboard.changeCount
    }
    
    func pinItem(item: ClipboardItem) {
        if let index = items.firstIndex(where: { $0.id == item.id }) {
            var updatedItem = items[index]
            updatedItem.isPinned.toggle()
            items.remove(at: index)
            insertSorted(updatedItem)
            saveItems()
            filterItems()
        }
    }
    
    func toggleFavorite(item: ClipboardItem) {
        if let index = items.firstIndex(where: { $0.id == item.id }) {
            items[index].isFavorite.toggle()
            favorites = items.filter { $0.isFavorite }
            saveItems()
            filterItems()
        }
    }
    
    func deleteItem(item: ClipboardItem) {
        items.removeAll { $0.id == item.id }
        favorites = items.filter { $0.isFavorite }
        saveItems()
        filterItems()
    }
    
    func clearAll() {
        items.removeAll()
        favorites.removeAll()
        saveItems()
        filterItems()
    }
    
    private func filterItems() {
        if searchText.isEmpty {
            filteredItems = items
        } else {
            filteredItems = items.filter { item in
                item.content.localizedCaseInsensitiveContains(searchText)
            }
        }
    }
    
    private func saveItems() {
        storageManager.saveItems(items)
    }
}
