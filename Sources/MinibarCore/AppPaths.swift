import Foundation

public enum AppPaths {
    public static func applicationSupport(fileManager: FileManager = .default) -> URL {
        let base = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fileManager.homeDirectoryForCurrentUser
                .appendingPathComponent("Library/Application Support", isDirectory: true)
        return base.appendingPathComponent("Minibar", isDirectory: true)
    }

    public static func settingsURL(fileManager: FileManager = .default) -> URL {
        applicationSupport(fileManager: fileManager).appendingPathComponent("settings.json")
    }

    public static func sharedSettingsURL(fileManager: FileManager = .default) -> URL {
        return settingsURL(fileManager: fileManager)
    }

    public static func fallbackSnapshotURL(fileManager: FileManager = .default) -> URL {
        applicationSupport(fileManager: fileManager).appendingPathComponent("quota.json")
    }

    public static func groupContainerURL(fileManager: FileManager = .default) -> URL? {
        fileManager.containerURL(
            forSecurityApplicationGroupIdentifier: MinibarConstants.appGroupIdentifier
        )
    }

    public static func snapshotURL(fileManager: FileManager = .default) -> URL {
        return fallbackSnapshotURL(fileManager: fileManager)
    }

    /// The main app and refresh helper are unsandboxed, so they can mirror data into
    /// the widget extension's own sandbox container. This keeps personal ad-hoc builds
    /// working without a paid signing team or App Group entitlement.
    public static func widgetApplicationSupport(fileManager: FileManager = .default) -> URL {
        fileManager.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Containers", isDirectory: true)
            .appendingPathComponent(MinibarConstants.widgetBundleIdentifier, isDirectory: true)
            .appendingPathComponent("Data/Library/Application Support/Minibar", isDirectory: true)
    }

    public static func widgetSnapshotURL(fileManager: FileManager = .default) -> URL {
        widgetApplicationSupport(fileManager: fileManager).appendingPathComponent("quota.json")
    }

    public static func widgetSettingsURL(fileManager: FileManager = .default) -> URL {
        widgetApplicationSupport(fileManager: fileManager).appendingPathComponent("settings.json")
    }

    public static func tokenUsageURL(fileManager: FileManager = .default) -> URL {
        applicationSupport(fileManager: fileManager).appendingPathComponent("token-usage.json")
    }

    public static func widgetTokenUsageURL(fileManager: FileManager = .default) -> URL {
        widgetApplicationSupport(fileManager: fileManager).appendingPathComponent("token-usage.json")
    }

    public static func codexHome(fileManager: FileManager = .default) -> URL {
        fileManager.homeDirectoryForCurrentUser.appendingPathComponent(".codex", isDirectory: true)
    }
}

public enum JSONFileStore {
    public static func read<T: Decodable>(_ type: T.Type, from url: URL) throws -> T {
        let data = try Data(contentsOf: url)
        return try decoder.decode(T.self, from: data)
    }

    public static func write<T: Encodable>(
        _ value: T,
        to url: URL,
        fileManager: FileManager = .default
    ) throws {
        try fileManager.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let data = try encoder.encode(value)
        try data.write(to: url, options: [.atomic])
    }

    private static var encoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }

    private static var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
