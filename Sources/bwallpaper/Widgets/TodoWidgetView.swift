import SwiftUI
import bwallpaperCore

public struct TodoWidgetView: View {
    @ObservedObject var store: TodoStore
    let config: WidgetConfig
    let onDragEnded: (CGPoint, UInt32?) -> Void
    let onResizeEnded: (CGSize, CGPoint, UInt32?) -> Void

    private struct LocalTodoUIState {
        var newTaskTitle: String = ""
        var editingID: UUID?
        var editingTitle: String = ""
        var hideCompleted: Bool = false
    }

    @StateObject private var ui = ViewState(LocalTodoUIState())

    public var body: some View {
        WidgetContainer(
            config: config,
            title: "Tasks · \(store.pendingCount) pending",
            isResizable: true,
            minSize: CGSize(width: 210, height: 160),
            onDragEnded: onDragEnded,
            onResizeEnded: onResizeEnded
        ) {
            VStack(spacing: 8) {
                HStack(spacing: 6) {
                    TextField("Add task...", text: $ui.value.newTaskTitle)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(Color.white.opacity(0.08))
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                        .onSubmit(addTask)

                    Button(action: addTask) {
                        Image(systemName: "plus")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.black)
                            .frame(width: 24, height: 24)
                            .background(Color.white.opacity(ui.value.newTaskTitle.trimmingCharacters(in: .whitespaces).isEmpty ? 0.35 : 0.95))
                            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .disabled(ui.value.newTaskTitle.trimmingCharacters(in: .whitespaces).isEmpty)
                }

                let visibleItems = ui.value.hideCompleted ? store.items.filter { !$0.isCompleted } : store.items

                if visibleItems.isEmpty {
                    Spacer()
                    Text(store.items.isEmpty ? "No tasks yet" : "All tasks completed")
                        .font(.system(size: 12))
                        .foregroundStyle(.white.opacity(0.45))
                        .frame(maxWidth: .infinity, alignment: .center)
                    Spacer()
                } else {
                    ScrollView {
                        LazyVStack(spacing: 5) {
                            ForEach(visibleItems) { item in
                                todoRow(item)
                            }
                        }
                    }
                }

                if store.items.contains(where: { $0.isCompleted }) {
                    HStack(spacing: 10) {
                        Button(ui.value.hideCompleted ? "Show Done" : "Hide Done") {
                            ui.value.hideCompleted.toggle()
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.55))

                        Spacer()

                        Button("Clear Done") {
                            store.clearCompleted()
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.55))
                    }
                    .padding(.top, 2)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        }
    }

    @ViewBuilder
    private func todoRow(_ item: TodoItem) -> some View {
        HStack(spacing: 8) {
            Button(action: { store.toggle(item) }) {
                Image(systemName: item.isCompleted ? "checkmark.square.fill" : "square")
                    .font(.system(size: 13))
                    .foregroundStyle(item.isCompleted ? .white.opacity(0.55) : .white.opacity(0.9))
            }
            .buttonStyle(.plain)

            if ui.value.editingID == item.id {
                TextField("Task", text: $ui.value.editingTitle)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
                    .foregroundStyle(.white)
                    .onSubmit {
                        store.update(item, title: ui.value.editingTitle)
                        ui.value.editingID = nil
                    }
            } else {
                Text(item.title)
                    .font(.system(size: 12))
                    .foregroundStyle(item.isCompleted ? .white.opacity(0.42) : .white.opacity(0.92))
                    .strikethrough(item.isCompleted)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                    .onTapGesture(count: 2) {
                        ui.value.editingID = item.id
                        ui.value.editingTitle = item.title
                    }
            }

            Button(action: { store.delete(item) }) {
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.4))
            }
            .buttonStyle(.plain)
            .help("Delete task")
        }
        .padding(.vertical, 3)
        .padding(.horizontal, 4)
    }

    private func addTask() {
        store.add(title: ui.value.newTaskTitle)
        ui.value.newTaskTitle = ""
    }
}
