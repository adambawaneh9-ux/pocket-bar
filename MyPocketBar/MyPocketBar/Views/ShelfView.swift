import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct ShelfView: View {
    @EnvironmentObject var shelf: ShelfManager
    @State private var isTargeted = false
    @State private var copiedID: UUID?

    var body: some View {
        VStack(spacing: 8) {
            dropZone

            HStack {
                Button { shelf.stashClipboard() } label: { Label("Stash Clipboard", systemImage: "doc.on.clipboard") }
                Button { shelf.openPanel() } label: { Label("Add File...", systemImage: "plus") }
                Spacer()
            }
            .controlSize(.small)

            if shelf.items.isEmpty {
                Spacer()
                Text("Your shelf is empty").foregroundColor(.secondary).font(.callout)
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(spacing: 4) {
                        ForEach(shelf.sorted) { item in row(item) }
                    }
                }
            }

            HStack {
                Text("\(shelf.items.count) items").font(.caption2).foregroundColor(.secondary)
                Spacer()
                Button("Clear Unpinned") { shelf.clearUnpinned() }
                    .buttonStyle(.borderless).font(.caption)
                    .padding(4)
                    .contentShape(Rectangle())
            }
        }
        .padding(12)
    }

    private var dropZone: some View {
        RoundedRectangle(cornerRadius: 10)
            .strokeBorder(isTargeted ? Color.accentColor : Color.secondary.opacity(0.5),
                          style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
            .background(RoundedRectangle(cornerRadius: 10).fill(Color.accentColor.opacity(isTargeted ? 0.15 : 0.03)))
            .shadow(color: isTargeted ? Color.accentColor.opacity(0.6) : .clear, radius: 8)
            .frame(height: 70)
            .overlay(
                VStack(spacing: 4) {
                    Image(systemName: "tray.and.arrow.down.fill").font(.title3)
                    Text("Drop files, links, or text here").font(.caption)
                }
                .foregroundColor(isTargeted ? .accentColor : .secondary)
            )
            .onDrop(of: [.fileURL, .url, .utf8PlainText], isTargeted: $isTargeted) { providers in
                shelf.handleDrop(providers)
            }
            .animation(.easeInOut(duration: 0.15), value: isTargeted)
    }

    @ViewBuilder
    private func icon(_ item: ShelfItem) -> some View {
        switch item.kind {
        case .file:
            Image(nsImage: NSWorkspace.shared.icon(forFile: item.value)).resizable().frame(width: 22, height: 22)
        case .url:
            Image(systemName: "globe").frame(width: 22, height: 22).foregroundColor(.blue)
        case .text:
            Image(systemName: "doc.text").frame(width: 22, height: 22).foregroundColor(.secondary)
        }
    }

    private func row(_ item: ShelfItem) -> some View {
        HStack(spacing: 8) {
            icon(item)
            VStack(alignment: .leading, spacing: 1) {
                Text(item.title).font(.system(size: 12, weight: .medium)).lineLimit(1)
                Text(copiedID == item.id ? "Copied!" : item.subtitle)
                    .font(.caption2)
                    .foregroundColor(copiedID == item.id ? .green : .secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 4)
            Button {
                shelf.copy(item)
                copiedID = item.id
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { if copiedID == item.id { copiedID = nil } }
            } label: {
                Image(systemName: "doc.on.doc")
                    .padding(4)
                    .contentShape(Rectangle())
            }.help("Copy")
            if item.kind == .file {
                Button { shelf.reveal(item) } label: {
                    Image(systemName: "folder")
                        .padding(4)
                        .contentShape(Rectangle())
                }.help("Reveal in Finder")
            }
            Button { shelf.togglePin(item) } label: {
                Image(systemName: item.pinned ? "pin.fill" : "pin")
                    .foregroundColor(item.pinned ? .orange : .secondary)
                    .padding(4)
                    .contentShape(Rectangle())
            }.help(item.pinned ? "Unpin" : "Pin")
            Button { shelf.remove(item) } label: {
                Image(systemName: "xmark.circle")
                    .padding(4)
                    .contentShape(Rectangle())
            }.help("Remove")
        }
        .buttonStyle(.borderless)
        .padding(8)
        .background(Color.secondary.opacity(item.pinned ? 0.15 : 0.07))
        .cornerRadius(6)
        .contentShape(Rectangle())
        .onDrag { shelf.dragProvider(for: item) }
    }
}
