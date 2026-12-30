import Foundation
import Observation
import QSLnoteCore

@MainActor
@Observable
public final class CallsignLookupService {
    public private(set) var lotwCount: Int = 0
    public private(set) var eqslCount: Int = 0
    public private(set) var ctyEntityCount: Int = CTYDatabase.builtInFallback.entityCount
    public private(set) var lotwUpdatedAt: Date?
    public private(set) var eqslUpdatedAt: Date?
    public private(set) var ctyUpdatedAt: Date?
    public private(set) var isUsingDownloadedCTY: Bool = false

    public private(set) var isLoadingCache: Bool = false
    public private(set) var isUpdatingCaches: Bool = false
    public private(set) var isLookingUp: Bool = false
    public var cacheStatusMessage: String?
    public var cacheErrorMessage: String?
    public var lastLookupError: String?

    private var lotwUsers: [String: String] = [:]
    private var eqslMembers: Set<String> = []
    private var ctyDatabase: CTYDatabase = .builtInFallback
    private var didLoadCache = false

    private var qrzSessionKey: String?
    private var hamQTHSessionID: String?
    private var lookupCache: [String: CallsignLookupResult] = [:]

    private nonisolated static let lotwFilename = "lotw_user_activity.csv"
    private nonisolated static let eqslFilename = "eqsl_ag_members.txt"
    private nonisolated static let ctyFilename = "cty.dat"

    private struct CacheSnapshot: Sendable {
        let lotwUsers: [String: String]
        let lotwUpdatedAt: Date?
        let eqslMembers: Set<String>
        let eqslUpdatedAt: Date?
        let ctyDatabase: CTYDatabase?
        let ctyUpdatedAt: Date?
    }

    private struct ProviderFetchOutcome: Sendable {
        let result: CallsignLookupResult?
        let updatedSession: String?
        let errorMessage: String?
    }

    public enum LookupError: LocalizedError, Sendable {
        case badHTTPStatus(String, Int)
        case invalidEncoding(String)
        case emptyResult(String)
        case authFailed(String)

        public var errorDescription: String? {
            switch self {
            case .badHTTPStatus(let label, let code):
                return "\(label): HTTPエラー (\(code))"
            case .invalidEncoding(let label):
                return "\(label): 文字コードを解釈できませんでした。"
            case .emptyResult(let label):
                return "\(label): 取得データが0件でした。"
            case .authFailed(let msg):
                return msg
            }
        }
    }

    public init() {}

    public var hasLoTWCache: Bool { !lotwUsers.isEmpty }
    public var hasEQSLCache: Bool { !eqslMembers.isEmpty }

    public func loadLocalCachesIfNeeded() {
        guard !didLoadCache else { return }
        didLoadCache = true
        let cacheDir = AppStoragePaths.awardCacheDirectory
        isLoadingCache = true

        Task { @MainActor [weak self] in
            let snapshot = await Task.detached(priority: .utility) {
                Self.readDiskCaches(in: cacheDir)
            }.value
            guard let self else { return }
            if !snapshot.lotwUsers.isEmpty {
                self.lotwUsers = snapshot.lotwUsers
                self.lotwCount = snapshot.lotwUsers.count
                self.lotwUpdatedAt = snapshot.lotwUpdatedAt
            }
            if !snapshot.eqslMembers.isEmpty {
                self.eqslMembers = snapshot.eqslMembers
                self.eqslCount = snapshot.eqslMembers.count
                self.eqslUpdatedAt = snapshot.eqslUpdatedAt
            }
            if let cty = snapshot.ctyDatabase, cty.entityCount > 0 {
                self.ctyDatabase = cty
                self.ctyEntityCount = cty.entityCount
                self.ctyUpdatedAt = snapshot.ctyUpdatedAt
                self.isUsingDownloadedCTY = true
            }
            self.isLoadingCache = false
        }
    }

    public func refreshAllReferenceCaches() async {
        guard !isUpdatingCaches else { return }
        isUpdatingCaches = true
        cacheStatusMessage = nil
        cacheErrorMessage = nil
        defer { isUpdatingCaches = false }

        let cacheDir = AppStoragePaths.awardCacheDirectory
        var parts: [String] = []
        var errors: [String] = []

        do {
            let (map, dt) = try await Self.fetchLoTW(cacheDir: cacheDir)
            lotwUsers = map
            lotwCount = map.count
            lotwUpdatedAt = dt
            parts.append("LoTW \(map.count)件")
        } catch {
            errors.append(error.localizedDescription)
        }

        do {
            let (set, dt) = try await Self.fetchEQSL(cacheDir: cacheDir)
            eqslMembers = set
            eqslCount = set.count
            eqslUpdatedAt = dt
            parts.append("eQSL \(set.count)件")
        } catch {
            errors.append(error.localizedDescription)
        }

        do {
            let (db, dt) = try await Self.fetchCTY(cacheDir: cacheDir)
            ctyDatabase = db
            ctyEntityCount = db.entityCount
            ctyUpdatedAt = dt
            isUsingDownloadedCTY = true
            parts.append("cty.dat \(db.entityCount)エンティティ")
        } catch {
            errors.append(error.localizedDescription)
        }

        lookupCache.removeAll()
        if !parts.isEmpty {
            cacheStatusMessage = "辞書を更新しました（\(parts.joined(separator: " / "))）。"
        }
        if !errors.isEmpty {
            cacheErrorMessage = errors.joined(separator: " / ")
        }
    }

    public func refreshLoTWCache() async {
        guard !isUpdatingCaches else { return }
        isUpdatingCaches = true
        cacheStatusMessage = nil
        cacheErrorMessage = nil
        defer { isUpdatingCaches = false }
        do {
            let (map, dt) = try await Self.fetchLoTW(cacheDir: AppStoragePaths.awardCacheDirectory)
            lotwUsers = map
            lotwCount = map.count
            lotwUpdatedAt = dt
            cacheStatusMessage = "LoTWユーザーリストを更新しました（\(map.count)件）。"
        } catch {
            cacheErrorMessage = error.localizedDescription
        }
    }

    public func refreshEQSLCache() async {
        guard !isUpdatingCaches else { return }
        isUpdatingCaches = true
        cacheStatusMessage = nil
        cacheErrorMessage = nil
        defer { isUpdatingCaches = false }
        do {
            let (set, dt) = try await Self.fetchEQSL(cacheDir: AppStoragePaths.awardCacheDirectory)
            eqslMembers = set
            eqslCount = set.count
            eqslUpdatedAt = dt
            cacheStatusMessage = "eQSL AGリストを更新しました（\(set.count)件）。"
        } catch {
            cacheErrorMessage = error.localizedDescription
        }
    }

    public func refreshCTYCache() async {
        guard !isUpdatingCaches else { return }
        isUpdatingCaches = true
        cacheStatusMessage = nil
        cacheErrorMessage = nil
        defer { isUpdatingCaches = false }
        do {
            let (db, dt) = try await Self.fetchCTY(cacheDir: AppStoragePaths.awardCacheDirectory)
            ctyDatabase = db
            ctyEntityCount = db.entityCount
            ctyUpdatedAt = dt
            isUsingDownloadedCTY = true
            lookupCache.removeAll()
            cacheStatusMessage = "cty.datを更新しました（\(db.entityCount)エンティティ）。"
        } catch {
            cacheErrorMessage = error.localizedDescription
        }
    }

    public func membershipStatus(for callsign: String) -> (lotwLastUpload: String?, isEQSLAG: Bool) {
        let full = callsign.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard full.count >= 3 else { return (nil, false) }
        let base = RadioHelpers.baseCallsign(full).uppercased()

        let lotwDate = lotwUsers[full] ?? lotwUsers[base]
        let isEQSL = eqslMembers.contains(full) || eqslMembers.contains(base)
        return (lotwDate, isEQSL)
    }

    public func offlineCTYResult(for callsign: String) -> CallsignLookupResult? {
        let trimmed = callsign.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard trimmed.count >= 2,
              let match = CallsignLookupParsers.lookupCTY(callsign: trimmed, database: ctyDatabase) else {
            return nil
        }
        return CallsignLookupResult(
            sources: [isUsingDownloadedCTY ? "cty.dat" : "内蔵DXCC"],
            callsign: trimmed,
            dxcc: match.dxcc,
            country: match.country,
            continent: match.continent,
            cqZone: match.cqZone,
            ituZone: match.ituZone
        )
    }

    public func testConnection(
        provider: CallsignLookupProvider,
        username: String,
        password: String
    ) async -> Result<String, Error> {
        let user = username.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !user.isEmpty, !password.isEmpty else {
            return .failure(LookupError.authFailed("ユーザー名とパスワードを入力してください。"))
        }
        switch provider {
        case .qrz:
            do {
                let key = try await Self.loginQRZ(username: user, password: password)
                qrzSessionKey = key
                return .success("QRZ.com 認証成功")
            } catch {
                return .failure(error)
            }
        case .hamQTH:
            do {
                let sid = try await Self.loginHamQTH(username: user, password: password)
                hamQTHSessionID = sid
                return .success("HamQTH 認証成功")
            } catch {
                return .failure(error)
            }
        case .micJapan:
            return .success("総務省APIは認証不要で利用できます。")
        }
    }

    public func lookup(
        callsign rawCallsign: String,
        settings: CallsignLookupSettings,
        overrides: [JCCJCGOverride] = []
    ) async -> CallsignLookupResult? {
        let fullCall = rawCallsign.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let baseCall = RadioHelpers.baseCallsign(fullCall).uppercased()
        guard baseCall.count >= 3 else { return nil }

        let sig = [
            settings.enableQRZLookup ? "Q" : "",
            settings.enableHamQTHLookup ? "H" : "",
            settings.enableMICJapanLookup ? "M" : "",
            settings.enableCTYAutoFill ? "C" : "",
            settings.lookupPriority.map(\.rawValue).joined(separator: ",")
        ].joined(separator: "|")
        let cacheKey = "\(fullCall)#\(sig)"
        if let cached = lookupCache[cacheKey] {
            return cached
        }

        isLookingUp = true
        lastLookupError = nil
        defer { isLookingUp = false }

        var accumulated: CallsignLookupResult?
        var errors: [String] = []
        let isJapaneseCall = !RadioHelpers.jarlBureauSortKey(forCallsign: fullCall).isOverseas

        let priorityOrder = settings.lookupPriority.isEmpty ? CallsignLookupProvider.allCases : settings.lookupPriority

        for provider in priorityOrder {
            switch provider {
            case .qrz:
                guard settings.enableQRZLookup else { continue }
                let user = settings.qrzUsername.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !user.isEmpty,
                      let password = KeychainCredentialStore.loadPassword(account: user, service: .qrz),
                      !password.isEmpty else {
                    errors.append("QRZ: 認証情報未設定")
                    continue
                }
                let outcome = await Self.fetchQRZCallsign(
                    callsign: baseCall,
                    username: user,
                    password: password,
                    existingSessionKey: qrzSessionKey
                )
                qrzSessionKey = outcome.updatedSession
                if let res = outcome.result {
                    accumulated = accumulated.map { $0.merged(with: res) } ?? res
                } else if let err = outcome.errorMessage {
                    errors.append("QRZ: \(err)")
                }

            case .hamQTH:
                guard settings.enableHamQTHLookup else { continue }
                let user = settings.hamQTHUsername.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !user.isEmpty,
                      let password = KeychainCredentialStore.loadPassword(account: user, service: .hamQTH),
                      !password.isEmpty else {
                    errors.append("HamQTH: 認証情報未設定")
                    continue
                }
                let outcome = await Self.fetchHamQTHCallsign(
                    callsign: baseCall,
                    username: user,
                    password: password,
                    existingSessionID: hamQTHSessionID
                )
                hamQTHSessionID = outcome.updatedSession
                if let res = outcome.result {
                    accumulated = accumulated.map { $0.merged(with: res) } ?? res
                } else if let err = outcome.errorMessage {
                    errors.append("HamQTH: \(err)")
                }

            case .micJapan:
                guard settings.enableMICJapanLookup, isJapaneseCall else { continue }
                let outcome = await Self.fetchMICJapan(callsign: fullCall, overrides: overrides)
                if let res = outcome.result {
                    accumulated = accumulated.map { $0.merged(with: res) } ?? res
                } else if let err = outcome.errorMessage {
                    errors.append("総務省API: \(err)")
                }
            }
        }

        // Fallback to offline cty.dat
        if settings.enableCTYAutoFill, let ctyRes = offlineCTYResult(for: fullCall) {
            accumulated = accumulated.map { $0.merged(with: ctyRes) } ?? ctyRes
        }

        // Enrich with offline LoTW / eQSL badge flags
        let member = membershipStatus(for: fullCall)
        if member.lotwLastUpload != nil || member.isEQSLAG {
            let badgeRes = CallsignLookupResult(
                callsign: fullCall,
                usesLoTW: member.lotwLastUpload != nil ? true : nil,
                usesEQSL: member.isEQSLAG ? true : nil
            )
            accumulated = accumulated.map { $0.merged(with: badgeRes) } ?? badgeRes
        }

        if let accumulated, !accumulated.isEmpty {
            if lookupCache.count > 200 {
                lookupCache.removeAll()
            }
            lookupCache[cacheKey] = accumulated
        }
        if !errors.isEmpty && (accumulated == nil || accumulated?.sources.allSatisfy({ $0 == "cty.dat" || $0 == "内蔵DXCC" }) == true) {
            lastLookupError = errors.joined(separator: " / ")
        }
        return accumulated
    }

    public func clearSessionCache() {
        qrzSessionKey = nil
        hamQTHSessionID = nil
        lookupCache.removeAll()
    }

    // MARK: - Nonisolated Disk / Network Helpers

    private nonisolated static func readDiskCaches(in cacheDir: URL) -> CacheSnapshot {
        let fm = FileManager.default

        var lotwMap: [String: String] = [:]
        var lotwDate: Date?
        let lotwURL = cacheDir.appendingPathComponent(lotwFilename)
        if fm.fileExists(atPath: lotwURL.path),
           let data = try? Data(contentsOf: lotwURL),
           let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) {
            lotwMap = CallsignLookupParsers.parseLoTWUserActivityCSV(text)
            lotwDate = (try? fm.attributesOfItem(atPath: lotwURL.path))?[.modificationDate] as? Date
        }

        var eqslSet: Set<String> = []
        var eqslDate: Date?
        let eqslURL = cacheDir.appendingPathComponent(eqslFilename)
        if fm.fileExists(atPath: eqslURL.path),
           let data = try? Data(contentsOf: eqslURL),
           let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) {
            eqslSet = CallsignLookupParsers.parseEQSLAGMemberList(text)
            eqslDate = (try? fm.attributesOfItem(atPath: eqslURL.path))?[.modificationDate] as? Date
        }

        var ctyDB: CTYDatabase?
        var ctyDate: Date?
        let ctyURL = cacheDir.appendingPathComponent(ctyFilename)
        if fm.fileExists(atPath: ctyURL.path),
           let data = try? Data(contentsOf: ctyURL),
           let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) {
            let parsed = CallsignLookupParsers.parseCTYDat(text)
            if parsed.entityCount > 0 {
                ctyDB = parsed
                ctyDate = (try? fm.attributesOfItem(atPath: ctyURL.path))?[.modificationDate] as? Date
            }
        }

        return CacheSnapshot(
            lotwUsers: lotwMap,
            lotwUpdatedAt: lotwDate,
            eqslMembers: eqslSet,
            eqslUpdatedAt: eqslDate,
            ctyDatabase: ctyDB,
            ctyUpdatedAt: ctyDate
        )
    }

    private nonisolated static func fetchData(from url: URL, label: String, timeout: TimeInterval = 30) async throws -> Data {
        var req = URLRequest(url: url)
        req.timeoutInterval = timeout
        req.setValue("QSLnote/1.0 (macOS)", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession.shared.data(for: req)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw LookupError.badHTTPStatus(label, http.statusCode)
        }
        return data
    }

    private nonisolated static func fetchLoTW(cacheDir: URL) async throws -> ([String: String], Date) {
        let data = try await fetchData(from: CallsignLookupExternalLinks.lotwUserActivityURL, label: "LoTW", timeout: 45)
        guard let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) else {
            throw LookupError.invalidEncoding("LoTW")
        }
        let parsed = CallsignLookupParsers.parseLoTWUserActivityCSV(text)
        guard !parsed.isEmpty else { throw LookupError.emptyResult("LoTW") }
        try? FileManager.default.createDirectory(at: cacheDir, withIntermediateDirectories: true)
        try data.write(to: cacheDir.appendingPathComponent(lotwFilename), options: .atomic)
        return (parsed, Date())
    }

    private nonisolated static func fetchEQSL(cacheDir: URL) async throws -> (Set<String>, Date) {
        let data = try await fetchData(from: CallsignLookupExternalLinks.eqslAGMemberListURL, label: "eQSL", timeout: 45)
        guard let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) else {
            throw LookupError.invalidEncoding("eQSL")
        }
        let parsed = CallsignLookupParsers.parseEQSLAGMemberList(text)
        guard !parsed.isEmpty else { throw LookupError.emptyResult("eQSL") }
        try? FileManager.default.createDirectory(at: cacheDir, withIntermediateDirectories: true)
        try data.write(to: cacheDir.appendingPathComponent(eqslFilename), options: .atomic)
        return (parsed, Date())
    }

    private nonisolated static func fetchCTY(cacheDir: URL) async throws -> (CTYDatabase, Date) {
        let data = try await fetchData(from: CallsignLookupExternalLinks.ctyDatURL, label: "cty.dat", timeout: 30)
        guard let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) else {
            throw LookupError.invalidEncoding("cty.dat")
        }
        let parsed = CallsignLookupParsers.parseCTYDat(text)
        guard parsed.entityCount > 0 else { throw LookupError.emptyResult("cty.dat") }
        try? FileManager.default.createDirectory(at: cacheDir, withIntermediateDirectories: true)
        try data.write(to: cacheDir.appendingPathComponent(ctyFilename), options: .atomic)
        return (parsed, Date())
    }

    private nonisolated static func loginQRZ(username: String, password: String) async throws -> String {
        var comps = URLComponents(url: CallsignLookupExternalLinks.qrzXMLEndpoint, resolvingAgainstBaseURL: false)!
        comps.queryItems = [
            URLQueryItem(name: "username", value: username),
            URLQueryItem(name: "password", value: password),
            URLQueryItem(name: "agent", value: "QSLnote1.0")
        ]
        let data = try await fetchData(from: comps.url!, label: "QRZ.com", timeout: 15)
        guard let xml = String(data: data, encoding: .utf8) else {
            throw LookupError.invalidEncoding("QRZ.com")
        }
        let resp = CallsignLookupParsers.parseQRZSessionResponse(xml)
        if let key = resp.key {
            return key
        }
        throw LookupError.authFailed(resp.error ?? "QRZ.com ログインに失敗しました。")
    }

    private nonisolated static func fetchQRZCallsign(
        callsign: String,
        username: String,
        password: String,
        existingSessionKey: String?
    ) async -> ProviderFetchOutcome {
        var sessionKey = existingSessionKey
        for attempt in 0..<2 {
            do {
                if sessionKey == nil {
                    sessionKey = try await loginQRZ(username: username, password: password)
                }
                var comps = URLComponents(url: CallsignLookupExternalLinks.qrzXMLEndpoint, resolvingAgainstBaseURL: false)!
                comps.queryItems = [
                    URLQueryItem(name: "s", value: sessionKey),
                    URLQueryItem(name: "callsign", value: callsign)
                ]
                let data = try await fetchData(from: comps.url!, label: "QRZ.com", timeout: 15)
                guard let xml = String(data: data, encoding: .utf8) else {
                    return ProviderFetchOutcome(result: nil, updatedSession: sessionKey, errorMessage: "XML解析エラー")
                }
                let parsed = CallsignLookupParsers.parseQRZCallsignXML(xml)
                if parsed.sessionInvalid && attempt == 0 {
                    sessionKey = nil
                    continue
                }
                return ProviderFetchOutcome(result: parsed.result, updatedSession: sessionKey, errorMessage: parsed.error)
            } catch {
                return ProviderFetchOutcome(result: nil, updatedSession: nil, errorMessage: error.localizedDescription)
            }
        }
        return ProviderFetchOutcome(result: nil, updatedSession: sessionKey, errorMessage: "セッション再取得に失敗")
    }

    private nonisolated static func loginHamQTH(username: String, password: String) async throws -> String {
        var comps = URLComponents(url: CallsignLookupExternalLinks.hamQTHXMLEndpoint, resolvingAgainstBaseURL: false)!
        comps.queryItems = [
            URLQueryItem(name: "u", value: username),
            URLQueryItem(name: "p", value: password)
        ]
        let data = try await fetchData(from: comps.url!, label: "HamQTH", timeout: 15)
        guard let xml = String(data: data, encoding: .utf8) else {
            throw LookupError.invalidEncoding("HamQTH")
        }
        let resp = CallsignLookupParsers.parseHamQTHSessionResponse(xml)
        if let sid = resp.sessionID {
            return sid
        }
        throw LookupError.authFailed(resp.error ?? "HamQTH ログインに失敗しました。")
    }

    private nonisolated static func fetchHamQTHCallsign(
        callsign: String,
        username: String,
        password: String,
        existingSessionID: String?
    ) async -> ProviderFetchOutcome {
        var sessionID = existingSessionID
        for attempt in 0..<2 {
            do {
                if sessionID == nil {
                    sessionID = try await loginHamQTH(username: username, password: password)
                }
                var comps = URLComponents(url: CallsignLookupExternalLinks.hamQTHXMLEndpoint, resolvingAgainstBaseURL: false)!
                comps.queryItems = [
                    URLQueryItem(name: "id", value: sessionID),
                    URLQueryItem(name: "callsign", value: callsign),
                    URLQueryItem(name: "prg", value: "QSLnote")
                ]
                let data = try await fetchData(from: comps.url!, label: "HamQTH", timeout: 15)
                guard let xml = String(data: data, encoding: .utf8) else {
                    return ProviderFetchOutcome(result: nil, updatedSession: sessionID, errorMessage: "XML解析エラー")
                }
                let parsed = CallsignLookupParsers.parseHamQTHCallsignXML(xml)
                if parsed.sessionInvalid && attempt == 0 {
                    sessionID = nil
                    continue
                }
                return ProviderFetchOutcome(result: parsed.result, updatedSession: sessionID, errorMessage: parsed.error)
            } catch {
                return ProviderFetchOutcome(result: nil, updatedSession: nil, errorMessage: error.localizedDescription)
            }
        }
        return ProviderFetchOutcome(result: nil, updatedSession: sessionID, errorMessage: "セッション再取得に失敗")
    }

    private nonisolated static func fetchMICJapan(
        callsign: String,
        overrides: [JCCJCGOverride]
    ) async -> ProviderFetchOutcome {
        guard let url = CallsignLookupExternalLinks.micJapanURL(for: callsign) else {
            return ProviderFetchOutcome(result: nil, updatedSession: nil, errorMessage: "コールサイン形式エラー")
        }
        do {
            let data = try await fetchData(from: url, label: "総務省API", timeout: 15)
            let result = CallsignLookupParsers.parseMICJapanJSON(data, requestedCallsign: callsign, overrides: overrides)
            return ProviderFetchOutcome(result: result, updatedSession: nil, errorMessage: nil)
        } catch {
            return ProviderFetchOutcome(result: nil, updatedSession: nil, errorMessage: error.localizedDescription)
        }
    }
}
