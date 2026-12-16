import OjosCore
import SwiftUI

struct ContentView: View {
    private enum SidebarFocus: Hashable {
        case list
        case editor
    }

    @Bindable var model: SetupModel
    @Environment(\.colorScheme) private var scheme
    @FocusState private var focus: SidebarFocus?
    private var palette: SetupPalette { SetupPalette(scheme: scheme) }

    var body: some View {
        HStack(spacing: 0) {
            sidebar
                .frame(width: 236)
                .padding(8)
            if let error = model.fileError ?? model.displayError {
                ContentUnavailableView("Needs attention", systemImage: "exclamationmark.triangle",
                                       description: Text(error))
            } else if let setup = model.selected {
                SetupDetail(model: model, setup: setup) { model.pendingDeletion = setup }
                    .id(setup.id)
            }
        }
        .background {
            RadialGradient(colors: [palette.accent.opacity(0.055), .clear],
                           center: .topLeading, startRadius: 0, endRadius: 440)
                .background(palette.window)
        }
        .ignoresSafeArea(.container, edges: .top)
        .alert("Delete “\(model.pendingDeletion.map(model.name) ?? "")”?", isPresented: Binding(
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

    private var sidebar: some View {
        ScrollViewReader { proxy in
            ScrollView {
                rows
            }
            .onChange(of: model.selection) { _, id in
                if let id { proxy.scrollTo(id) }
            }
        }
        .focusable(model.renaming == nil, interactions: .edit)
        .focusEffectDisabled()
        .focused($focus, equals: .list)
        .onKeyPress(.return) {
            guard focus == .list, let selected = model.selected else { return .ignored }
            model.beginRename(selected)
            if model.renaming != nil { focus = nil }
            return .handled
        }
        .onMoveCommand { direction in
            guard focus == .list, direction == .up || direction == .down else { return }
            let ids = [model.current?.id].compactMap { $0 } + model.others.map(\.id)
            guard let index = ids.firstIndex(where: { $0 == model.selection }) else { return }
            let next = index + (direction == .up ? -1 : 1)
            if ids.indices.contains(next) { model.selection = ids[next] }
        }
        .onDeleteCommand {
            if focus == .list, let selected = model.selection, !model.busy, model.fileError == nil {
                model.pendingDeletion = model.saved(selected)
            }
        }
        .padding(.top, 43)
        .background {
            let shape = RoundedRectangle(cornerRadius: 16)
            Group {
                if #available(macOS 26, *) {
                    Color.clear.glassEffect(.regular, in: shape)
                } else {
                    shape.fill(.regularMaterial)
                }
            }
            .overlay(shape.fill(scheme == .dark ? Color.black.opacity(0.15) : .clear))
            .overlay(shape.fill(LinearGradient(colors: [palette.accent.opacity(0.09), .clear],
                                               startPoint: .top, endPoint: .center)))
            .overlay(shape.strokeBorder(.white.opacity(scheme == .dark ? 0.16 : 0.85), lineWidth: 0.5))
            .shadow(color: .black.opacity(0.1), radius: 11, y: 6)
        }
    }

    private var rows: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let current = model.current {
                heading("Connected now")
                row(current, state: model.state(of: current)).id(current.id)
            }
            if !model.others.isEmpty {
                heading("Other saved setups").padding(.top, 12)
                ForEach(model.others) { setup in row(setup, state: .away) }
            }
        }
        .padding(.horizontal, 8)
        .padding(.bottom, 10)
    }

    private func heading(_ text: String) -> some View {
        Text(text).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            .padding(.horizontal, 8).padding(.bottom, 4)
            .accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder private func row(_ setup: Setup, state: SetupState) -> some View {
        if model.renaming == setup.id {
            TextField("Setup name", text: $model.nameDraft, prompt: Text(setup.name))
                .textFieldStyle(.roundedBorder)
                .padding(.horizontal, 8)
                .frame(height: 44)
                .focused($focus, equals: .editor)
                .task {
                    await Task.yield()
                    if model.renaming == setup.id { focus = .editor }
                }
                .onSubmit {
                    model.finishRename()
                    focus = .list
                }
                .onExitCommand {
                    model.renaming = nil
                    focus = .list
                }
                .onChange(of: focus) { old, new in
                    if old == .editor, new != .editor, model.renaming == setup.id { model.finishRename() }
                }
        } else {
            setupButton(setup, state: state)
        }
    }

    private func setupButton(_ setup: Setup, state: SetupState) -> some View {
        let selected = setup.id == model.selection
        return Button {
            model.selection = setup.id
            focus = .list
        } label: {
            HStack(spacing: 9) {
                Group {
                    switch state {
                    case .match: Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                    case .new: Image(systemName: "plus.circle.dashed").foregroundStyle(palette.accent)
                    case .problem: Image(systemName: "exclamationmark.triangle").foregroundStyle(.orange)
                    case .changed: Image(systemName: "arrow.triangle.2.circlepath").foregroundStyle(.orange)
                    case .away:
                        Image(systemName: setup.id == ["builtin"] ? "laptopcomputer" : "display")
                            .foregroundStyle(.secondary)
                    }
                }.frame(width: 16)
                VStack(alignment: .leading, spacing: 2) {
                    Text(model.name(of: setup)).lineLimit(1)
                    Text(state.rawValue).font(.caption).foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .background(selected ? palette.selection : .clear, in: RoundedRectangle(cornerRadius: 10))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .contextMenu {
            RenameButton()
                .disabled(model.busy || model.fileError != nil)
            if state == .new {
                Button("Save This Setup", action: model.saveCurrent)
                    .disabled(model.busy || model.fileError != nil)
            } else {
                Toggle("Restore Automatically", isOn: model.automatic(for: setup.id))
                    .disabled(model.busy || model.fileError != nil)
            }
            Divider()
            Button("Delete Setup", role: .destructive) { model.pendingDeletion = setup }
                .disabled(state == .new || model.busy || model.fileError != nil)
        }
        .renameAction { model.beginRename(setup) }
    }
}

extension SetupModel {
    func automatic(for id: Setup.ID) -> Binding<Bool> {
        Binding(get: { self.saved(id)?.automatic ?? false }, set: { self.setAutomatic($0, for: id) })
    }
}
