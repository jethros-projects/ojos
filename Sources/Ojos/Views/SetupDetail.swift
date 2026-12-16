import OjosCore
import SwiftUI

struct SetupDetail: View {
    let model: SetupModel
    let setup: Setup
    let delete: () -> Void

    private var state: SetupState { model.state(of: setup) }
    private var connected: Bool { setup.id == model.live?.id }
    private var subtitle: String {
        if connected && model.busy { return "Checking displays…" }
        return state.sentence(connected: connected, automatic: setup.automatic)
    }

    var body: some View {
        Form {
            if state == .new || state == .changed || state == .problem {
                Section {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 12) {
                            bannerText.frame(idealWidth: 310, maxWidth: .infinity, alignment: .leading)
                            actions
                        }
                        VStack(alignment: .leading, spacing: 8) { bannerText; actions }
                    }
                    .padding(.vertical, 4)
                    .listRowBackground((state == .new ? Color.accentColor : .orange).opacity(0.09))
                }
            }
            Section {
                DisplayMap(setup: setup, live: connected ? model.live : nil)
                    .listRowBackground(Color.secondary.opacity(0.07))
            }
            Section(state == .new ? "Resolutions right now" : "Saved resolutions") {
                ForEach(setup.displays) { display in
                    picker(for: display)
                }
            }
            Section {
                Toggle(isOn: model.automatic(for: setup.id)) {
                    Text("Restore automatically")
                    Text("Whenever these displays connect")
                }
                .toggleStyle(.switch)
                .disabled(state == .new)
            } footer: {
                VStack(alignment: .leading, spacing: 14) {
                    Text(connected
                         ? "Pick a resolution here or from the menu bar. Ojos applies it and remembers it for this setup."
                         : "Changes here are used the next time these displays connect.")
                    if state != .new {
                        Button("Delete This Setup…", action: delete)
                            .buttonStyle(.bordered)
                            .frame(maxWidth: .infinity, alignment: .trailing)
                    }
                }
            }
        }
        .formStyle(.grouped)
        .contentMargins(.top, 24, for: .scrollContent)
        .navigationTitle(setup.name)
        .navigationSubtitle(subtitle)
        .disabled(model.busy)
    }

    private var bannerText: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let display = setup.unavailable {
                Text("\(display.shortName) no longer offers \(display.mode.resolution)").bold()
                Text(connected ? "Choose another resolution below, or save what the displays are using now."
                     : "Choose another resolution below.").font(.callout)
            } else if state == .new {
                Text("Ojos hasn’t saved this setup yet").bold()
                Text("Save it, and these resolutions come back every time these displays connect.").font(.callout)
            } else if let live = model.live {
                Text("Your displays have changed since you saved this setup").bold()
                ForEach(setup.differences(from: live)) { display in
                    if let actual = live[display.id] {
                        let sameSize = actual.mode.resolution == display.mode.resolution
                        let now = sameSize ? actual.mode.title : actual.mode.resolution
                        let saved = sameSize ? display.mode.title : display.mode.resolution
                        Text("\(display.shortName) is at \(now), saved as \(saved).")
                            .font(.callout).monospacedDigit()
                    }
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private var actions: some View {
        if connected {
            HStack {
                if state == .new {
                    Button("Save This Setup", action: model.saveCurrent).buttonStyle(.borderedProminent)
                } else {
                    if state == .changed {
                        Button("Restore Saved", action: model.restore).buttonStyle(.borderedProminent)
                    }
                    Button("Save Current", action: model.saveCurrent).buttonStyle(.bordered)
                }
            }
            .fixedSize()
        }
    }

    private func picker(for display: Display) -> some View {
        Picker(selection: Binding(
            get: { display.offered ?? display.mode },
            set: { model.pick($0, display: display.id, in: setup.id) }
        )) {
            if display.offered == nil {
                Text("\(display.mode.title) (unavailable)").tag(display.mode).disabled(true)
            }
            ForEach(display.choices, id: \.self) { choice in
                Text(choice.title + (display.defaultMode == choice ? " (Default)" : "")).tag(choice)
            }
        } label: {
            Label {
                VStack(alignment: .leading) {
                    Text(display.name).lineLimit(1)
                    if display.offered == nil {
                        Text("Not available any more").font(.callout).foregroundStyle(.orange)
                    } else if connected, let actual = model.live?[display.id], !display.mode.matches(actual.mode) {
                        Text("Right now \(actual.mode.title)").font(.callout).foregroundStyle(.orange)
                    }
                }
            } icon: {
                Image(systemName: display.builtIn ? "laptopcomputer" : "display")
            }
        }
        .pickerStyle(.menu)
        .accessibilityLabel("Resolution for \(display.name)")
    }
}

private struct DisplayMap: View {
    let setup: Setup
    let live: Setup?
    private var screens: [Display] { (live ?? setup).displays }
    private var caption: String { live == nil ? "As saved" : "Right now" }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(caption).font(.caption.bold()).foregroundStyle(.secondary)
            GeometryReader { bounds in
                let width = screens.reduce(0.0) { $0 + CGFloat($1.mode.width) }
                let height = screens.map { CGFloat($0.mode.height) }.max() ?? 1
                let gap = min(16, bounds.size.width / CGFloat(screens.count * 4))
                let available = bounds.size.width * 0.9 - gap * CGFloat(screens.count - 1)
                let scale = min(available / width, 92 / height)
                HStack(alignment: .bottom, spacing: gap) {
                    ForEach(screens) { screen in
                        let w = CGFloat(screen.mode.width) * scale
                        VStack(spacing: 7) {
                            diagram(screen, width: w)
                                .frame(width: w, height: CGFloat(screen.mode.height) * scale)
                            Text(screen.shortName).foregroundStyle(.secondary).lineLimit(1)
                        }
                        .frame(width: w)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(height: 114)
        }
        .font(.caption)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(caption + ": " + screens.map { "\($0.name) at \($0.mode.resolution)" }.joined(separator: ", "))
    }

    private func diagram(_ display: Display, width: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: 7)
        let changed = setup[display.id]?.mode.matches(display.mode) == false
        return ZStack {
            if live == nil {
                shape.strokeBorder(.secondary.opacity(0.5), style: StrokeStyle(lineWidth: 1.5, dash: [4]))
            } else {
                shape.fill(LinearGradient(colors: [.blue.opacity(0.7), .purple.opacity(0.6)],
                                          startPoint: .topLeading, endPoint: .bottomTrailing))
                    .shadow(color: changed ? .orange : .black.opacity(0.2), radius: 4, y: 2)
            }
            Text(width < 64 ? "\(display.mode.width)" : display.mode.resolution)
                .bold().lineLimit(1).minimumScaleFactor(0.6)
                .foregroundStyle(live == nil ? Color.secondary : .white)
        }
    }
}
