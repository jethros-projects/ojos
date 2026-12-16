import OjosCore
import SwiftUI

struct ContentView: View {
    @Bindable var model: SetupModel

    var body: some View {
        NavigationSplitView {
            List(selection: $model.selection) {
                Section("Connected now") {
                    if let current = model.current {
                        row(current, state: model.state(of: current))
                    }
                }
                Section("Other saved setups") {
                    if model.others.isEmpty {
                        Text("None yet. Plug in a monitor and save it.")
                            .font(.callout).foregroundStyle(.secondary)
                            .lineLimit(nil)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    ForEach(model.others) { setup in row(setup, state: .away) }
                }
            }
            .listStyle(.sidebar)
            .navigationSplitViewColumnWidth(min: 196, ideal: 236, max: 340)
            .onDeleteCommand {
                if let selected = model.selection, !model.busy, model.fileError == nil {
                    model.pendingDeletion = model.saved(selected)
                }
            }
        } detail: {
            if let error = model.fileError ?? model.displayError {
                ContentUnavailableView("Needs attention", systemImage: "exclamationmark.triangle",
                                       description: Text(error))
            } else if let setup = model.selected {
                SetupDetail(model: model, setup: setup) { model.pendingDeletion = setup }
                    .id(setup.id)
            }
        }
        .alert("Delete “\(model.pendingDeletion?.name ?? "")”?", isPresented: Binding(
            get: { model.pendingDeletion != nil }, set: { if !$0 { model.pendingDeletion = nil } }
        ), presenting: model.pendingDeletion) { target in
            Button("Cancel", role: .cancel) {}
            Button("Delete", role: .destructive) { model.delete(target.id) }
        } message: { _ in
            Text("Ojos stops restoring resolutions for this setup. Your displays stay as they are.")
        }
        .overlay(alignment: .bottom) {
            if let notice = model.notice, notice.action != .save {
                NoticeView(model: model, notice: notice).padding(.bottom, 18)
            }
        }
    }

    private func row(_ setup: Setup, state: SetupState) -> some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text(setup.name).lineLimit(1)
                Text(state.rawValue).font(.caption).foregroundStyle(.secondary)
            }
        } icon: {
            switch state {
            case .match: Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
            case .new: Image(systemName: "plus.circle.dashed")
            case .problem: Image(systemName: "exclamationmark.triangle").foregroundStyle(.orange)
            case .changed: Image(systemName: "arrow.triangle.2.circlepath").foregroundStyle(.orange)
            case .away:
                Image(systemName: setup.id == ["builtin"] ? "laptopcomputer" : "display")
                    .foregroundStyle(.secondary)
            }
        }
        .tag(setup.id)
        .contextMenu {
            if state == .new {
                Button("Save This Setup", action: model.saveCurrent)
                    .disabled(model.busy || model.fileError != nil)
            } else {
                Toggle("Restore Automatically", isOn: model.automatic(for: setup.id))
                    .disabled(model.busy || model.fileError != nil)
            }
            Divider()
            Button("Delete Setup…", role: .destructive) { model.pendingDeletion = setup }
                .disabled(state == .new || model.busy || model.fileError != nil)
        }
    }
}
