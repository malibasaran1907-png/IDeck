import Foundation

/// Errors raised during save-state operations.
public enum SaveStateError: LocalizedError, Sendable {
    case slotNotFound(gameID: UUID, slotIndex: Int)
    case encodingFailed(String)
    case decodingFailed(String)

    public var errorDescription: String? {
        switch self {
        case let .slotNotFound(_, slotIndex):
            return "Save slot \(slotIndex) does not exist."
        case let .encodingFailed(detail):
            return "Failed to encode save data: \(detail)"
        case let .decodingFailed(detail):
            return "Failed to read save data: \(detail)"
        }
    }
}

/// Manages sandboxed save slots and metadata under `Application Support/iDeck/Saves/<gameID>/`.
@MainActor
public final class SaveStateService: ObservableObject {
    @Published public private(set) var saveIndexByGame: [UUID: [SaveSlotMetadata]] = [:]

    private let storageManager: SandboxStorageManager
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    public init(storageManager: SandboxStorageManager) {
        self.storageManager = storageManager
        self.encoder = JSONEncoder()
        self.encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        self.encoder.dateEncodingStrategy = .iso8601
        self.decoder = JSONDecoder()
        self.decoder.dateDecodingStrategy = .iso8601
    }

    public func loadSlots(for gameID: UUID) -> [SaveSlotMetadata] {
        let metadataURL = metadataFileURL(for: gameID)
        guard FileManager.default.fileExists(atPath: metadataURL.path),
              let data = try? Data(contentsOf: metadataURL),
              let slots = try? decoder.decode([SaveSlotMetadata].self, from: data) else {
            saveIndexByGame[gameID] = []
            return []
        }
        let sorted = slots.sorted { $0.slotIndex < $1.slotIndex }
        saveIndexByGame[gameID] = sorted
        return sorted
    }

    @discardableResult
    public func save<Payload: Codable>(
        payload: Payload,
        for gameID: UUID,
        slotIndex: Int = 0,
        label: String,
        summaryText: String,
        runtimeIdentifier: String
    ) throws -> SaveSlotMetadata {
        let payloadData: Data
        do {
            payloadData = try encoder.encode(payload)
        } catch {
            throw SaveStateError.encodingFailed(error.localizedDescription)
        }

        let payloadURL = payloadFileURL(for: gameID, slotIndex: slotIndex)
        try payloadData.write(to: payloadURL, options: [.atomic])

        var slots = loadSlots(for: gameID)
        let metadata = SaveSlotMetadata(
            id: slots.first(where: { $0.slotIndex == slotIndex })?.id ?? UUID(),
            gameID: gameID,
            slotIndex: slotIndex,
            label: label,
            updatedAt: Date(),
            sizeBytes: Int64(payloadData.count),
            summaryText: summaryText,
            runtimeIdentifier: runtimeIdentifier
        )

        if let existingIndex = slots.firstIndex(where: { $0.slotIndex == slotIndex }) {
            slots[existingIndex] = metadata
        } else {
            slots.append(metadata)
        }

        try persistMetadata(slots, for: gameID)
        saveIndexByGame[gameID] = slots.sorted { $0.slotIndex < $1.slotIndex }
        return metadata
    }

    public func loadPayload<Payload: Codable>(
        _ type: Payload.Type,
        for gameID: UUID,
        slotIndex: Int = 0
    ) throws -> Payload {
        let payloadURL = payloadFileURL(for: gameID, slotIndex: slotIndex)
        guard FileManager.default.fileExists(atPath: payloadURL.path) else {
            throw SaveStateError.slotNotFound(gameID: gameID, slotIndex: slotIndex)
        }
        let data = try Data(contentsOf: payloadURL)
        do {
            return try decoder.decode(Payload.self, from: data)
        } catch {
            throw SaveStateError.decodingFailed(error.localizedDescription)
        }
    }

    public func deleteSlot(for gameID: UUID, slotIndex: Int) throws {
        let payloadURL = payloadFileURL(for: gameID, slotIndex: slotIndex)
        if FileManager.default.fileExists(atPath: payloadURL.path) {
            try FileManager.default.removeItem(at: payloadURL)
        }
        var slots = loadSlots(for: gameID)
        slots.removeAll { $0.slotIndex == slotIndex }
        try persistMetadata(slots, for: gameID)
        saveIndexByGame[gameID] = slots
    }

    public func deleteAllSaves(for gameID: UUID) throws {
        let dir = storageManager.saveDirectory(for: gameID)
        if FileManager.default.fileExists(atPath: dir.path) {
            try FileManager.default.removeItem(at: dir)
        }
        saveIndexByGame.removeValue(forKey: gameID)
    }

    private func metadataFileURL(for gameID: UUID) -> URL {
        storageManager.saveDirectory(for: gameID).appendingPathComponent("slots_metadata.json")
    }

    private func payloadFileURL(for gameID: UUID, slotIndex: Int) -> URL {
        storageManager.saveDirectory(for: gameID).appendingPathComponent("slot_\(slotIndex).save")
    }

    private func persistMetadata(_ slots: [SaveSlotMetadata], for gameID: UUID) throws {
        let data = try encoder.encode(slots)
        try data.write(to: metadataFileURL(for: gameID), options: [.atomic])
    }
}
