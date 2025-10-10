<p align="center">
  <img src="DVU/Assets.xcassets/AppIcon.appiconset/DVU1024.png" alt="DVU logo" width="160" height="160" />
</p>

# DVU — Dataverse macOS Uploader

DVU is a SwiftUI macOS application that streamlines uploading large batches of files to a Dataverse dataset. It automates direct S3 uploads when available, falls back to the Dataverse multipart API when necessary, and keeps a live log so you always know what is happening. The app is sandboxed, respects security-scoped bookmarks, and provides configurable retry and deduplication policies tailored to long-running ingestion jobs.

## Highlights
- Native macOS interface with a single-window workflow for configuring credentials, preparing files, and monitoring progress.
- Direct-upload to S3 with automatic fallback to server-side multipart when the endpoint is unavailable (404).
- Duplicate detection backed by the draft file index, optional checksum comparisons, and periodic index refreshes.
- Exponential backoff retry logic with user-configurable attempt limits and resume behaviour.
- Security-scoped bookmark handling so previously selected folders remain accessible between sessions.
- Detailed console-style log with live byte counters and retry notices for troubleshooting.

## Requirements
- macOS 13.0 or later (tested with macOS Ventura/Sonoma).
- Xcode 15 or later with the macOS 13+ SDK.
- Active Dataverse instance URL and API key with permission to modify the target dataset.
- Dataset persistent ID (e.g. `doi:10.12345/XYZ`) for the destination draft version.

## Repository Layout
```
DVU.xcodeproj/        Xcode project that defines the macOS app target
ContentView.swift     Main SwiftUI screen orchestrating settings + uploads
DVUApp.swift          Application entry point
Models/               Codable types shared between networking layers
Networking/           Dataverse client for direct and multipart uploads
Services/             Settings store and security scoped bookmark helpers
Upload/               Orchestration, hashing, and regex filtering logic
Utilities/            MIME type and filesystem helpers
Views/                Reusable SwiftUI components (file list, log, preview)
Assets.xcassets/      App icon and color assets
DVU.entitlements      Sandbox permissions for the macOS target
```

## Getting Started
1. **Clone the repository**
   ```bash
   git clone <your fork or repo url>
   cd DVU
   ```
2. **Open the project**: double-click `DVU.xcodeproj` (located one level above the `DVU` sources directory) to launch Xcode.
3. **Select the scheme**: choose the *DVU* macOS scheme, ensure the destination is *My Mac*.
4. **Build & run**: press `⌘R` to compile and launch the app. Grant any requested file access when prompted.

### First Launch Checklist
- Enter your Dataverse server URL (e.g. `https://demo.dataverse.org`).
- Paste a valid API key with dataset edit permissions.
- Supply the dataset persistent identifier you plan to upload to.
- Optionally adjust exclusion regex, retry policy, checksum usage, and index refresh cadence.

## Using the App
1. **Select files or folders** using the “Ajouter…” button. DVU stores security-scoped bookmarks so the same locations remain accessible across sessions.
2. **Review the preview panel** to confirm the server, dataset, exclusion regex, and number of items.
3. **Start the upload** with “Uploader”. The progress indicator shows the current file and byte counters; the log lists every action, retry, and duplicate skip.
4. **Monitor duplicates**: DVU periodically refreshes the draft index and skips files already present by matching path+size, optionally with checksums if enabled.
5. **Cancel if needed**: the “Arrêter” button cancels the current Task, cleans up security-scoped access, and logs the cancellation message.

### Configuration Options
- **Regex d’exclusion**: exclude dotfiles or any custom pattern from the queue.
- **Direct Upload (S3)**: toggles between the direct S3 presigned upload flow and the legacy multipart API.
- **Reprendre automatiquement**: enable to retry transient failures up to `Max Retry Attempts` with exponential backoff.
- **Index Refresh Interval / Every N Files**: control how frequently the remote draft index is refreshed to catch newly-added files.
- **Checksum Verification**: when enabled and the server exposes checksums, DVU calculates local hashes (MD5/SHA-1/SHA-256) to avoid re-uploading identical content.

## Upload Flow Internals
1. Resolve security-scoped URLs for queued items and flatten nested directories into files.
2. Fetch the draft file list and build case-insensitive indexes keyed by path+size and path+checksum.
3. For each file:
   - Skip if filtered by the regex.
   - Optionally compute a checksum (based on server-supported algorithms).
   - Attempt direct upload → PUT to S3 → finalize; fallback to multipart if direct init returns 404.
   - Record success in the local index and refresh periodically to stay in sync with concurrent uploads.
   - On transient network errors (URLError/POSIX), exponential backoff retries are attempted up to the configured limit.
4. Stop accessing security-scoped resources when finished or cancelled.

## Troubleshooting
- **401/403 errors**: verify the API key has write permission to the dataset and that the server URL is correct.
- **404 during direct upload**: expected if the Dataverse instance lacks direct upload support—DVU automatically falls back to multipart.
- **Stuck waiting for permission**: ensure the sandbox prompt is accepted for the selected directories; remove and re-add them if bookmarks expire.
- **Performance concerns**: disable checksum verification for very large files if the server does not expose checksums, reducing local CPU usage.

## Development Notes
- The project currently has no automated tests; consider adding unit coverage for `DataverseClient` and `UploadCoordinator` when extending behaviour.
- Run the app with the Xcode *Debug* configuration to benefit from Swift concurrency diagnostics and URLSession logging.
- Network access is restricted to client/server roles via sandbox entitlements; additional capabilities may require updating `DVU.entitlements`.

## Roadmap Ideas
- Provide a status bar item for quick uploads.
- Persist multiple Dataverse profiles (server + API key combos).
- Add Telemetry to capture success/failure metrics locally.
- Implement unit tests around retry/backoff logic and checksum hashing.

## License
[![License: CC BY-NC 4.0](https://img.shields.io/badge/License-CC_BY--NC_4.0-lightgrey.svg)](https://creativecommons.org/licenses/by-nc/4.0/)

DVU is distributed under the [Creative Commons Attribution-NonCommercial 4.0 International License](https://creativecommons.org/licenses/by-nc/4.0/). You are free to share and adapt the material with attribution for non-commercial purposes, and no additional restrictions beyond the license terms apply.
