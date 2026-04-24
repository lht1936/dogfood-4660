import Cocoa
import Combine

class ViewController: NSViewController {
    
    private let clipboardManager = ClipboardManager()
    private var cancellables = Set<AnyCancellable>()
    
    private let searchField: NSSearchField = {
        let field = NSSearchField()
        field.translatesAutoresizingMaskIntoConstraints = false
        field.placeholderString = "搜索剪贴板历史..."
        return field
    }()
    
    private let tableView: NSTableView = {
        let tableView = NSTableView()
        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.rowHeight = 60
        tableView.allowsMultipleSelection = false
        tableView.allowsEmptySelection = false
        return tableView
    }()
    
    private let clearButton: NSButton = {
        let button = NSButton(title: "清空所有", target: nil, action: nil)
        button.translatesAutoresizingMaskIntoConstraints = false
        button.bezelStyle = .rounded
        return button
    }()
    
    private let countLabel: NSTextField = {
        let label = NSTextField(labelWithString: "0 条记录")
        label.translatesAutoresizingMaskIntoConstraints = false
        label.font = NSFont.systemFont(ofSize: 12)
        label.textColor = .secondaryLabelColor
        return label
    }()
    
    private let contentColumn = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("ContentColumn"))
    private let actionColumn = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("ActionColumn"))
    
    override func loadView() {
        view = NSView()
        view.wantsLayer = true
    }
    
    override func viewDidLoad() {
        super.viewDidLoad()
        
        setupUI()
        setupConstraints()
        setupBindings()
    }
    
    private func setupUI() {
        contentColumn.title = "内容"
        contentColumn.width = 500
        contentColumn.minWidth = 300
        contentColumn.maxWidth = 1000
        
        actionColumn.title = "操作"
        actionColumn.width = 150
        actionColumn.minWidth = 100
        actionColumn.maxWidth = 200
        
        tableView.addTableColumn(contentColumn)
        tableView.addTableColumn(actionColumn)
        tableView.delegate = self
        tableView.dataSource = self
        
        tableView.target = self
        tableView.doubleAction = #selector(tableViewDoubleClicked(_:))
        
        searchField.delegate = self
        
        clearButton.target = self
        clearButton.action = #selector(clearAllAction(_:))
        
        view.addSubview(searchField)
        view.addSubview(clearButton)
        view.addSubview(tableView)
        view.addSubview(countLabel)
        
        updateCountLabel()
    }
    
    private func setupConstraints() {
        NSLayoutConstraint.activate([
            searchField.topAnchor.constraint(equalTo: view.topAnchor, constant: 20),
            searchField.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            searchField.trailingAnchor.constraint(equalTo: clearButton.leadingAnchor, constant: -12),
            
            clearButton.centerYAnchor.constraint(equalTo: searchField.centerYAnchor),
            clearButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            
            tableView.topAnchor.constraint(equalTo: searchField.bottomAnchor, constant: 12),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            tableView.bottomAnchor.constraint(equalTo: countLabel.topAnchor, constant: -12),
            
            countLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            countLabel.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -20)
        ])
    }
    
    private func setupBindings() {
        clipboardManager.$filteredItems
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.tableView.reloadData()
                self?.updateCountLabel()
            }
            .store(in: &cancellables)
        
        clipboardManager.$searchText
            .receive(on: DispatchQueue.main)
            .sink { [weak self] text in
                self?.searchField.stringValue = text
            }
            .store(in: &cancellables)
    }
    
    private func updateCountLabel() {
        countLabel.stringValue = "\(clipboardManager.filteredItems.count) 条记录"
    }
    
    @objc private func tableViewDoubleClicked(_ sender: Any) {
        let selectedRow = tableView.selectedRow
        guard selectedRow >= 0, selectedRow < clipboardManager.filteredItems.count else { return }
        
        let item = clipboardManager.filteredItems[selectedRow]
        clipboardManager.copyToClipboard(item: item)
        
        showNotification(message: "已复制到剪贴板", info: item.displayContent)
    }
    
    @objc private func clearAllAction(_ sender: Any) {
        let alert = NSAlert()
        alert.messageText = "确认清空所有记录？"
        alert.informativeText = "此操作无法撤销。"
        alert.addButton(withTitle: "取消")
        alert.addButton(withTitle: "清空")
        alert.alertStyle = .warning
        
        if alert.runModal() == .alertSecondButtonReturn {
            clipboardManager.clearAll()
        }
    }
    
    @objc private func pinButtonClicked(_ sender: NSButton) {
        let row = sender.tag
        guard row >= 0, row < clipboardManager.filteredItems.count else { return }
        
        let item = clipboardManager.filteredItems[row]
        clipboardManager.pinItem(item: item)
    }
    
    @objc private func favoriteButtonClicked(_ sender: NSButton) {
        let row = sender.tag
        guard row >= 0, row < clipboardManager.filteredItems.count else { return }
        
        let item = clipboardManager.filteredItems[row]
        clipboardManager.toggleFavorite(item: item)
    }
    
    @objc private func deleteButtonClicked(_ sender: NSButton) {
        let row = sender.tag
        guard row >= 0, row < clipboardManager.filteredItems.count else { return }
        
        let item = clipboardManager.filteredItems[row]
        clipboardManager.deleteItem(item: item)
    }
    
    private func showNotification(message: String, info: String) {
        let notification = NSUserNotification()
        notification.title = message
        notification.informativeText = info.count > 50 ? String(info.prefix(50)) + "..." : info
        NSUserNotificationCenter.default.deliver(notification)
    }
}

extension ViewController: NSTableViewDataSource, NSTableViewDelegate {
    func numberOfRows(in tableView: NSTableView) -> Int {
        return clipboardManager.filteredItems.count
    }
    
    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let item = clipboardManager.filteredItems[row]
        
        if tableColumn?.identifier == contentColumn.identifier {
            let cellIdentifier = NSUserInterfaceItemIdentifier("ContentCell")
            
            var cell = tableView.makeView(withIdentifier: cellIdentifier, owner: self) as? NSTableCellView
            if cell == nil {
                cell = NSTableCellView()
                cell?.identifier = cellIdentifier
                
                let contentLabel = NSTextField(labelWithString: "")
                contentLabel.font = NSFont.systemFont(ofSize: 13)
                contentLabel.textColor = .labelColor
                contentLabel.lineBreakMode = .byTruncatingTail
                contentLabel.translatesAutoresizingMaskIntoConstraints = false
                
                let timeLabel = NSTextField(labelWithString: "")
                timeLabel.font = NSFont.systemFont(ofSize: 11)
                timeLabel.textColor = .secondaryLabelColor
                timeLabel.translatesAutoresizingMaskIntoConstraints = false
                
                let stackView = NSStackView()
                stackView.orientation = .vertical
                stackView.alignment = .leading
                stackView.spacing = 2
                stackView.translatesAutoresizingMaskIntoConstraints = false
                stackView.addArrangedSubview(contentLabel)
                stackView.addArrangedSubview(timeLabel)
                
                cell?.addSubview(stackView)
                
                NSLayoutConstraint.activate([
                    stackView.leadingAnchor.constraint(equalTo: cell!.leadingAnchor, constant: 8),
                    stackView.trailingAnchor.constraint(equalTo: cell!.trailingAnchor, constant: -8),
                    stackView.centerYAnchor.constraint(equalTo: cell!.centerYAnchor)
                ])
                
                cell?.textField = contentLabel
            }
            
            if let contentLabel = cell?.textField {
                contentLabel.stringValue = item.displayContent
            }
            
            var badges: [String] = []
            if item.isPinned { badges.append("📌") }
            if item.isFavorite { badges.append("⭐") }
            
            if let stackView = cell?.subviews.first as? NSStackView,
               let timeLabel = stackView.arrangedSubviews.last as? NSTextField {
                let badgeText = badges.joined(separator: " ")
                timeLabel.stringValue = badgeText.isEmpty ? item.formattedTime : "\(badgeText) \(item.formattedTime)"
            }
            
            return cell
        } else if tableColumn?.identifier == actionColumn.identifier {
            let cellIdentifier = NSUserInterfaceItemIdentifier("ActionCell")
            
            var cell = tableView.makeView(withIdentifier: cellIdentifier, owner: self) as? NSTableCellView
            if cell == nil {
                cell = NSTableCellView()
                cell?.identifier = cellIdentifier
                
                let stackView = NSStackView()
                stackView.orientation = .horizontal
                stackView.spacing = 4
                stackView.translatesAutoresizingMaskIntoConstraints = false
                
                let pinButton = NSButton(title: "📌", target: self, action: #selector(pinButtonClicked(_:)))
                pinButton.bezelStyle = .rounded
                pinButton.font = NSFont.systemFont(ofSize: 12)
                pinButton.tag = 0
                
                let favoriteButton = NSButton(title: "⭐", target: self, action: #selector(favoriteButtonClicked(_:)))
                favoriteButton.bezelStyle = .rounded
                favoriteButton.font = NSFont.systemFont(ofSize: 12)
                favoriteButton.tag = 1
                
                let deleteButton = NSButton(title: "🗑️", target: self, action: #selector(deleteButtonClicked(_:)))
                deleteButton.bezelStyle = .rounded
                deleteButton.font = NSFont.systemFont(ofSize: 12)
                deleteButton.tag = 2
                
                stackView.addArrangedSubview(pinButton)
                stackView.addArrangedSubview(favoriteButton)
                stackView.addArrangedSubview(deleteButton)
                
                cell?.addSubview(stackView)
                
                NSLayoutConstraint.activate([
                    stackView.centerYAnchor.constraint(equalTo: cell!.centerYAnchor),
                    stackView.trailingAnchor.constraint(equalTo: cell!.trailingAnchor, constant: -4)
                ])
            }
            
            if let stackView = cell?.subviews.first as? NSStackView {
                for button in stackView.arrangedSubviews {
                    if let button = button as? NSButton {
                        button.tag = row
                    }
                }
            }
            
            return cell
        }
        
        return nil
    }
    
    func tableViewSelectionDidChange(_ notification: Notification) {
    }
}

extension ViewController: NSSearchFieldDelegate {
    func controlTextDidChange(_ obj: Notification) {
        clipboardManager.searchText = searchField.stringValue
    }
}
