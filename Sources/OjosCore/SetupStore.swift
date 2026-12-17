import Foundation

package struct OjosError: LocalizedError {
    package let errorDescription: String?
    package init(_ message: String) { errorDescription = message }
}

struct LegacyRule: Codable, Equatable {
    struct Trigger: Codable, Equatable {
        let builtIn: Bool?
        let main: Bool?
        let vendor: UInt32?
        let model: UInt32?
        let serial: UInt32?
        let displayName: String?

        func matches(_ display: Display) -> Bool {
            if let builtIn, builtIn != display.builtIn { return false }
            if let main, main != display.main { return false }
            if let vendor, vendor != display.vendor { return false }
            if let model, model != display.model { return false }
            if let serial, serial != display.serial { return false }
            return true
        }
    }

    struct Assignment: Codable, Equatable {
        enum Target: String, Codable { case triggerDisplay, builtInDisplay, mainDisplay }
        let id: UUID
        let target: Target
        let mode: Mode
    }

    let id: UUID
    let name: String
    let isEnabled: Bool
    let trigger: Trigger
    let assignments: [Assignment]
    let createdAt: Date
    let updatedAt: Date
}

struct Library: Codable, Equatable {
    var version = 1
    var setups: [Setup] = []
    var legacy: [LegacyRule] = []
    var excluded: Set<Setup.ID> = []
    var names: [String: String]?

    subscript(nameFor id: Setup.ID) -> String? {
        get { names?[id.sorted().joined(separator: "+")] }
        set {
            var labels = names ?? [:]
            labels[id.sorted().joined(separator: "+")] = newValue
            names = labels.isEmpty ? nil : labels
        }
    }

    subscript(id: Setup.ID) -> Setup? {
        get { setups.first { $0.id == id } }
        set {
            if let i = setups.firstIndex(where: { $0.id == id }) {
                if let newValue { setups[i] = newValue } else { setups.remove(at: i) }
            } else if let newValue {
                setups.append(newValue)
            }
        }
    }

    func validate() throws {
        guard version == 1, Set(setups.map(\.id)).count == setups.count,
              setups.allSatisfy({ setup in
                  !setup.displays.isEmpty && setup.id.count == setup.displays.count &&
                  setup.displays.allSatisfy { $0.mode.valid && !$0.choices.isEmpty && $0.choices.allSatisfy(\.valid) }
              }),
              legacy.allSatisfy({ rule in rule.assignments.allSatisfy { $0.mode.valid } })
        else { throw OjosError("Unsupported or invalid saved setups.") }
    }

    func imported(for live: Setup) -> Setup? {
        guard !excluded.contains(live.id) else { return nil }
        var result = live
        result.clearOrigins()
        var assigned = Set<Int>()
        for rule in legacy where rule.isEnabled {
            guard let trigger = live.displays.firstIndex(where: rule.trigger.matches) else { continue }
            for assignment in rule.assignments {
                let index = switch assignment.target {
                case .triggerDisplay: Optional(trigger)
                case .builtInDisplay: live.displays.firstIndex(where: \.builtIn)
                case .mainDisplay: live.displays.firstIndex(where: \.main)
                }
                guard let index else { continue }
                let mode = assignment.mode
                let firstAssignment = assigned.insert(index).inserted
                if let available = live.displays[index].choices.first(where: mode.matches) {
                    result.displays[index].mode = available
                } else if firstAssignment {
                    result.displays[index].mode = mode
                }
            }
        }
        return assigned.isEmpty ? nil : result
    }
}

final class SetupStore {
    let url: URL
    private let sources: [URL]
    private var lastRead: Data?
    private var loaded = false

    init(config: URL) {
        url = config.appending(path: "ojos/setups.json")
        sources = ["ojos", "display-automations"].map { config.appending(path: "\($0)/automations.json") }
    }

    private func read(_ file: URL) throws -> Data? {
        do {
            let attributes = try FileManager.default.attributesOfItem(atPath: file.path)
            guard attributes[.type] as? FileAttributeType == .typeRegular else {
                throw OjosError("Expected a regular file.")
            }
            return try Data(contentsOf: file)
        } catch CocoaError.fileReadNoSuchFile {
            return nil
        }
    }

    func load() throws -> Library {
        loaded = false
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        var file = url
        do {
            var library = Library()
            lastRead = try read(url)
            if let lastRead {
                library = try decoder.decode(Library.self, from: lastRead)
            } else {
                for source in sources {
                    file = source
                    if let data = try read(source) {
                        library.legacy = try decoder.decode([LegacyRule].self, from: data)
                        break
                    }
                }
            }
            try library.validate()
            loaded = true
            return library
        } catch {
            throw OjosError("Can’t read \(file.path). Nothing was replaced. Check the file and reopen Ojos.")
        }
    }

    func checkUnchanged() throws {
        guard loaded, try read(url) == lastRead else {
            throw OjosError("Saved setups changed on disk. Reopen Ojos before making changes.")
        }
    }

    func save(_ library: Library) throws {
        try library.validate()
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .prettyPrinted]
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(library)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try checkUnchanged()
        try data.write(to: url, options: lastRead == nil ? .withoutOverwriting : .atomic)
        lastRead = data
    }
}
