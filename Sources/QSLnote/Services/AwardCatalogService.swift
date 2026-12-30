import Foundation
import Observation
import QSLnoteCore

@MainActor
@Observable
public final class AwardCatalogService {
    public private(set) var potaItems: [AwardReferenceItem] = []
    public private(set) var sotaItems: [AwardReferenceItem] = []
    public private(set) var catalogByKey: [String: AwardReferenceItem] = [:]
    public private(set) var potaUpdatedAt: Date?
    public private(set) var sotaUpdatedAt: Date?
    public private(set) var isLoadingPOTA: Bool = false
    public private(set) var isLoadingSOTA: Bool = false
    public private(set) var isLoadingCache: Bool = false
    public var statusMessage: String?
    public var errorMessage: String?

    public init() {}

    public var isBusy: Bool { isLoadingPOTA || isLoadingSOTA || isLoadingCache }
    public var allItems: [AwardReferenceItem] { potaItems + sotaItems }
    public var hasAnyData: Bool { !potaItems.isEmpty || !sotaItems.isEmpty }

    private var didLoadCache = false

    private nonisolated static let potaFilename = "pota_all_parks_ext.csv"
    private nonisolated static let sotaFilename = "sota_summitslist.csv"

    private struct CacheSnapshot: Sendable {
        let potaItems: [AwardReferenceItem]
        let potaUpdatedAt: Date?
        let sotaItems: [AwardReferenceItem]
        let sotaUpdatedAt: Date?
    }

    private struct FetchOutcome: Sendable {
        let items: [AwardReferenceItem]
        let updatedAt: Date
    }

    enum FetchError: LocalizedError {
        case badHTTPStatus(Int)
        case invalidEncoding
        case emptyResult

        var errorDescription: String? {
            switch self {
            case .badHTTPStatus(let code):
                return "サーバーからエラー応答を受信しました (HTTP \(code))"
            case .invalidEncoding:
                return "CSVの文字コードを解釈できませんでした。"
            case .emptyResult:
                return "CSVの解析結果が0件でした。"
            }
        }
    }

    public func loadFromDiskCacheIfNeeded() {
        guard !didLoadCache else { return }
        didLoadCache = true
        let cacheDir = AppStoragePaths.awardCacheDirectory
        isLoadingCache = true

        Task { @MainActor [weak self] in
            let snapshot = await Task.detached(priority: .utility) {
                Self.readDiskCache(in: cacheDir)
            }.value
            guard let self else { return }
            var changed = false
            if self.potaItems.isEmpty && !snapshot.potaItems.isEmpty {
                self.potaItems = snapshot.potaItems
                self.potaUpdatedAt = snapshot.potaUpdatedAt
                changed = true
            }
            if self.sotaItems.isEmpty && !snapshot.sotaItems.isEmpty {
                self.sotaItems = snapshot.sotaItems
                self.sotaUpdatedAt = snapshot.sotaUpdatedAt
                changed = true
            }
            if changed {
                self.rebuildCatalogIndex()
            }
            self.isLoadingCache = false
        }
    }

    public func refreshAll() async {
        statusMessage = nil
        errorMessage = nil

        let cacheDir = AppStoragePaths.awardCacheDirectory
        isLoadingPOTA = true
        isLoadingSOTA = true

        var errors: [String] = []
        var updatedParts: [String] = []
        var changed = false

        do {
            let outcome = try await Self.fetchAndCache(program: .pota, cacheDir: cacheDir)
            potaItems = outcome.items
            potaUpdatedAt = outcome.updatedAt
            updatedParts.append("POTA \(outcome.items.count)件")
            changed = true
        } catch {
            errors.append("POTA: \(error.localizedDescription)")
        }
        isLoadingPOTA = false

        do {
            let outcome = try await Self.fetchAndCache(program: .sota, cacheDir: cacheDir)
            sotaItems = outcome.items
            sotaUpdatedAt = outcome.updatedAt
            updatedParts.append("SOTA \(outcome.items.count)件")
            changed = true
        } catch {
            errors.append("SOTA: \(error.localizedDescription)")
        }
        isLoadingSOTA = false

        if changed {
            rebuildCatalogIndex()
        }
        if !updatedParts.isEmpty {
            statusMessage = "公式リストを更新しました（\(updatedParts.joined(separator: " / "))）。"
        }
        if !errors.isEmpty {
            errorMessage = errors.joined(separator: " / ")
        }
    }

    public func refreshPOTA() async {
        statusMessage = nil
        errorMessage = nil
        isLoadingPOTA = true
        defer { isLoadingPOTA = false }

        do {
            let outcome = try await Self.fetchAndCache(program: .pota, cacheDir: AppStoragePaths.awardCacheDirectory)
            potaItems = outcome.items
            potaUpdatedAt = outcome.updatedAt
            rebuildCatalogIndex()
            statusMessage = "POTA公式リストを更新しました（\(outcome.items.count)件）。"
        } catch {
            errorMessage = "POTA: \(error.localizedDescription)"
        }
    }

    public func refreshSOTA() async {
        statusMessage = nil
        errorMessage = nil
        isLoadingSOTA = true
        defer { isLoadingSOTA = false }

        do {
            let outcome = try await Self.fetchAndCache(program: .sota, cacheDir: AppStoragePaths.awardCacheDirectory)
            sotaItems = outcome.items
            sotaUpdatedAt = outcome.updatedAt
            rebuildCatalogIndex()
            statusMessage = "SOTA公式リストを更新しました（\(outcome.items.count)件）。"
        } catch {
            errorMessage = "SOTA: \(error.localizedDescription)"
        }
    }

    private func rebuildCatalogIndex() {
        var map: [String: AwardReferenceItem] = [:]
        map.reserveCapacity(potaItems.count + sotaItems.count)
        for item in potaItems {
            map[item.id] = item
        }
        for item in sotaItems {
            map[item.id] = item
        }
        catalogByKey = map
    }

    // MARK: - Nonisolated File / Network Helpers

    private nonisolated static func readDiskCache(in cacheDir: URL) -> CacheSnapshot {
        let fm = FileManager.default
        let potaURL = cacheDir.appendingPathComponent(potaFilename)
        let sotaURL = cacheDir.appendingPathComponent(sotaFilename)

        var potaItems: [AwardReferenceItem] = []
        var potaDate: Date?
        if fm.fileExists(atPath: potaURL.path),
           let data = try? Data(contentsOf: potaURL),
           let text = decodeCSVData(data) {
            potaItems = AwardReferenceCatalog.parsePOTACSV(text, activeOnly: true)
            potaDate = (try? fm.attributesOfItem(atPath: potaURL.path))?[.modificationDate] as? Date
        }

        var sotaItems: [AwardReferenceItem] = []
        var sotaDate: Date?
        if fm.fileExists(atPath: sotaURL.path),
           let data = try? Data(contentsOf: sotaURL),
           let text = decodeCSVData(data) {
            sotaItems = AwardReferenceCatalog.parseSOTACSV(text, activeOnly: true)
            sotaDate = (try? fm.attributesOfItem(atPath: sotaURL.path))?[.modificationDate] as? Date
        }

        return CacheSnapshot(
            potaItems: potaItems,
            potaUpdatedAt: potaDate,
            sotaItems: sotaItems,
            sotaUpdatedAt: sotaDate
        )
    }

    private nonisolated static func fetchAndCache(program: AwardProgram, cacheDir: URL) async throws -> FetchOutcome {
        let sourceURL: URL
        let filename: String
        switch program {
        case .pota:
            sourceURL = AwardExternalLinks.potaParksCSVURL
            filename = potaFilename
        case .sota:
            sourceURL = AwardExternalLinks.sotaSummitsCSVURL
            filename = sotaFilename
        }

        var request = URLRequest(url: sourceURL)
        request.timeoutInterval = 45
        request.setValue("QSLnote/1.0 (macOS)", forHTTPHeaderField: "User-Agent")

        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw FetchError.badHTTPStatus(http.statusCode)
        }

        guard let text = decodeCSVData(data) else {
            throw FetchError.invalidEncoding
        }

        let parsed: [AwardReferenceItem]
        switch program {
        case .pota:
            parsed = AwardReferenceCatalog.parsePOTACSV(text, activeOnly: true)
        case .sota:
            parsed = AwardReferenceCatalog.parseSOTACSV(text, activeOnly: true)
        }

        guard !parsed.isEmpty else {
            throw FetchError.emptyResult
        }

        try? FileManager.default.createDirectory(at: cacheDir, withIntermediateDirectories: true)
        let destination = cacheDir.appendingPathComponent(filename)
        try data.write(to: destination, options: .atomic)

        return FetchOutcome(items: parsed, updatedAt: Date())
    }

    private nonisolated static func decodeCSVData(_ data: Data) -> String? {
        if let utf8 = String(data: data, encoding: .utf8) {
            return utf8
        }
        return String(data: data, encoding: .isoLatin1)
    }
}
