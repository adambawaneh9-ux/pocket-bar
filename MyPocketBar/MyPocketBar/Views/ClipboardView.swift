import SwiftUI

struct ClipboardView: View {
    @EnvironmentObject var clipboard: ClipboardManager
    @State private var query = ""
    @State private var copiedID: UUID?

    private var filtered: [ClipItem] {
        let q = query.trimmingCharacters(in: .whitespaces)
        return q.isEmpty ? clipboard.sorted : clipboard.sorted.filter { $0.text.localizedCaseInsensitiveContains(q) }
    }

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Image(systemName: "magnifyingglass").foregroundColor(.secondary)
                TextField("Search clipboard", text: $query).textFieldStyle(.plain)
            }
            .padding(6)
            .background(Color.secondary.opacity(0.1))
            .cornerRadius(6)

            if clipboard.showAutoCleaned {
                Label("Auto-cleaned URL", systemImage: "wand.and.stars")
                    .font(.caption)
                    .foregroundColor(.green)
                    .transition(.opacity)
            }

            if filtered.isEmpty {
                Spacer()
                Text(clipboard.items.isEmpty ? "Copy some text to see it here" : "No matches")
                    .foregroundColor(.secondary).font(.callout)
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(spacing: 4) {
                        ForEach(filtered) { item in row(item) }
                    }
                }
            }

            HStack {
                Text("\(clipboard.items.count) items").font(.caption2).foregroundColor(.secondary)
                Spacer()
                Button("Clear History") { clipboard.clearUnpinned() }
                    .buttonStyle(.borderless).font(.caption)
                    .padding(4)
                    .contentShape(Rectangle())
            }
        }
        .padding(12)
        .animation(.easeInOut(duration: 0.2), value: clipboard.showAutoCleaned)
    }

    private func row(_ item: ClipItem) -> some View {
        HStack(alignment: .top, spacing: 6) {
            Text(item.text.trimmingCharacters(in: .whitespacesAndNewlines))
                .lineLimit(2)
                .font(.system(size: 12))
                .frame(maxWidth: .infinity, alignment: .leading)
            if copiedID == item.id {
                Text("Copied!").font(.caption2).foregroundColor(.green)
            }
            Button { clipboard.togglePin(item) } label: {
                Image(systemName: item.pinned ? "pin.fill" : "pin")
                    .foregroundColor(item.pinned ? .orange : .secondary)
                    .padding(4)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .help(item.pinned ? "Unpin" : "Pin")
        }
        .padding(8)
        .background(Color.secondary.opacity(item.pinned ? 0.15 : 0.07))
        .cornerRadius(6)
        .contentShape(Rectangle())
        .onTapGesture {
            clipboard.copy(item)
            copiedID = item.id
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                if copiedID == item.id { copiedID = nil }
            }
        }
        .contextMenu {
            Button("Copy") { clipboard.copy(item) }
            Button(item.pinned ? "Unpin" : "Pin") { clipboard.togglePin(item) }
            Button("Delete") { clipboard.delete(item) }
        }
    }
}
