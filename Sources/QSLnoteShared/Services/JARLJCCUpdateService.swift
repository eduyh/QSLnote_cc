import Foundation
import Observation
import QSLnoteCore

@MainActor
@Observable
public final class JARLJCCUpdateService {
    public private(set) var isUpdating: Bool = false
    public private(set) var updatedAt: Date?
    public private(set) var isUsingDownloaded: Bool = false
    public private(set) var datasetVersion: Int = 0
    public var statusMessage: String?
    public var errorMessage: String?

    public private(set) var isUpdatingShicho: Bool = false
    public private(set) var shichoUpdatedAt: Date?
    public private(set) var isUsingDownloadedShicho: Bool = false
    public private(set) var shichoDatasetVersion: Int = 0
    public var shichoStatusMessage: String?
    public var shichoErrorMessage: String?

    private var didLoadCache = false

    private nonisolated static let jccURL = URL(string: "https://www.jarl.org/Japanese/A_Shiryo/A-2_jcc-jcg/jcc-list.txt")!
    private nonisolated static let kuURL = URL(string: "https://www.jarl.org/Japanese/A_Shiryo/A-2_jcc-jcg/ku-list.txt")!
    private nonisolated static let jcgURL = URL(string: "https://www.jarl.org/Japanese/A_Shiryo/A-2_jcc-jcg/jcg-list.txt")!
    private nonisolated static let shichoURL = JARLContestNumberCatalog.officialListURL
    private nonisolated static let cacheFilename = "jarl_jcc_jcg_dataset.json"
    private nonisolated static let shichoCacheFilename = "jarl_shicho_dataset.json"

    enum UpdateError: LocalizedError {
        case badHTTPStatus(String, Int)
        case decodeFailed(String)
        case invalidDataset(String)

        var errorDescription: String? {
            switch self {
            case .badHTTPStatus(let name, let code):
                return "\(name) の取得に失敗しました (HTTP \(code))"
            case .decodeFailed(let name):
                return "\(name) の文字コード (Shift-JIS/UTF-8) を解釈できませんでした。"
            case .invalidDataset(let msg):
                return "解析結果が妥当ではないため更新を中止しました: \(msg)"
            }
        }
    }

    public init() {}

    public func loadCachedDatasetIfNeeded() {
        guard !didLoadCache else { return }
        didLoadCache = true

        let url = AppStoragePaths.awardCacheDirectory.appendingPathComponent(Self.cacheFilename)
        if FileManager.default.fileExists(atPath: url.path),
           let data = try? Data(contentsOf: url),
           let dataset = try? JSONDecoder().decode(JCCJCGDataset.self, from: data),
           dataset.jccByPrefAndCity.count >= 500 {
            JCCJCGResolver.installDownloadedDataset(dataset)
            isUsingDownloaded = true
            updatedAt = dataset.updatedAt
            datasetVersion += 1
        }

        let shichoURL = AppStoragePaths.awardCacheDirectory.appendingPathComponent(Self.shichoCacheFilename)
        if FileManager.default.fileExists(atPath: shichoURL.path),
           let data = try? Data(contentsOf: shichoURL),
           let dataset = try? JSONDecoder().decode(JARLContestAreaDataset.self, from: data),
           dataset.entries.count >= 50 {
            JARLContestNumberCatalog.installDownloadedDataset(dataset)
            isUsingDownloadedShicho = true
            shichoUpdatedAt = dataset.updatedAt
            shichoDatasetVersion += 1
        }
    }

    public func refreshFromJARL() async {
        guard !isUpdating else { return }
        isUpdating = true
        statusMessage = nil
        errorMessage = nil
        defer { isUpdating = false }

        let cacheDir = AppStoragePaths.awardCacheDirectory
        do {
            let dataset = try await Self.fetchAndPersistDataset(cacheDir: cacheDir)
            JCCJCGResolver.installDownloadedDataset(dataset)
            isUsingDownloaded = true
            updatedAt = dataset.updatedAt
            datasetVersion += 1
            let counts = JCCJCGResolver.builtInCounts
            statusMessage = "JARL公式リストを更新しました（市/特別区 \(counts.cities) ・ 政令区 \(counts.wards) ・ 郡 \(counts.guns) ・ 町村 \(counts.towns)）。"
            // Best-effort refresh of shicho-list.txt alongside JCC/JCG
            if let shichoDataset = try? await Self.fetchAndPersistShichoDataset(cacheDir: cacheDir) {
                JARLContestNumberCatalog.installDownloadedDataset(shichoDataset)
                isUsingDownloadedShicho = true
                shichoUpdatedAt = shichoDataset.updatedAt
                shichoDatasetVersion += 1
                shichoStatusMessage = "JARL公式 shicho-list.txt を更新しました（\(shichoDataset.entries.count) 地域）。"
                shichoErrorMessage = nil
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func refreshShichoFromJARL() async {
        guard !isUpdatingShicho else { return }
        isUpdatingShicho = true
        shichoStatusMessage = nil
        shichoErrorMessage = nil
        defer { isUpdatingShicho = false }

        let cacheDir = AppStoragePaths.awardCacheDirectory
        do {
            let dataset = try await Self.fetchAndPersistShichoDataset(cacheDir: cacheDir)
            JARLContestNumberCatalog.installDownloadedDataset(dataset)
            isUsingDownloadedShicho = true
            shichoUpdatedAt = dataset.updatedAt
            shichoDatasetVersion += 1
            shichoStatusMessage = "JARL公式 shicho-list.txt を更新しました（\(dataset.entries.count) 地域）。"
        } catch {
            shichoErrorMessage = error.localizedDescription
        }
    }

    public func resetShichoToBuiltIn() {
        let url = AppStoragePaths.awardCacheDirectory.appendingPathComponent(Self.shichoCacheFilename)
        try? FileManager.default.removeItem(at: url)
        JARLContestNumberCatalog.installDownloadedDataset(nil)
        isUsingDownloadedShicho = false
        shichoUpdatedAt = nil
        shichoDatasetVersion += 1
        shichoStatusMessage = "内蔵のコンテスト地域データに戻しました。"
        shichoErrorMessage = nil
    }

    public func resetToBuiltIn() {
        let url = AppStoragePaths.awardCacheDirectory.appendingPathComponent(Self.cacheFilename)
        try? FileManager.default.removeItem(at: url)
        JCCJCGResolver.installDownloadedDataset(nil)
        isUsingDownloaded = false
        updatedAt = nil
        datasetVersion += 1
        statusMessage = "内蔵JARLデータに戻しました。"
        errorMessage = nil
    }

    private nonisolated static func fetchAndPersistDataset(cacheDir: URL) async throws -> JCCJCGDataset {
        let jccText = try await fetchText(from: jccURL, label: "jcc-list.txt")
        let kuText = try await fetchText(from: kuURL, label: "ku-list.txt")
        let jcgText = try await fetchText(from: jcgURL, label: "jcg-list.txt")

        let dataset = JCCJCGResolver.parseJARLLists(
            jccText: jccText,
            kuText: kuText,
            jcgText: jcgText,
            updatedAt: Date()
        )

        guard dataset.jccByPrefAndCity.count >= 500,
              dataset.kuByCityAndWard.count >= 100,
              dataset.jcgByPrefAndGun.count >= 200 else {
            throw UpdateError.invalidDataset(
                "市/区=\(dataset.jccByPrefAndCity.count), 政令区=\(dataset.kuByCityAndWard.count), 郡=\(dataset.jcgByPrefAndGun.count)"
            )
        }

        try? FileManager.default.createDirectory(at: cacheDir, withIntermediateDirectories: true)
        let data = try JSONEncoder().encode(dataset)
        try data.write(to: cacheDir.appendingPathComponent(cacheFilename), options: .atomic)
        return dataset
    }

    private nonisolated static func fetchAndPersistShichoDataset(cacheDir: URL) async throws -> JARLContestAreaDataset {
        let text = try await fetchText(from: shichoURL, label: "shicho-list.txt")
        let dataset = JARLContestNumberCatalog.parseShichoList(text, updatedAt: Date())
        guard dataset.entries.count >= 50 else {
            throw UpdateError.invalidDataset("shicho-list.txt 地域数=\(dataset.entries.count)")
        }
        try? FileManager.default.createDirectory(at: cacheDir, withIntermediateDirectories: true)
        let data = try JSONEncoder().encode(dataset)
        try data.write(to: cacheDir.appendingPathComponent(shichoCacheFilename), options: .atomic)
        return dataset
    }

    private nonisolated static func fetchText(from url: URL, label: String) async throws -> String {
        var request = URLRequest(url: url)
        request.timeoutInterval = 30
        request.setValue("QSLnote/1.0 (macOS)", forHTTPHeaderField: "User-Agent")

        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw UpdateError.badHTTPStatus(label, http.statusCode)
        }
        if let sjis = String(data: data, encoding: .shiftJIS) {
            return sjis
        }
        if let utf8 = String(data: data, encoding: .utf8) {
            return utf8
        }
        throw UpdateError.decodeFailed(label)
    }
}
