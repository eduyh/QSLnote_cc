import Foundation
import SQLite3

public enum SQLiteError: LocalizedError, Sendable {
    case openFailed(String)
    case executeFailed(String)
    case prepareFailed(String)
    case stepFailed(String)
    case encodingFailed(String)

    public var errorDescription: String? {
        switch self {
        case .openFailed(let msg): return "SQLiteを開けませんでした: \(msg)"
        case .executeFailed(let msg): return "SQLite実行エラー: \(msg)"
        case .prepareFailed(let msg): return "SQLiteクエリ準備エラー: \(msg)"
        case .stepFailed(let msg): return "SQLite処理エラー: \(msg)"
        case .encodingFailed(let msg): return "データ変換エラー: \(msg)"
        }
    }
}

public struct DatabaseIntegrityReport: Sendable, Equatable {
    public let checkedAt: Date
    public let isFullCheck: Bool
    public let sqliteIntegrityOK: Bool
    public let sqliteMessages: [String]
    public let totalQSORows: Int
    public let corruptedQSOIDs: [String]
    public let totalTemplateRows: Int
    public let corruptedTemplateIDs: [String]
    public let stationProfileCorrupted: Bool
    public let jccOverridesCorrupted: Bool
    public let stationPresetsCorrupted: Bool
    public let bandPlanCorrupted: Bool

    public var hasIssues: Bool {
        !sqliteIntegrityOK
            || !corruptedQSOIDs.isEmpty
            || !corruptedTemplateIDs.isEmpty
            || stationProfileCorrupted
            || jccOverridesCorrupted
            || stationPresetsCorrupted
            || bandPlanCorrupted
    }

    public var summaryText: String {
        if !hasIssues {
            let modeLabel = isFullCheck ? "完全チェック" : "起動チェック"
            return "正常 (\(modeLabel): QSO \(totalQSORows)件 / テンプレート \(totalTemplateRows)件)"
        }
        var parts: [String] = []
        if !sqliteIntegrityOK {
            parts.append("SQLite構造異常(\(sqliteMessages.first ?? "error"))")
        }
        if !corruptedQSOIDs.isEmpty {
            parts.append("破損QSO \(corruptedQSOIDs.count)件")
        }
        if !corruptedTemplateIDs.isEmpty {
            parts.append("破損テンプレート \(corruptedTemplateIDs.count)件")
        }
        if stationProfileCorrupted {
            parts.append("自局設定JSON破損")
        }
        if jccOverridesCorrupted {
            parts.append("JCC/JCG設定JSON破損")
        }
        if stationPresetsCorrupted {
            parts.append("運用プリセットJSON破損")
        }
        if bandPlanCorrupted {
            parts.append("バンドプランJSON破損")
        }
        return "異常検知: " + parts.joined(separator: " / ")
    }
}

public enum AppStoragePaths {
    public static var appSupportDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = base.appendingPathComponent("QSLnote", isDirectory: true)
        let legacyDir = base.appendingPathComponent("HAMLogMac", isDirectory: true)
        migrateLegacyDataIfNeeded(from: legacyDir, to: dir)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    public static var databaseURL: URL {
        appSupportDirectory.appendingPathComponent("qslnote.sqlite")
    }

    /// Copies legacy `HAMLogMac` SQLite database and `CardAssets` into the `QSLnote` folder
    /// when `qslnote.sqlite` does not yet exist. The legacy folder is preserved as a backup.
    public static func migrateLegacyDataIfNeeded(from legacyDir: URL, to targetDir: URL) {
        let fm = FileManager.default
        let targetDB = targetDir.appendingPathComponent("qslnote.sqlite")
        let legacyDB = legacyDir.appendingPathComponent("hamlog.sqlite")
        guard !fm.fileExists(atPath: targetDB.path),
              fm.fileExists(atPath: legacyDB.path) else {
            return
        }

        do {
            try fm.createDirectory(at: targetDir, withIntermediateDirectories: true)
            let dbPairs = [
                ("hamlog.sqlite", "qslnote.sqlite"),
                ("hamlog.sqlite-wal", "qslnote.sqlite-wal"),
                ("hamlog.sqlite-shm", "qslnote.sqlite-shm")
            ]
            for (oldName, newName) in dbPairs {
                let src = legacyDir.appendingPathComponent(oldName)
                let dst = targetDir.appendingPathComponent(newName)
                if fm.fileExists(atPath: src.path), !fm.fileExists(atPath: dst.path) {
                    try fm.copyItem(at: src, to: dst)
                }
            }

            let legacyAssets = legacyDir.appendingPathComponent("CardAssets", isDirectory: true)
            if fm.fileExists(atPath: legacyAssets.path) {
                let targetAssets = targetDir.appendingPathComponent("CardAssets", isDirectory: true)
                try fm.createDirectory(at: targetAssets, withIntermediateDirectories: true)
                let items = (try? fm.contentsOfDirectory(at: legacyAssets, includingPropertiesForKeys: nil)) ?? []
                for item in items {
                    let dst = targetAssets.appendingPathComponent(item.lastPathComponent)
                    if !fm.fileExists(atPath: dst.path) {
                        try? fm.copyItem(at: item, to: dst)
                    }
                }
            }
        } catch {
            // Keep running cleanly; legacy data remains untouched.
        }
    }

    public static var cardAssetsDirectory: URL {
        let dir = appSupportDirectory.appendingPathComponent("CardAssets", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    public static var awardCacheDirectory: URL {
        let dir = appSupportDirectory.appendingPathComponent("AwardCache", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    public static func copyImageToCardAssets(from sourceURL: URL) throws -> String {
        let ext = sourceURL.pathExtension.isEmpty ? "png" : sourceURL.pathExtension.lowercased()
        let filename = "bg-\(UUID().uuidString).\(ext)"
        let destination = cardAssetsDirectory.appendingPathComponent(filename)
        try FileManager.default.copyItem(at: sourceURL, to: destination)
        return filename
    }

    public static func urlForCardAsset(filename: String?) -> URL? {
        guard let filename, !filename.isEmpty else { return nil }
        let url = cardAssetsDirectory.appendingPathComponent(filename)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    /// Removes orphaned `bg-*` files from `CardAssets/` not referenced by any template.
    @discardableResult
    public static func cleanupUnusedCardAssets(referencedFilenames: Set<String>, in directory: URL? = nil) -> Int {
        let dir = directory ?? cardAssetsDirectory
        guard let contents = try? FileManager.default.contentsOfDirectory(
            at: dir,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) else {
            return 0
        }

        var removed = 0
        for fileURL in contents {
            let name = fileURL.lastPathComponent
            guard name.hasPrefix("bg-"), !referencedFilenames.contains(name) else { continue }
            if (try? FileManager.default.removeItem(at: fileURL)) != nil {
                removed += 1
            }
        }
        return removed
    }
}

private let SQLITE_TRANSIENT_DESTRUCTOR = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

public final class SQLiteDatabase: @unchecked Sendable {
    private let lock = NSLock()
    private var db: OpaquePointer?
    public let path: String

    private let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        return e
    }()

    private let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()

    public init(path: String = ":memory:") throws {
        self.path = path
        if path != ":memory:" {
            let parent = URL(fileURLWithPath: path).deletingLastPathComponent()
            try? FileManager.default.createDirectory(at: parent, withIntermediateDirectories: true)
        }
        var handle: OpaquePointer?
        let rc = sqlite3_open_v2(path, &handle, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_FULLMUTEX, nil)
        guard rc == SQLITE_OK, let handle else {
            let msg = handle.map { String(cString: sqlite3_errmsg($0)) } ?? "code \(rc)"
            if let handle { sqlite3_close(handle) }
            throw SQLiteError.openFailed(msg)
        }
        self.db = handle
        try migrate()
        try ensureBuiltInTemplates()
    }

    deinit {
        if let db {
            sqlite3_close(db)
        }
    }

    private func errorMessage() -> String {
        guard let db else { return "DB closed" }
        return String(cString: sqlite3_errmsg(db))
    }

    private func executeLocked(_ sql: String) throws {
        var errMsg: UnsafeMutablePointer<CChar>?
        let rc = sqlite3_exec(db, sql, nil, nil, &errMsg)
        if rc != SQLITE_OK {
            let msg = errMsg.map { String(cString: $0) } ?? errorMessage()
            if let errMsg { sqlite3_free(errMsg) }
            throw SQLiteError.executeFailed(msg)
        }
    }

    private func migrate() throws {
        lock.lock()
        defer { lock.unlock() }

        try executeLocked("""
            PRAGMA journal_mode = WAL;
            PRAGMA foreign_keys = ON;

            CREATE TABLE IF NOT EXISTS qsos (
                id TEXT PRIMARY KEY NOT NULL,
                callsign TEXT NOT NULL,
                qso_timestamp REAL NOT NULL,
                band TEXT NOT NULL,
                mode TEXT NOT NULL,
                paper_qsl_sent INTEGER NOT NULL DEFAULT 0,
                paper_qsl_rcvd INTEGER NOT NULL DEFAULT 0,
                eqsl_sent INTEGER NOT NULL DEFAULT 0,
                eqsl_rcvd INTEGER NOT NULL DEFAULT 0,
                lotw_sent INTEGER NOT NULL DEFAULT 0,
                lotw_rcvd INTEGER NOT NULL DEFAULT 0,
                custom_eqsl_sent INTEGER NOT NULL DEFAULT 0,
                custom_eqsl_rcvd INTEGER NOT NULL DEFAULT 0,
                updated_at REAL NOT NULL,
                payload_json TEXT NOT NULL
            );

            CREATE INDEX IF NOT EXISTS idx_qsos_timestamp ON qsos(qso_timestamp DESC);
            CREATE INDEX IF NOT EXISTS idx_qsos_callsign ON qsos(callsign);

            CREATE TABLE IF NOT EXISTS card_templates (
                id TEXT PRIMARY KEY NOT NULL,
                name TEXT NOT NULL,
                updated_at REAL NOT NULL,
                payload_json TEXT NOT NULL
            );

            CREATE TABLE IF NOT EXISTS app_settings (
                key TEXT PRIMARY KEY NOT NULL,
                value_json TEXT NOT NULL
            );
        """)
    }

    private func ensureBuiltInTemplates() throws {
        let existing = try fetchTemplates()
        if existing.isEmpty {
            for tpl in QSLCardTemplate.builtInTemplates {
                try upsertTemplate(tpl)
            }
        }
    }

    // MARK: - QSO CRUD

    public func fetchAllQSOs() throws -> [QSORecord] {
        lock.lock()
        defer { lock.unlock() }

        let sql = "SELECT payload_json FROM qsos ORDER BY qso_timestamp DESC, callsign ASC;"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            throw SQLiteError.prepareFailed(errorMessage())
        }
        defer { sqlite3_finalize(stmt) }

        var results: [QSORecord] = []
        while true {
            let rc = sqlite3_step(stmt)
            if rc == SQLITE_ROW {
                if let cStr = sqlite3_column_text(stmt, 0) {
                    let json = String(cString: cStr)
                    if let data = json.data(using: .utf8),
                       let record = try? decoder.decode(QSORecord.self, from: data) {
                        results.append(record)
                    }
                }
            } else if rc == SQLITE_DONE {
                break
            } else {
                throw SQLiteError.stepFailed(errorMessage())
            }
        }
        return results
    }

    public func upsertQSO(_ qso: QSORecord) throws {
        try upsertQSOs([qso])
    }

    public func upsertQSOs(_ qsos: [QSORecord]) throws {
        guard !qsos.isEmpty else { return }
        lock.lock()
        defer { lock.unlock() }

        let sql = """
            INSERT INTO qsos (
                id, callsign, qso_timestamp, band, mode,
                paper_qsl_sent, paper_qsl_rcvd,
                eqsl_sent, eqsl_rcvd,
                lotw_sent, lotw_rcvd,
                custom_eqsl_sent, custom_eqsl_rcvd,
                updated_at, payload_json
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(id) DO UPDATE SET
                callsign = excluded.callsign,
                qso_timestamp = excluded.qso_timestamp,
                band = excluded.band,
                mode = excluded.mode,
                paper_qsl_sent = excluded.paper_qsl_sent,
                paper_qsl_rcvd = excluded.paper_qsl_rcvd,
                eqsl_sent = excluded.eqsl_sent,
                eqsl_rcvd = excluded.eqsl_rcvd,
                lotw_sent = excluded.lotw_sent,
                lotw_rcvd = excluded.lotw_rcvd,
                custom_eqsl_sent = excluded.custom_eqsl_sent,
                custom_eqsl_rcvd = excluded.custom_eqsl_rcvd,
                updated_at = excluded.updated_at,
                payload_json = excluded.payload_json;
        """

        try executeLocked("BEGIN IMMEDIATE TRANSACTION;")
        do {
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
                throw SQLiteError.prepareFailed(errorMessage())
            }
            defer { sqlite3_finalize(stmt) }

            for qso in qsos {
                let data = try encoder.encode(qso)
                guard let json = String(data: data, encoding: .utf8) else {
                    throw SQLiteError.encodingFailed("QSO JSON encoding failed")
                }

                sqlite3_reset(stmt)
                sqlite3_clear_bindings(stmt)

                sqlite3_bind_text(stmt, 1, qso.id.uuidString, -1, SQLITE_TRANSIENT_DESTRUCTOR)
                sqlite3_bind_text(stmt, 2, qso.callsign, -1, SQLITE_TRANSIENT_DESTRUCTOR)
                sqlite3_bind_double(stmt, 3, qso.qsoDateTime.timeIntervalSince1970)
                sqlite3_bind_text(stmt, 4, qso.band, -1, SQLITE_TRANSIENT_DESTRUCTOR)
                sqlite3_bind_text(stmt, 5, qso.canonicalMode, -1, SQLITE_TRANSIENT_DESTRUCTOR)
                sqlite3_bind_int(stmt, 6, qso.paperQslSent ? 1 : 0)
                sqlite3_bind_int(stmt, 7, qso.paperQslRcvd ? 1 : 0)
                sqlite3_bind_int(stmt, 8, qso.eqslSent ? 1 : 0)
                sqlite3_bind_int(stmt, 9, qso.eqslRcvd ? 1 : 0)
                sqlite3_bind_int(stmt, 10, qso.lotwSent ? 1 : 0)
                sqlite3_bind_int(stmt, 11, qso.lotwRcvd ? 1 : 0)
                sqlite3_bind_int(stmt, 12, qso.customEqslSent ? 1 : 0)
                sqlite3_bind_int(stmt, 13, qso.customEqslRcvd ? 1 : 0)
                sqlite3_bind_double(stmt, 14, qso.updatedAt.timeIntervalSince1970)
                sqlite3_bind_text(stmt, 15, json, -1, SQLITE_TRANSIENT_DESTRUCTOR)

                guard sqlite3_step(stmt) == SQLITE_DONE else {
                    throw SQLiteError.stepFailed(errorMessage())
                }
            }
            try executeLocked("COMMIT;")
        } catch {
            try? executeLocked("ROLLBACK;")
            throw error
        }
    }

    public func deleteQSOs(ids: [UUID]) throws {
        guard !ids.isEmpty else { return }
        lock.lock()
        defer { lock.unlock() }

        let sql = "DELETE FROM qsos WHERE id = ?;"
        try executeLocked("BEGIN IMMEDIATE TRANSACTION;")
        do {
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
                throw SQLiteError.prepareFailed(errorMessage())
            }
            defer { sqlite3_finalize(stmt) }

            for id in ids {
                sqlite3_reset(stmt)
                sqlite3_clear_bindings(stmt)
                sqlite3_bind_text(stmt, 1, id.uuidString, -1, SQLITE_TRANSIENT_DESTRUCTOR)
                guard sqlite3_step(stmt) == SQLITE_DONE else {
                    throw SQLiteError.stepFailed(errorMessage())
                }
            }
            try executeLocked("COMMIT;")
        } catch {
            try? executeLocked("ROLLBACK;")
            throw error
        }
    }

    // MARK: - Templates

    public func fetchTemplates() throws -> [QSLCardTemplate] {
        lock.lock()
        defer { lock.unlock() }

        let sql = "SELECT payload_json FROM card_templates ORDER BY name ASC;"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            throw SQLiteError.prepareFailed(errorMessage())
        }
        defer { sqlite3_finalize(stmt) }

        var results: [QSLCardTemplate] = []
        while true {
            let rc = sqlite3_step(stmt)
            if rc == SQLITE_ROW {
                if let cStr = sqlite3_column_text(stmt, 0) {
                    let json = String(cString: cStr)
                    if let data = json.data(using: .utf8),
                       let tpl = try? decoder.decode(QSLCardTemplate.self, from: data) {
                        results.append(tpl)
                    }
                }
            } else if rc == SQLITE_DONE {
                break
            } else {
                throw SQLiteError.stepFailed(errorMessage())
            }
        }
        return results
    }

    public func upsertTemplate(_ template: QSLCardTemplate) throws {
        lock.lock()
        defer { lock.unlock() }

        let sql = """
            INSERT INTO card_templates (id, name, updated_at, payload_json)
            VALUES (?, ?, ?, ?)
            ON CONFLICT(id) DO UPDATE SET
                name = excluded.name,
                updated_at = excluded.updated_at,
                payload_json = excluded.payload_json;
        """

        let data = try encoder.encode(template)
        guard let json = String(data: data, encoding: .utf8) else {
            throw SQLiteError.encodingFailed("Template JSON encoding failed")
        }

        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            throw SQLiteError.prepareFailed(errorMessage())
        }
        defer { sqlite3_finalize(stmt) }

        sqlite3_bind_text(stmt, 1, template.id.uuidString, -1, SQLITE_TRANSIENT_DESTRUCTOR)
        sqlite3_bind_text(stmt, 2, template.name, -1, SQLITE_TRANSIENT_DESTRUCTOR)
        sqlite3_bind_double(stmt, 3, template.updatedAt.timeIntervalSince1970)
        sqlite3_bind_text(stmt, 4, json, -1, SQLITE_TRANSIENT_DESTRUCTOR)

        guard sqlite3_step(stmt) == SQLITE_DONE else {
            throw SQLiteError.stepFailed(errorMessage())
        }
    }

    public func deleteTemplate(id: UUID) throws {
        lock.lock()
        defer { lock.unlock() }

        let sql = "DELETE FROM card_templates WHERE id = ?;"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            throw SQLiteError.prepareFailed(errorMessage())
        }
        defer { sqlite3_finalize(stmt) }

        sqlite3_bind_text(stmt, 1, id.uuidString, -1, SQLITE_TRANSIENT_DESTRUCTOR)
        guard sqlite3_step(stmt) == SQLITE_DONE else {
            throw SQLiteError.stepFailed(errorMessage())
        }
    }

    // MARK: - Settings

    public func loadStationProfile() throws -> StationProfile {
        lock.lock()
        defer { lock.unlock() }

        let sql = "SELECT value_json FROM app_settings WHERE key = 'station_profile';"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            throw SQLiteError.prepareFailed(errorMessage())
        }
        defer { sqlite3_finalize(stmt) }

        if sqlite3_step(stmt) == SQLITE_ROW, let cStr = sqlite3_column_text(stmt, 0) {
            let json = String(cString: cStr)
            if let data = json.data(using: .utf8),
               let profile = try? decoder.decode(StationProfile.self, from: data) {
                return profile
            }
        }
        return StationProfile()
    }

    public func saveStationProfile(_ profile: StationProfile) throws {
        lock.lock()
        defer { lock.unlock() }

        let sql = """
            INSERT INTO app_settings (key, value_json) VALUES ('station_profile', ?)
            ON CONFLICT(key) DO UPDATE SET value_json = excluded.value_json;
        """
        let data = try encoder.encode(profile)
        guard let json = String(data: data, encoding: .utf8) else {
            throw SQLiteError.encodingFailed("Profile JSON encoding failed")
        }

        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            throw SQLiteError.prepareFailed(errorMessage())
        }
        defer { sqlite3_finalize(stmt) }

        sqlite3_bind_text(stmt, 1, json, -1, SQLITE_TRANSIENT_DESTRUCTOR)
        guard sqlite3_step(stmt) == SQLITE_DONE else {
            throw SQLiteError.stepFailed(errorMessage())
        }
    }

    // MARK: - JCC/JCG User Overrides

    public func loadJCCJCGOverrides() throws -> [JCCJCGOverride] {
        lock.lock()
        defer { lock.unlock() }

        let sql = "SELECT value_json FROM app_settings WHERE key = 'jcc_jcg_overrides';"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            throw SQLiteError.prepareFailed(errorMessage())
        }
        defer { sqlite3_finalize(stmt) }

        if sqlite3_step(stmt) == SQLITE_ROW, let cStr = sqlite3_column_text(stmt, 0) {
            let json = String(cString: cStr)
            if let data = json.data(using: .utf8) {
                return try decoder.decode([JCCJCGOverride].self, from: data)
            }
        }
        return []
    }

    public func saveJCCJCGOverrides(_ overrides: [JCCJCGOverride]) throws {
        lock.lock()
        defer { lock.unlock() }

        let sql = """
            INSERT INTO app_settings (key, value_json) VALUES ('jcc_jcg_overrides', ?)
            ON CONFLICT(key) DO UPDATE SET value_json = excluded.value_json;
        """
        let data = try encoder.encode(overrides)
        guard let json = String(data: data, encoding: .utf8) else {
            throw SQLiteError.encodingFailed("JCC/JCG overrides JSON encoding failed")
        }

        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            throw SQLiteError.prepareFailed(errorMessage())
        }
        defer { sqlite3_finalize(stmt) }

        sqlite3_bind_text(stmt, 1, json, -1, SQLITE_TRANSIENT_DESTRUCTOR)
        guard sqlite3_step(stmt) == SQLITE_DONE else {
            throw SQLiteError.stepFailed(errorMessage())
        }
    }

    // MARK: - Station Presets

    public func loadStationPresets() throws -> [StationPreset] {
        lock.lock()
        defer { lock.unlock() }

        let sql = "SELECT value_json FROM app_settings WHERE key = 'station_presets';"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            throw SQLiteError.prepareFailed(errorMessage())
        }
        defer { sqlite3_finalize(stmt) }

        if sqlite3_step(stmt) == SQLITE_ROW, let cStr = sqlite3_column_text(stmt, 0) {
            let json = String(cString: cStr)
            if let data = json.data(using: .utf8) {
                return try decoder.decode([StationPreset].self, from: data)
            }
        }
        return []
    }

    public func saveStationPresets(_ presets: [StationPreset]) throws {
        lock.lock()
        defer { lock.unlock() }

        let sql = """
            INSERT INTO app_settings (key, value_json) VALUES ('station_presets', ?)
            ON CONFLICT(key) DO UPDATE SET value_json = excluded.value_json;
        """
        let data = try encoder.encode(presets)
        guard let json = String(data: data, encoding: .utf8) else {
            throw SQLiteError.encodingFailed("Station presets JSON encoding failed")
        }

        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            throw SQLiteError.prepareFailed(errorMessage())
        }
        defer { sqlite3_finalize(stmt) }

        sqlite3_bind_text(stmt, 1, json, -1, SQLITE_TRANSIENT_DESTRUCTOR)
        guard sqlite3_step(stmt) == SQLITE_DONE else {
            throw SQLiteError.stepFailed(errorMessage())
        }
    }

    // MARK: - Custom Band Plan

    public func loadCustomBandPlan() throws -> [RadioHelpers.BandDefinition] {
        lock.lock()
        defer { lock.unlock() }

        let sql = "SELECT value_json FROM app_settings WHERE key = 'band_plan_overrides';"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            throw SQLiteError.prepareFailed(errorMessage())
        }
        defer { sqlite3_finalize(stmt) }

        if sqlite3_step(stmt) == SQLITE_ROW, let cStr = sqlite3_column_text(stmt, 0) {
            let json = String(cString: cStr)
            if let data = json.data(using: .utf8) {
                return try decoder.decode([RadioHelpers.BandDefinition].self, from: data)
            }
        }
        return []
    }

    public func saveCustomBandPlan(_ bands: [RadioHelpers.BandDefinition]) throws {
        lock.lock()
        defer { lock.unlock() }

        let sql = """
            INSERT INTO app_settings (key, value_json) VALUES ('band_plan_overrides', ?)
            ON CONFLICT(key) DO UPDATE SET value_json = excluded.value_json;
        """
        let data = try encoder.encode(bands)
        guard let json = String(data: data, encoding: .utf8) else {
            throw SQLiteError.encodingFailed("Band plan JSON encoding failed")
        }

        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            throw SQLiteError.prepareFailed(errorMessage())
        }
        defer { sqlite3_finalize(stmt) }

        sqlite3_bind_text(stmt, 1, json, -1, SQLITE_TRANSIENT_DESTRUCTOR)
        guard sqlite3_step(stmt) == SQLITE_DONE else {
            throw SQLiteError.stepFailed(errorMessage())
        }
    }

    // MARK: - Integrity Check & Online Backup

    public func runIntegrityCheck(full: Bool = false) -> DatabaseIntegrityReport {
        lock.lock()
        defer { lock.unlock() }

        var sqliteMessages: [String] = []
        var sqliteOK = false
        let pragmaSQL = full ? "PRAGMA integrity_check;" : "PRAGMA quick_check;"
        var checkStmt: OpaquePointer?
        if sqlite3_prepare_v2(db, pragmaSQL, -1, &checkStmt, nil) == SQLITE_OK {
            defer { sqlite3_finalize(checkStmt) }
            while sqlite3_step(checkStmt) == SQLITE_ROW {
                if let cStr = sqlite3_column_text(checkStmt, 0) {
                    sqliteMessages.append(String(cString: cStr))
                }
            }
            sqliteOK = (sqliteMessages.count == 1 && sqliteMessages[0].lowercased() == "ok")
        } else {
            sqliteMessages.append(errorMessage())
            sqliteOK = false
        }

        var totalQSOs = 0
        var corruptedQSOs: [String] = []
        var qsoStmt: OpaquePointer?
        if sqlite3_prepare_v2(db, "SELECT id, payload_json FROM qsos;", -1, &qsoStmt, nil) == SQLITE_OK {
            defer { sqlite3_finalize(qsoStmt) }
            while sqlite3_step(qsoStmt) == SQLITE_ROW {
                totalQSOs += 1
                let idStr = sqlite3_column_text(qsoStmt, 0).map { String(cString: $0) } ?? "unknown"
                guard let cJson = sqlite3_column_text(qsoStmt, 1),
                      let data = String(cString: cJson).data(using: .utf8),
                      (try? decoder.decode(QSORecord.self, from: data)) != nil else {
                    corruptedQSOs.append(idStr)
                    continue
                }
            }
        }

        var totalTemplates = 0
        var corruptedTemplates: [String] = []
        var tplStmt: OpaquePointer?
        if sqlite3_prepare_v2(db, "SELECT id, payload_json FROM card_templates;", -1, &tplStmt, nil) == SQLITE_OK {
            defer { sqlite3_finalize(tplStmt) }
            while sqlite3_step(tplStmt) == SQLITE_ROW {
                totalTemplates += 1
                let idStr = sqlite3_column_text(tplStmt, 0).map { String(cString: $0) } ?? "unknown"
                guard let cJson = sqlite3_column_text(tplStmt, 1),
                      let data = String(cString: cJson).data(using: .utf8),
                      (try? decoder.decode(QSLCardTemplate.self, from: data)) != nil else {
                    corruptedTemplates.append(idStr)
                    continue
                }
            }
        }

        var profileCorrupted = false
        var jccCorrupted = false
        var presetsCorrupted = false
        var bandPlanCorrupted = false
        var settingsStmt: OpaquePointer?
        if sqlite3_prepare_v2(db, "SELECT key, value_json FROM app_settings;", -1, &settingsStmt, nil) == SQLITE_OK {
            defer { sqlite3_finalize(settingsStmt) }
            while sqlite3_step(settingsStmt) == SQLITE_ROW {
                guard let cKey = sqlite3_column_text(settingsStmt, 0) else { continue }
                let key = String(cString: cKey)
                let cVal = sqlite3_column_text(settingsStmt, 1)
                let data = cVal.flatMap { String(cString: $0).data(using: .utf8) }
                if key == "station_profile" {
                    if let data, (try? decoder.decode(StationProfile.self, from: data)) != nil {
                        // ok
                    } else {
                        profileCorrupted = true
                    }
                } else if key == "jcc_jcg_overrides" {
                    if let data, (try? decoder.decode([JCCJCGOverride].self, from: data)) != nil {
                        // ok
                    } else {
                        jccCorrupted = true
                    }
                } else if key == "station_presets" {
                    if let data, (try? decoder.decode([StationPreset].self, from: data)) != nil {
                        // ok
                    } else {
                        presetsCorrupted = true
                    }
                } else if key == "band_plan_overrides" {
                    if let data, (try? decoder.decode([RadioHelpers.BandDefinition].self, from: data)) != nil {
                        // ok
                    } else {
                        bandPlanCorrupted = true
                    }
                }
            }
        }

        return DatabaseIntegrityReport(
            checkedAt: Date(),
            isFullCheck: full,
            sqliteIntegrityOK: sqliteOK,
            sqliteMessages: sqliteMessages,
            totalQSORows: totalQSOs,
            corruptedQSOIDs: corruptedQSOs,
            totalTemplateRows: totalTemplates,
            corruptedTemplateIDs: corruptedTemplates,
            stationProfileCorrupted: profileCorrupted,
            jccOverridesCorrupted: jccCorrupted,
            stationPresetsCorrupted: presetsCorrupted,
            bandPlanCorrupted: bandPlanCorrupted
        )
    }

    public func createBackupCopy(to destinationURL: URL) throws {
        lock.lock()
        defer { lock.unlock() }

        guard let sourceDB = db else {
            throw SQLiteError.openFailed("データベースが開かれていません")
        }

        let parent = destinationURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: parent, withIntermediateDirectories: true)
        if FileManager.default.fileExists(atPath: destinationURL.path) {
            try FileManager.default.removeItem(at: destinationURL)
        }

        var destDB: OpaquePointer?
        let openRC = sqlite3_open_v2(destinationURL.path, &destDB, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE, nil)
        guard openRC == SQLITE_OK, let destDB else {
            let msg = destDB.map { String(cString: sqlite3_errmsg($0)) } ?? "code \(openRC)"
            if let destDB { sqlite3_close(destDB) }
            throw SQLiteError.openFailed(msg)
        }
        defer { sqlite3_close(destDB) }

        guard let backup = sqlite3_backup_init(destDB, "main", sourceDB, "main") else {
            throw SQLiteError.executeFailed(String(cString: sqlite3_errmsg(destDB)))
        }
        defer { sqlite3_backup_finish(backup) }

        let stepRC = sqlite3_backup_step(backup, -1)
        if stepRC != SQLITE_DONE {
            throw SQLiteError.stepFailed(String(cString: sqlite3_errmsg(destDB)))
        }
    }
}
