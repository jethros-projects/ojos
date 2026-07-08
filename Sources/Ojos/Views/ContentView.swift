import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        NavigationSplitView {
            SidebarView()
                .environmentObject(model)
        } detail: {
            if let selectedID = model.selectedAutomationID,
               let binding = automationBinding(for: selectedID) {
                AutomationDetailView(automation: binding)
                    .environmentObject(model)
            } else {
                EmptyStateView()
            }
        }
        .toolbar {
            ToolbarItemGroup {
                Button {
                    model.addAutomation()
                } label: {
                    Label("Add Automation", systemImage: "plus")
                }
                .help("Add automation")

                Button {
                    model.deleteSelectedAutomation()
                } label: {
                    Label("Delete Automation", systemImage: "trash")
                }
                .disabled(model.selectedAutomationID == nil)
                .help("Delete selected automation")

                Spacer()

                Button {
                    model.refreshDisplays()
                } label: {
                    Label("Refresh Displays", systemImage: "arrow.clockwise")
                }
                .help("Refresh connected displays")

                Button {
                    model.applyAutomations(reason: "toolbar")
                } label: {
                    Label("Apply Now", systemImage: "play.fill")
                }
                .help("Apply matching automations now")
            }
        }
    }

    private func automationBinding(for id: UUID) -> Binding<DisplayAutomation>? {
        guard model.automation(id: id) != nil else { return nil }

        return Binding(
            get: { model.automation(id: id)! },
            set: { model.updateAutomation($0) }
        )
    }
}

private struct EmptyStateView: View {
    var body: some View {
        ContentUnavailableView {
            Label("No Automation Selected", systemImage: "display.2")
        } description: {
            Text("Add an automation or select one from the sidebar.")
        }
    }
}
