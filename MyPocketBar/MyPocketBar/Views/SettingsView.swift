import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var slots: ToolSlotsStore
    @EnvironmentObject var auth: AuthSessionStore
    @State private var editingSlot = 0
    @State private var confirmingDelete = false
    @State private var isDeleting = false
    @State private var deleteError: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            accountSection

            Divider()

            Text("Choose the 3 tools that appear in the tab bar.")
                .font(.caption)
                .foregroundColor(.secondary)

            HStack(spacing: 6) {
                ForEach(0..<3, id: \.self) { index in
                    slotButton(index)
                }
            }

            Text("Tab \(editingSlot + 1)")
                .font(.caption.bold())
                .foregroundColor(.secondary)

            ScrollView {
                LazyVStack(spacing: 4) {
                    ForEach(PocketTool.allCases) { tool in
                        toolRow(tool)
                    }
                }
            }

            Button("Reset to Defaults") {
                slots.resetToDefaults()
                editingSlot = 0
            }
            .buttonStyle(.borderless)
            .font(.caption)
            .padding(4)
            .contentShape(Rectangle())
        }
        .padding(12)
    }

    private var accountSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Account")
                        .font(.caption.bold())
                        .foregroundColor(.secondary)
                    Text(auth.email.isEmpty ? "Signed in" : auth.email)
                        .font(.system(size: 12, weight: .medium))
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                Button(signOutTitle) {
                    Task { await auth.signOut() }
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(auth.isBusy)
            }

            if confirmingDelete {
                Text("This permanently deletes your MyPocketBar account. This cannot be undone.")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 8) {
                    Button("Cancel") {
                        confirmingDelete = false
                        deleteError = nil
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(auth.isBusy)

                    Button(isDeleting ? "Deleting…" : "Delete Account", role: .destructive) {
                        Task { await deleteAccount() }
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(auth.isBusy)
                }
            } else {
                Button("Delete Account", role: .destructive) {
                    deleteError = nil
                    confirmingDelete = true
                }
                .buttonStyle(.borderless)
                .font(.caption)
                .foregroundColor(.red)
                .padding(4)
                .contentShape(Rectangle())
                .disabled(auth.isBusy)
            }

            if let deleteError {
                Text(deleteError)
                    .font(.caption)
                    .foregroundColor(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(8)
        .background(Color.secondary.opacity(0.08))
        .cornerRadius(6)
    }

    private var signOutTitle: String {
        if auth.isBusy && !isDeleting {
            return "Signing Out…"
        }
        return "Sign Out"
    }

    private func deleteAccount() async {
        deleteError = nil
        isDeleting = true
        defer { isDeleting = false }
        do {
            try await auth.deleteAccount()
        } catch {
            deleteError = error.localizedDescription
        }
    }

    private func slotButton(_ index: Int) -> some View {
        let tool = slots.tool(at: index)
        let selected = editingSlot == index
        return Button {
            editingSlot = index
        } label: {
            VStack(spacing: 3) {
                Text("Tab \(index + 1)")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                Image(systemName: tool.icon)
                    .font(.system(size: 13))
                Text(tool.tabTitle)
                    .font(.system(size: 11, weight: .medium))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .background(Color.secondary.opacity(selected ? 0.16 : 0.07))
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(selected ? Color.accentColor.opacity(0.7) : Color.clear, lineWidth: 1)
            )
            .cornerRadius(6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func toolRow(_ tool: PocketTool) -> some View {
        let assignedSlot = slots.slots.firstIndex(of: tool)
        let isCurrent = slots.tool(at: editingSlot) == tool
        return Button {
            slots.assign(tool, to: editingSlot)
        } label: {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: tool.icon)
                    .frame(width: 18)
                    .foregroundColor(.secondary)
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 6) {
                        Text(tool.shortName)
                            .font(.system(size: 12, weight: .medium))
                        if let assignedSlot {
                            Text("Tab \(assignedSlot + 1)")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                    }
                    Text(tool.summary)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                }
                Spacer(minLength: 4)
                if isCurrent {
                    Image(systemName: "checkmark")
                        .font(.caption)
                        .foregroundColor(.accentColor)
                }
            }
            .padding(8)
            .background(Color.secondary.opacity(isCurrent ? 0.14 : 0.07))
            .cornerRadius(6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
