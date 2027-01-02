import SwiftUI
import QSLnoteCore
import QSLnoteShared

struct IOSQSOEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var draft: QSORecord
    @State private var frequencyText: String
    @State private var powerText: String
    @State private var modeSelection: String
    let timezone: DisplayTimezone
    let onSave: (QSORecord) -> Void

    init(qso: QSORecord, timezone: DisplayTimezone, onSave: @escaping (QSORecord) -> Void) {
        self._draft = State(initialValue: qso)
        self._frequencyText = State(initialValue: qso.frequencyMHz.map { String(format: "%.3f", $0) } ?? "")
        self._powerText = State(initialValue: qso.txPowerWatts.map { $0.rounded() == $0 ? "\(Int($0))" : String(format: "%.1f", $0) } ?? "")
        self._modeSelection = State(initialValue: qso.displayMode.isEmpty ? "SSB" : qso.displayMode)
        self.timezone = timezone
        self.onSave = onSave
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("基本交信情報") {
                    TextField("相手コールサイン", text: uppercased($draft.callsign))
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .appFont(.body, weight: .bold, design: .monospaced)

                    DatePicker("日時 (\(timezone.shortLabel))", selection: $draft.qsoDateTime)
                        .environment(\.timeZone, timezone.timeZone)

                    TextField("周波数 (MHz)", text: $frequencyText)
                        .keyboardType(.decimalPad)
                        .appFont(.body, design: .monospaced)

                    Picker("バンド", selection: $draft.band) {
                        ForEach(RadioHelpers.bands, id: \.name) { def in
                            Text(def.menuLabel).tag(def.name)
                        }
                    }

                    Picker("モード", selection: $modeSelection) {
                        ForEach(RadioHelpers.commonModes, id: \.self) { m in
                            Text(m).tag(m)
                        }
                    }

                    HStack {
                        TextField("RST (送)", text: $draft.rstSent)
                            .appFont(.body, design: .monospaced)
                        TextField("RST (受)", text: $draft.rstRcvd)
                            .appFont(.body, design: .monospaced)
                        TextField("出力 (W)", text: $powerText)
                            .keyboardType(.decimalPad)
                            .appFont(.body, design: .monospaced)
                    }
                }

                Section("相手局情報") {
                    TextField("オペレーター名", text: $draft.operatorName)
                    TextField("相手QTH", text: $draft.qth)
                    TextField("相手JCC/JCG", text: $draft.jccJcg)
                    TextField("相手GL", text: uppercased($draft.gridSquare))
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                    TextField("相手リグ", text: $draft.theirRig)
                    TextField("国 / エンティティ", text: $draft.country)
                    TextField("QSL Via", text: $draft.qslVia)
                }

                Section("自局運用情報") {
                    TextField("自局コールサイン", text: uppercased($draft.myCallsign))
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .appFont(.body, design: .monospaced)
                    TextField("自局QTH", text: $draft.myQth)
                    TextField("自局GL", text: uppercased($draft.myGridSquare))
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                    TextField("自局JCC/JCG", text: $draft.myJccJcg)
                    TextField("自局POTA", text: uppercased($draft.myPotaRef))
                    TextField("自局SOTA", text: uppercased($draft.mySotaRef))
                    TextField("使用リグ", text: $draft.myRig)
                    TextField("使用アンテナ", text: $draft.myAntenna)
                }

                Section("QSL 状況") {
                    qslPickerRow("紙QSL", send: $draft.paperQslStatus, rcvd: $draft.paperQslRcvdStatus)
                    Picker("送付方法", selection: $draft.paperQslMethod) {
                        ForEach(PaperQSLMethod.allCases) { m in
                            Text(m.displayName).tag(m)
                        }
                    }
                    qslPickerRow("eQSL", send: $draft.eqslStatus, rcvd: $draft.eqslRcvdStatus)
                    qslPickerRow("LoTW", send: $draft.lotwStatus, rcvd: $draft.lotwRcvdStatus)
                    qslPickerRow("汎用電子", send: $draft.customEqslStatus, rcvd: $draft.customEqslRcvdStatus)
                }

                Section("アワード・DX・備考") {
                    TextField("相手POTA", text: uppercased($draft.theirPotaRef))
                    TextField("相手SOTA", text: uppercased($draft.sotaRef))
                    TextField("衛星 (SAT_NAME)", text: uppercased($draft.satName))
                    TextField("コンテスト名", text: $draft.contestId)
                    HStack {
                        TextField("STX", text: $draft.stxString)
                        TextField("SRX", text: $draft.srxString)
                    }
                    TextField("その他アワード", text: $draft.otherAward)
                    HStack {
                        TextField("DXCC", text: $draft.dxcc)
                        TextField("大陸", text: uppercased($draft.continent))
                        TextField("ITU", text: $draft.ituZone)
                        TextField("CQ", text: $draft.cqZone)
                    }
                    HStack {
                        TextField("IOTA", text: uppercased($draft.iota))
                        TextField("STATE", text: uppercased($draft.state))
                    }
                    TextField("QSL付記 (QSLMSG)", text: $draft.qslMessage)
                    TextField("備考 / メモ", text: $draft.remarks, axis: .vertical)
                        .lineLimit(2...5)
                }
            }
            .navigationTitle("QSO編集")
            .navigationBarTitleDisplayMode(.inline)
            .iosKeyboardDismissible()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("キャンセル") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        draft.callsign = draft.callsign.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
                        draft.myCallsign = draft.myCallsign.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
                        draft.frequencyMHz = Double(frequencyText.trimmingCharacters(in: .whitespaces))
                        draft.txPowerWatts = Double(powerText.trimmingCharacters(in: .whitespaces))
                        draft.jccJcg = RadioHelpers.normalizeJCCJCG(draft.jccJcg)
                        draft.myJccJcg = RadioHelpers.normalizeJCCJCG(draft.myJccJcg)
                        let rawMode = modeSelection.uppercased()
                        if rawMode == "FT4" {
                            draft.mode = "MFSK"; draft.submode = "FT4"
                        } else if rawMode == "JS8" {
                            draft.mode = "MFSK"; draft.submode = "JS8"
                        } else if rawMode == "USB" || rawMode == "LSB" {
                            draft.mode = "SSB"; draft.submode = rawMode
                        } else {
                            draft.mode = rawMode.isEmpty ? "SSB" : rawMode; draft.submode = ""
                        }
                        draft.rstSent = RadioHelpers.normalizeRST(draft.rstSent, forMode: rawMode)
                        draft.rstRcvd = RadioHelpers.normalizeRST(draft.rstRcvd, forMode: rawMode)
                        onSave(draft)
                        dismiss()
                    }
                    .disabled(draft.callsign.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }

    private func uppercased(_ binding: Binding<String>) -> Binding<String> {
        Binding(get: { binding.wrappedValue }, set: { binding.wrappedValue = $0.uppercased() })
    }

    private func qslPickerRow(_ label: String, send: Binding<QSLSendStatus>, rcvd: Binding<QSLReceiveStatus>) -> some View {
        HStack {
            Text(label).appFont(.callout, weight: .bold).frame(width: 72, alignment: .leading)
            Picker("送", selection: send) {
                ForEach(QSLSendStatus.allCases) { s in Text(s.shortLabel).tag(s) }
            }
            .pickerStyle(.segmented)
            Picker("受", selection: rcvd) {
                ForEach(QSLReceiveStatus.allCases) { s in Text(s.shortLabel).tag(s) }
            }
            .pickerStyle(.segmented)
        }
    }
}
