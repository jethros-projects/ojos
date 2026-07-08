import Foundation

struct LegacyWatcherConfig: Decodable {
    var externalDisplay: DisplayMatcher
    var targetMode: DisplayModeMatcher
}

final class AutomationRepository {
    func load(seedingWith displays: [DisplaySnapshot]) -> [DisplayAutomation] {
        for url in [AppPaths.automationsURL, AppPaths.legacyAutomationsURL] {
            if let data = FileManager.default.contents(atPath: url.path),
               let automations = try? JSONDecoder.appDecoder.decode([DisplayAutomation].self, from: data) {
                return automations
            }
        }

        return seedAutomations(from: displays)
    }

    func save(_ automations: [DisplayAutomation]) throws {
        try FileManager.default.createDirectory(
            at: AppPaths.configDirectory,
            withIntermediateDirectories: true
        )

        let data = try JSONEncoder.appEncoder.encode(automations)
        try data.write(to: AppPaths.automationsURL, options: [.atomic])
    }

    private func seedAutomations(from displays: [DisplaySnapshot]) -> [DisplayAutomation] {
        guard let external = displays.first(where: { !$0.builtIn }),
              let builtIn = displays.first(where: { $0.builtIn }),
              let externalMode = external.currentMode,
              let builtInMode = legacyBuiltInMode() ?? builtIn.currentMode?.matcher
        else {
            return []
        }

        let now = Date()
        let trigger = legacyTrigger() ?? external.matcher

        return [
            DisplayAutomation(
                id: UUID(),
                name: "\(trigger.displayName ?? external.displayName) setup",
                isEnabled: true,
                trigger: trigger,
                assignments: [
                    ResolutionAssignment(
                        id: UUID(),
                        target: .triggerDisplay,
                        mode: externalMode.matcher
                    ),
                    ResolutionAssignment(
                        id: UUID(),
                        target: .builtInDisplay,
                        mode: builtInMode
                    )
                ],
                createdAt: now,
                updatedAt: now
            )
        ]
    }

    private func legacyTrigger() -> DisplayMatcher? {
        legacyConfig()?.externalDisplay
    }

    private func legacyBuiltInMode() -> DisplayModeMatcher? {
        legacyConfig()?.targetMode
    }

    private func legacyConfig() -> LegacyWatcherConfig? {
        guard let data = FileManager.default.contents(atPath: AppPaths.legacyWatcherURL.path) else {
            return nil
        }

        return try? JSONDecoder.appDecoder.decode(LegacyWatcherConfig.self, from: data)
    }
}

private extension JSONEncoder {
    static var appEncoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }
}

private extension JSONDecoder {
    static var appDecoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
