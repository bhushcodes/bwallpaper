import Foundation

@MainActor
public final class TodoStore: ObservableObject {
    @Published public private(set) var items: [TodoItem] = []
    @Published public var lastError: String?

    private let persistence: PersistenceService
    private let fileName = "todos.json"

    public init(persistence: PersistenceService = PersistenceService()) {
        self.persistence = persistence
        load()
    }

    public var pendingCount: Int {
        items.filter { !$0.isCompleted }.count
    }

    public func add(title: String) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        items.insert(TodoItem(title: trimmed), at: 0)
        save()
    }

    public func toggle(_ item: TodoItem) {
        guard let index = items.firstIndex(where: { $0.id == item.id }) else { return }
        items[index].isCompleted.toggle()
        save()
    }

    public func update(_ item: TodoItem, title: String) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let index = items.firstIndex(where: { $0.id == item.id }) else { return }
        items[index].title = trimmed
        save()
    }

    public func delete(_ item: TodoItem) {
        items.removeAll { $0.id == item.id }
        save()
    }

    public func clearCompleted() {
        items.removeAll { $0.isCompleted }
        save()
    }

    private func load() {
        let result = persistence.load([TodoItem].self, from: fileName) { [] }
        items = result.value
        if let warning = result.recoveryWarning {
            lastError = warning
        }
    }

    private func save() {
        do {
            try persistence.save(items, to: fileName)
            lastError = nil
        } catch {
            lastError = "Failed to save tasks: \(error.localizedDescription)"
        }
    }
}
