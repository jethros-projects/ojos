import OjosCore
import SwiftUI

struct SetupDetail: View {
    let model: SetupModel
    let setup: Setup
    let delete: () -> Void
    @Environment(\.colorScheme) private var scheme

    private var palette: SetupPalette { SetupPalette(scheme: scheme) }
    private var state: SetupState { model.state(of: setup) }
    private var connected: Bool { setup.id == model.live?.id }
    private var subtitle: String {
        if connected && model.busy { return "Checking displays…" }
        return state.sentence(connected: connected, automatic: setup.automatic)
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                Text(model.name(of: setup)).font(.system(size: 17, weight: .semibold)).lineLimit(1)
                    .accessibilityAddTraits(.isHeader)
                HStack(spacing: 6) {
                    if connected && model.busy {
                        ProgressView().controlSize(.mini)
                    } else if state == .problem {
                        Image(systemName: "exclamationmark.triangle").foregroundStyle(.orange)
                    } else {
                        Circle().fill(state == .match ? Color.green : state == .changed ? .orange : .secondary)
                            .frame(width: 7, height: 7)
                    }
                    Text(subtitle).font(.callout).foregroundStyle(state == .problem ? Color.orange : .secondary)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 94, alignment: .leading)
            .padding(.horizontal, 22)
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if state == .new || state == .changed || state == .problem {
                        let tint = state == .new ? palette.accent : .orange
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: 12) {
                                bannerText.frame(idealWidth: 310, maxWidth: .infinity, alignment: .leading)
                                actions
                            }
                            VStack(alignment: .leading, spacing: 8) { bannerText; actions }
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(tint.opacity(0.1), in: RoundedRectangle(cornerRadius: 13))
                        .overlay(RoundedRectangle(cornerRadius: 13).strokeBorder(tint.opacity(0.32), lineWidth: 0.5))
                    }
                    DisplayMap(setup: setup, live: connected ? model.live : nil, palette: palette,
                               move: model.move, align: model.align)
                        .padding(.horizontal, 12)
                        .background(palette.map, in: RoundedRectangle(cornerRadius: 14))
                    VStack(alignment: .leading, spacing: 6) {
                        Text(state == .new ? "Resolutions right now" : "Saved resolutions")
                            .fontWeight(.semibold).padding(.leading, 4)
                            .accessibilityAddTraits(.isHeader)
                        GroupBox {
                            ForEach(setup.displays) { display in
                                if display.id != setup.displays.first?.id {
                                    Rectangle().fill(palette.line).frame(height: 0.5)
                                }
                                picker(for: display).padding(.horizontal, 12).frame(minHeight: 42)
                            }
                        }
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        GroupBox {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Restore automatically")
                                    Text("Whenever these displays connect").font(.callout).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Toggle("Restore automatically", isOn: model.automatic(for: setup.id))
                                    .labelsHidden()
                                    .toggleStyle(.switch)
                                    .tint(palette.accent)
                                    .disabled(state == .new)
                            }
                            .padding(.horizontal, 12)
                            .frame(minHeight: 46)
                        }
                        Text(connected
                             ? "Pick a resolution. Ojos applies it and remembers it for this setup."
                             : "Changes here are used the next time these displays connect.")
                            .font(.callout).foregroundStyle(.secondary).padding(.horizontal, 4)
                    }
                    if state != .new {
                        Button("Delete This Setup", action: delete)
                            .buttonStyle(.bordered)
                            .frame(maxWidth: .infinity, alignment: .trailing)
                    }
                }
                .padding(.horizontal, 22)
                .padding(.top, 2)
                .padding(.bottom, 24)
            }
        }
        .groupBoxStyle(ResolutionGroup(palette: palette))
        .navigationTitle(model.name(of: setup))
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
                if let difference = setup.arrangementDifference(from: live) {
                    Text(difference).font(.callout)
                }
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
        HStack(spacing: 12) {
            Image(systemName: display.builtIn ? "laptopcomputer" : "display")
                .frame(width: 18)
            VStack(alignment: .leading) {
                Text(display.name).lineLimit(1)
                if display.offered == nil {
                    Text("Not available any more").font(.callout).foregroundStyle(.orange)
                } else if connected, let actual = model.live?[display.id], !display.mode.matches(actual.mode) {
                    Text("Right now \(actual.mode.title)").font(.callout).foregroundStyle(.orange)
                }
            }
            .padding(.vertical, 6)
            Spacer(minLength: 0)
            resolutionMenu(display).frame(maxWidth: 230, alignment: .trailing)
        }
    }

    private func resolutionMenu(_ display: Display) -> some View {
        let current = connected ? model.live?[display.id]?.mode : nil
        return Picker("Resolution for \(display.name)", selection: Binding(
            get: { display.offered ?? display.mode },
            set: { model.pick($0, display: display.id, in: setup.id) }
        )) {
            if display.offered == nil {
                Text("\(display.mode.title) (unavailable)").tag(display.mode).disabled(true)
            }
            ForEach(display.pickerModes(current: current), id: \.self) { choice in
                Text(display.pickerTitle(for: choice)).tag(choice)
            }
        }
        .pickerStyle(.menu)
        .labelsHidden()
    }
}

private struct ResolutionGroup: GroupBoxStyle {
    let palette: SetupPalette

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 13)
        VStack(spacing: 0) { configuration.content }
            .frame(maxWidth: .infinity)
            .background(palette.cell, in: shape)
            .overlay(shape.strokeBorder(palette.line, lineWidth: 0.5))
    }
}
