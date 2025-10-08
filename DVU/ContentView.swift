//  Main uploader screen that captures connection settings, allows file selection,
//  and bridges UI events with the asynchronous Dataverse upload flow.
//  Presents progress, retry hints, and a live log so users can follow each step.
import SwiftUI

/// Represents a file system item selected for upload.
struct UploadItem: Identifiable, Hashable {
    /// Use the normalized path as the stable identifier so duplicates collapse.
    var id: String { path }
    let path: String
    let bookmark: Data?

    func hash(into hasher: inout Hasher) {
        // Normalize the path to avoid treating the same file with different casing as distinct entries.
        hasher.combine((path as NSString).standardizingPath.lowercased())
    }

    static func == (lhs: UploadItem, rhs: UploadItem) -> Bool {
        (lhs.path as NSString).standardizingPath.caseInsensitiveCompare(
            (rhs.path as NSString).standardizingPath
        ) == .orderedSame
    }
}

/// Observable state for the upload workflow.
final class UploadState: ObservableObject {
    @Published var isRunning = false
    @Published var logEntries: [String] = []
    @Published var items: [UploadItem] = []
    @Published var progressText: String = ""
    @Published var retryMessage: String = ""

    /// Append a new log line to the on-screen console.
    func appendLog(_ line: String) {
        logEntries.append(line)
    }
}

/// Main application screen that configures the target dataset and triggers uploads.
struct ContentView: View {
    @StateObject private var state = UploadState()
    @StateObject private var settings = SettingsStore.shared

    private var excludeRegex: String { settings.excludeRegex }
    private let formLabelWidth: CGFloat = 160

    private enum SectionTab: String, CaseIterable, Identifiable {
        case configuration = "Configuration"
        case monitoring = "Suivi"

        var id: Self { self }
    }

    @State private var selectedTab: SectionTab = .configuration
    @State private var uploadTask: Task<Void, Never>? = nil

    private var formValid: Bool {
        !settings.server.isEmpty && !settings.apiKey.isEmpty && !settings.persistentId.isEmpty && !state.items.isEmpty
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Section", selection: $selectedTab) {
                    ForEach(SectionTab.allCases) { tab in
                        Text(tab.rawValue).tag(tab)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 24)
                .padding(.top, 24)
                .padding(.bottom, 12)

                Divider()

                Group {
                    if selectedTab == .configuration {
                        configurationView
                    } else {
                        monitoringView
                    }
                }
            }
            .background(Color(nsColor: .windowBackgroundColor))
            .navigationTitle("Uploader Dataverse")
        }
        .frame(minWidth: 900, minHeight: 640)
    }

    @ViewBuilder
    private var configurationView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                connectionGroup
                uploadOptionsGroup
                selectionSummaryGroup
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 20)
            .frame(maxWidth: 840)
            .frame(maxWidth: .infinity)
        }
    }

    @ViewBuilder
    private var monitoringView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                commandGroup
                liveLogGroup
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 20)
            .frame(maxWidth: 840)
            .frame(maxWidth: .infinity)
        }
    }

    private var connectionGroup: some View {
        GroupBox("Connexion Dataverse") {
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 12) {
                GridRow {
                    Text("Serveur")
                        .foregroundStyle(.secondary)
                        .frame(width: formLabelWidth, alignment: .trailing)
                    TextField("https://…", text: $settings.server)
                        .textFieldStyle(.roundedBorder)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                GridRow {
                    Text("API Key")
                        .foregroundStyle(.secondary)
                        .frame(width: formLabelWidth, alignment: .trailing)
                    SecureField("clé API", text: $settings.apiKey)
                        .textFieldStyle(.roundedBorder)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                GridRow {
                    Text("DOI / persistentId")
                        .foregroundStyle(.secondary)
                        .frame(width: formLabelWidth, alignment: .trailing)
                    TextField("doi:…", text: $settings.persistentId)
                        .textFieldStyle(.roundedBorder)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }

    private var uploadOptionsGroup: some View {
        GroupBox("Options d’upload") {
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 10) {
                GridRow {
                    Text("Regex d’exclusion")
                        .foregroundStyle(.secondary)
                        .frame(width: formLabelWidth, alignment: .trailing)
                    TextField(#"^\..*"#, text: $settings.excludeRegex)
                        .textFieldStyle(.roundedBorder)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                GridRow {
                    Text("Direct upload")
                        .foregroundStyle(.secondary)
                        .frame(width: formLabelWidth, alignment: .trailing)
                    Toggle("", isOn: $settings.useDirectUpload)
                        .toggleStyle(.switch)
                        .labelsHidden()
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                GridRow {
                    Text("Reprise auto")
                        .foregroundStyle(.secondary)
                        .frame(width: formLabelWidth, alignment: .trailing)
                    Toggle("", isOn: $settings.resumeOnFailure)
                        .toggleStyle(.switch)
                        .labelsHidden()
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                GridRow {
                    Text("Index (temps)")
                        .foregroundStyle(.secondary)
                        .frame(width: formLabelWidth, alignment: .trailing)
                    Stepper(value: $settings.indexRefreshIntervalSeconds, in: 5...600, step: 5) {
                        Text("\(settings.indexRefreshIntervalSeconds) s")
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                GridRow {
                    Text("Index (fichiers)")
                        .foregroundStyle(.secondary)
                        .frame(width: formLabelWidth, alignment: .trailing)
                    Stepper(value: $settings.indexRefreshEveryNFiles, in: 1...500, step: 1) {
                        Text("\(settings.indexRefreshEveryNFiles)")
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                GridRow {
                    Text("Checksum")
                        .foregroundStyle(.secondary)
                        .frame(width: formLabelWidth, alignment: .trailing)
                    Toggle("", isOn: $settings.useChecksumForDuplicates)
                        .toggleStyle(.switch)
                        .labelsHidden()
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }

    private var selectionSummaryGroup: some View {
        GroupBox("Sélection & résumé") {
            VStack(alignment: .leading, spacing: 16) {
                FileListView(items: $state.items)
                Divider()
                CommandPreviewView(server: settings.server,
                                   persistentId: settings.persistentId,
                                   excludeRegex: excludeRegex,
                                   count: state.items.count)
            }
        }
    }

    private var commandGroup: some View {
        GroupBox("Commandes") {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 12) {
                    Button(state.isRunning ? "Arrêter" : "Uploader") {
                        if state.isRunning {
                            uploadTask?.cancel()
                            uploadTask = nil
                            state.isRunning = false
                            state.retryMessage = ""
                            state.progressText = ""
                            state.appendLog("⛔️ Upload annulé par l'utilisateur")
                        } else {
                            uploadTask = Task { await runUpload() }
                        }
                    }
                    .keyboardShortcut(.defaultAction)
                    .buttonStyle(.borderedProminent)
                    .disabled(!formValid)

                    if state.isRunning {
                        ProgressView().controlSize(.small)
                    }

                    Spacer()

                    Button("Copier le log") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(state.logEntries.joined(separator: "\n"), forType: .string)
                    }
                    .buttonStyle(.bordered)
                }

                if !state.progressText.isEmpty || !state.retryMessage.isEmpty {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "waveform.path.ecg")
                            .foregroundStyle(.secondary)
                        VStack(alignment: .leading, spacing: 2) {
                            if !state.progressText.isEmpty {
                                Text(state.progressText)
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }
                            if !state.retryMessage.isEmpty {
                                Text(state.retryMessage)
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(.orange)
                            }
                        }
                    }
                }
            }
        }
    }

    private var liveLogGroup: some View {
        GroupBox("Journal en direct") {
            LogView(entries: state.logEntries,
                    retryMessage: state.retryMessage,
                    cancelMessage: "")
                .frame(minHeight: 220)
        }
    }

    /// Launch the upload workflow and bridge progress back to the UI.
    private func runUpload() async {
        guard let serverURL = URL(string: settings.server) else {
            state.appendLog("Serveur invalide: \(settings.server)")
            return
        }
        state.isRunning = true
        state.progressText = "Démarrage…"
        state.appendLog("== Début upload ==")

        let client = DataverseClient(server: serverURL, apiKey: settings.apiKey)
        let coordinator = UploadCoordinator(
            client: client,
            persistentId: settings.persistentId,
            exclude: settings.excludeRegex.isEmpty ? nil : settings.excludeRegex
        )

        do {
            try await coordinator.uploadItems(state.items, log: { msg in
                DispatchQueue.main.async {
                    if msg.hasPrefix("Erreur réseau, réessai") {
                        self.state.retryMessage = msg
                    } else {
                        self.state.appendLog(msg)
                        if !msg.contains("Erreur réseau") {
                            self.state.retryMessage = ""
                        }
                    }
                }
            }, progress: { _ in
                // The multiline log already captures progress entries; nothing to present here.
            }, byteProgress: { bp in
                DispatchQueue.main.async { self.state.progressText = bp }
            })
            DispatchQueue.main.async {
                self.state.isRunning = false
                self.state.progressText = ""
                self.state.retryMessage = ""
                self.state.appendLog("== Terminé ==")
            }
        } catch is CancellationError {
            DispatchQueue.main.async {
                self.state.isRunning = false
                self.state.progressText = ""
                self.state.retryMessage = ""
                self.state.appendLog("⛔️ Upload annulé")
            }
        } catch {
            DispatchQueue.main.async {
                self.state.isRunning = false
                self.state.progressText = ""
                self.state.retryMessage = ""
                self.state.appendLog("Erreur: \(error.localizedDescription)")
            }
        }
    }
}
