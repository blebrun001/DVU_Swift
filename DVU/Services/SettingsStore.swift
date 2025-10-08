//  Observable settings facade that centralizes uploader preferences, maps them
//  onto UserDefaults, and keeps legacy keys in sync for a smooth migration path.
import Foundation
import SwiftUI
import Combine

/// Centralized store for user-configurable upload preferences backed by `UserDefaults`.
public final class SettingsStore: ObservableObject {
    public static let shared = SettingsStore()

    // MARK: - Connection / Server Settings

    /// Dataverse server URL (default: blank).
    @Published public var server: String
    /// API key for authentication (default: blank).
    @Published public var apiKey: String

    // MARK: - Dataset Identifiers

    /// Persistent identifier for the dataset (default: blank).
    @Published public var persistentId: String

    // MARK: - Exclusion

    /// Regex pattern used to filter out files from the upload queue (default: dotfiles).
    @Published public var excludeRegex: String

    // MARK: - Upload Options

    /// Whether to attempt the direct S3 upload flow instead of the server-side multipart endpoint.
    @Published public var useDirectUpload: Bool

    // MARK: - Retry Settings

    /// Automatically retry after recoverable failures.
    @Published public var resumeOnFailure: Bool
    /// Maximum number of retry attempts.
    @Published public var maxRetryAttempts: Int
    /// Initial backoff delay before the first retry.
    @Published public var initialBackoffSeconds: Int

    // MARK: - Index Refresh Policy

    /// Time-based refresh interval (seconds) for the remote draft file index.
    @Published public var indexRefreshIntervalSeconds: Int
    /// Forces an index refresh after processing this many files.
    @Published public var indexRefreshEveryNFiles: Int

    // MARK: - Duplicate detection options

    /// Compute a local checksum to match duplicates when the server provides checksums.
    @Published public var useChecksumForDuplicates: Bool

    private let defaults: UserDefaults
    private var cancellables: Set<AnyCancellable> = []

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        // Legacy keys (migration from older @AppStorage usage).
        let legacyServer = defaults.string(forKey: "server")
        let legacyApiKey = defaults.string(forKey: "apiKey")
        let legacyDoi = defaults.string(forKey: "doi")
        let legacyExclude = defaults.string(forKey: "excludeRegex")
        let legacyResume = defaults.object(forKey: "resumeOnFailure") as? Bool
        let legacyUseDirect = defaults.object(forKey: "useDirectUpload") as? Bool

        self.server = defaults.string(forKey: Keys.server) ?? legacyServer ?? ""
        self.apiKey = defaults.string(forKey: Keys.apiKey) ?? legacyApiKey ?? ""
        self.persistentId = defaults.string(forKey: Keys.persistentId) ?? legacyDoi ?? ""
        self.excludeRegex = defaults.string(forKey: Keys.excludeRegex) ?? legacyExclude ?? #"^\..*"#

        // Migration: prefer the new key; if absent fall back to the legacy boolean semantics.
        if let v = defaults.object(forKey: Keys.useDirectUpload) as? Bool {
            self.useDirectUpload = v
        } else if let legacy = defaults.object(forKey: Keys.legacyUploadViaServer) as? Bool {
            self.useDirectUpload = !legacy
        } else if let legacyUD = legacyUseDirect {
            self.useDirectUpload = legacyUD
        } else {
            self.useDirectUpload = false
        }
        self.resumeOnFailure = defaults.object(forKey: Keys.resumeOnFailure) as? Bool ?? legacyResume ?? true
        self.maxRetryAttempts = defaults.object(forKey: Keys.maxRetryAttempts) as? Int ?? 5
        self.initialBackoffSeconds = defaults.object(forKey: Keys.initialBackoffSeconds) as? Int ?? 2
        self.indexRefreshIntervalSeconds = defaults.object(forKey: Keys.indexRefreshIntervalSeconds) as? Int ?? 30
        self.indexRefreshEveryNFiles = defaults.object(forKey: Keys.indexRefreshEveryNFiles) as? Int ?? 10
        self.useChecksumForDuplicates = defaults.object(forKey: Keys.useChecksumForDuplicates) as? Bool ?? false

        // Persist changes back to the defaults store.
        self.$server.dropFirst().sink { [weak self] in self?.defaults.set($0, forKey: Keys.server) }.store(in: &cancellables)
        self.$apiKey.dropFirst().sink { [weak self] in self?.defaults.set($0, forKey: Keys.apiKey) }.store(in: &cancellables)
        self.$persistentId.dropFirst().sink { [weak self] in self?.defaults.set($0, forKey: Keys.persistentId) }.store(in: &cancellables)
        self.$excludeRegex.dropFirst().sink { [weak self] in self?.defaults.set($0, forKey: Keys.excludeRegex) }.store(in: &cancellables)
        self.$useDirectUpload.dropFirst().sink { [weak self] in self?.defaults.set($0, forKey: Keys.useDirectUpload) }.store(in: &cancellables)
        self.$resumeOnFailure.dropFirst().sink { [weak self] in self?.defaults.set($0, forKey: Keys.resumeOnFailure) }.store(in: &cancellables)
        self.$maxRetryAttempts.dropFirst().sink { [weak self] in self?.defaults.set($0, forKey: Keys.maxRetryAttempts) }.store(in: &cancellables)
        self.$initialBackoffSeconds.dropFirst().sink { [weak self] in self?.defaults.set($0, forKey: Keys.initialBackoffSeconds) }.store(in: &cancellables)
        self.$indexRefreshIntervalSeconds.dropFirst().sink { [weak self] in self?.defaults.set($0, forKey: Keys.indexRefreshIntervalSeconds) }.store(in: &cancellables)
        self.$indexRefreshEveryNFiles.dropFirst().sink { [weak self] in self?.defaults.set($0, forKey: Keys.indexRefreshEveryNFiles) }.store(in: &cancellables)
        self.$useChecksumForDuplicates.dropFirst().sink { [weak self] in self?.defaults.set($0, forKey: Keys.useChecksumForDuplicates) }.store(in: &cancellables)
    }

    private enum Keys {
        static let server = "settings.server"
        static let apiKey = "settings.apiKey"
        static let persistentId = "settings.persistentId"
        static let excludeRegex = "settings.excludeRegex"
        static let useDirectUpload = "settings.useDirectUpload"
        static let legacyUploadViaServer = "settings.uploadViaServer" // kept for migration only
        static let resumeOnFailure = "settings.resumeOnFailure"
        static let maxRetryAttempts = "settings.maxRetryAttempts"
        static let initialBackoffSeconds = "settings.initialBackoffSeconds"
        static let indexRefreshIntervalSeconds = "settings.indexRefreshIntervalSeconds"
        static let indexRefreshEveryNFiles = "settings.indexRefreshEveryNFiles"
        static let useChecksumForDuplicates = "settings.useChecksumForDuplicates"
    }
}
