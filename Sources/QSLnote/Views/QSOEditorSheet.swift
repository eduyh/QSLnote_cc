import SwiftUI
import QSLnoteCore

public struct QSOEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @ViewState private var draft: QSORecord
    @ViewState private var frequencyText: String
    @ViewState private var powerText: String
    @ViewState private var modeSelection: String
    let isNew: Bool
    let timezone: DisplayTimezone
    let onSave: (QSORecord) -> Void

    public init(qso: QSORecord, isNew: Bool, timezone: DisplayTimezone, onSave: @escaping (QSORecord) -> Void) {
        self._draft = ViewState(initialValue: qso)
        self._frequencyText = ViewState(initialValue: qso.frequencyMHz.map { String(format: "%.3f", $0) } ?? "")
        self._powerText = ViewState(initialValue: qso.txPowerWatts.map { $0.rounded() == $0 ? "\(Int($0))" : String(format: "%.1f", $0) } ?? "")
        self._modeSelection = ViewState(initialValue: qso.displayMode.isEmpty ? "SSB" : qso.displayMode)
        self.isNew = isNew
        self.timezone = timezone
        self.onSave = onSave
    }

    private var availableModeOptions: [String] {
        let current = modeSelection.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if !current.isEmpty && !RadioHelpers.commonModes.contains(current) {
            return [current] + RadioHelpers.commonModes
        }
        return RadioHelpers.commonModes
    }

    public var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(isNew ? "新規QSO登録" : "QSO編集: \(draft.callsign)")
                    .font(.title3.bold())
                Spacer()
                Text(timezone.shortLabel)
                    .font(.caption.bold())
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(.quaternary, in: RoundedRectangle(cornerRadius: 4))
            }
            .padding()

            Divider()

            Form {
                Section("基本交信情報") {
                    HStack(spacing: 12) {
                        TextField("コールサイン", text: $draft.callsign)
                            .font(.system(.body, design: .monospaced).bold())
                            .onChange(of: draft.callsign) { _, newValue in
                                let upper = newValue.uppercased()
                                if upper != newValue { draft.callsign = upper }
                            }
                        DatePicker("日時 (\(timezone.shortLabel))", selection: $draft.qsoDateTime)
                            .environment(\.timeZone, timezone.timeZone)
                    }

                    HStack(spacing: 12) {
                        TextField("周波数 (MHz)", text: $frequencyText)
                            .onChange(of: frequencyText) { _, val in
                                if let f = Double(val), let detected = RadioHelpers.band(forFrequencyMHz: f) {
                                    draft.band = detected
                                }
                            }
                        Picker("バンド", selection: $draft.band) {
                            ForEach(RadioHelpers.bands, id: \.name) { def in
                                Text(def.menuLabel).tag(def.name)
                            }
                        }
                        .frame(width: 140)
                        Picker("モード", selection: $modeSelection) {
                            ForEach(availableModeOptions, id: \.self) { m in
                                Text(m).tag(m)
                            }
                        }
                        .frame(width: 140)
                        .onChange(of: modeSelection) { _, newMode in
                            if isNew {
                                let def = RadioHelpers.defaultRST(forMode: newMode)
                                draft.rstSent = def
                                draft.rstRcvd = def
                            }
                        }
                    }

                    HStack(spacing: 12) {
                        TextField("RST (送信)", text: $draft.rstSent)
                        TextField("RST (受信)", text: $draft.rstRcvd)
                        TextField("出力 (W)", text: $powerText)
                    }
                }

                Section("相手局 / 運用情報") {
                    HStack(spacing: 12) {
                        TextField("オペレーター名", text: $draft.operatorName)
                        TextField("相手QTH", text: $draft.qth)
                    }
                    HStack(spacing: 12) {
                        TextField("相手JCC/JCG (数字のみ可)", text: $draft.jccJcg)
                        TextField("グリッドロケーター", text: $draft.gridSquare)
                        TextField("相手リグ", text: $draft.theirRig)
                    }
                    HStack(spacing: 12) {
                        TextField("相手POTA", text: $draft.theirPotaRef)
                        TextField("相手SOTA", text: $draft.sotaRef)
                        TextField("衛星 (SAT_NAME)", text: $draft.satName)
                    }
                    HStack(spacing: 12) {
                        TextField("コンテスト名", text: $draft.contestId)
                        TextField("送信No", text: $draft.stxString)
                        TextField("受信No", text: $draft.srxString)
                    }
                    HStack(spacing: 12) {
                        TextField("その他アワード (藩・城・道の駅・WWFF等)", text: $draft.otherAward)
                        TextField("DXCC", text: $draft.dxcc)
                            .frame(width: 90)
                        TextField("大陸 (AS等)", text: $draft.continent)
                            .frame(width: 100)
                    }
                    HStack(spacing: 12) {
                        TextField("ITUzone", text: $draft.ituZone)
                        TextField("CQzone", text: $draft.cqZone)
                        TextField("IOTA", text: $draft.iota)
                        TextField("STATE", text: $draft.state)
                    }
                    HStack(spacing: 12) {
                        TextField("自局JCC/JCG (数字のみ可)", text: $draft.myJccJcg)
                        TextField("自局POTA", text: $draft.myPotaRef)
                        TextField("自局SOTA", text: $draft.mySotaRef)
                    }
                    HStack(spacing: 12) {
                        TextField("使用リグ", text: $draft.myRig)
                        TextField("アンテナ", text: $draft.myAntenna)
                        TextField("QSL Via", text: $draft.qslVia)
                    }
                    TextField("QSLカード付記欄 (QSLMSG)", text: $draft.qslMessage)
                    TextField("備考 / メモ", text: $draft.remarks, axis: .vertical)
                        .lineLimit(2...4)
                }

                Section("QSL 予/送 ・ 未/受状況") {
                    HStack(spacing: 10) {
                        Text("紙").font(.callout.bold()).frame(width: 44, alignment: .leading)
                        Picker("紙送", selection: Binding(
                            get: { draft.paperQslStatus },
                            set: { next in
                                draft.paperQslStatus = next
                                if next == .none {
                                    draft.paperQslMethod = .none
                                    if draft.paperQslRcvdStatus == .pending { draft.paperQslRcvdStatus = .none }
                                } else if draft.paperQslMethod == .none {
                                    draft.paperQslMethod = .bureau
                                    if draft.paperQslRcvdStatus == .none { draft.paperQslRcvdStatus = .pending }
                                }
                            }
                        )) {
                            ForEach(QSLSendStatus.allCases) { st in Text(st.shortLabel).tag(st) }
                        }
                        .labelsHidden().pickerStyle(.segmented).frame(width: 102)

                        Picker("紙受", selection: $draft.paperQslRcvdStatus) {
                            ForEach(QSLReceiveStatus.allCases) { st in Text(st.shortLabel).tag(st) }
                        }
                        .labelsHidden().pickerStyle(.segmented).frame(width: 102)

                        Spacer()
                        Picker("送付方法", selection: Binding(
                            get: { draft.paperQslMethod },
                            set: { newMethod in
                                draft.paperQslMethod = newMethod
                                if newMethod == .none {
                                    if draft.paperQslStatus == .queued { draft.paperQslStatus = .none }
                                    if draft.paperQslRcvdStatus == .pending { draft.paperQslRcvdStatus = .none }
                                } else {
                                    if draft.paperQslStatus == .none { draft.paperQslStatus = .queued }
                                    if draft.paperQslRcvdStatus == .none { draft.paperQslRcvdStatus = .pending }
                                }
                            }
                        )) {
                            ForEach(PaperQSLMethod.allCases) { method in
                                Text(method.displayName).tag(method)
                            }
                        }
                        .frame(width: 195)
                    }

                    HStack(spacing: 10) {
                        Text("eQSL").font(.callout.bold()).frame(width: 44, alignment: .leading)
                        Picker("eQSL送", selection: $draft.eqslStatus) {
                            ForEach(QSLSendStatus.allCases) { st in Text(st.shortLabel).tag(st) }
                        }
                        .labelsHidden().pickerStyle(.segmented).frame(width: 102)
                        Picker("eQSL受", selection: $draft.eqslRcvdStatus) {
                            ForEach(QSLReceiveStatus.allCases) { st in Text(st.shortLabel).tag(st) }
                        }
                        .labelsHidden().pickerStyle(.segmented).frame(width: 102)
                        Spacer()
                        Text("LoTW").font(.callout.bold()).frame(width: 44, alignment: .leading)
                        Picker("LoTW送", selection: $draft.lotwStatus) {
                            ForEach(QSLSendStatus.allCases) { st in Text(st.shortLabel).tag(st) }
                        }
                        .labelsHidden().pickerStyle(.segmented).frame(width: 102)
                        Picker("LoTW受", selection: $draft.lotwRcvdStatus) {
                            ForEach(QSLReceiveStatus.allCases) { st in Text(st.shortLabel).tag(st) }
                        }
                        .labelsHidden().pickerStyle(.segmented).frame(width: 102)
                    }

                    HStack(spacing: 10) {
                        Text("汎用").font(.callout.bold()).frame(width: 44, alignment: .leading)
                        Picker("汎用送", selection: $draft.customEqslStatus) {
                            ForEach(QSLSendStatus.allCases) { st in Text(st.shortLabel).tag(st) }
                        }
                        .labelsHidden().pickerStyle(.segmented).frame(width: 102)
                        Picker("汎用受", selection: $draft.customEqslRcvdStatus) {
                            ForEach(QSLReceiveStatus.allCases) { st in Text(st.shortLabel).tag(st) }
                        }
                        .labelsHidden().pickerStyle(.segmented).frame(width: 102)
                    }
                }
            }
            .formStyle(.grouped)

            Divider()

            HStack {
                Button("キャンセル") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Spacer()
                Button(isNew ? "登録" : "保存") {
                    draft.frequencyMHz = Double(frequencyText.trimmingCharacters(in: .whitespaces))
                    draft.txPowerWatts = Double(powerText.trimmingCharacters(in: .whitespaces))
                    draft.jccJcg = RadioHelpers.normalizeJCCJCG(draft.jccJcg)
                    draft.myJccJcg = RadioHelpers.normalizeJCCJCG(draft.myJccJcg)
                    let rawMode = modeSelection.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
                    if rawMode == "FT4" {
                        draft.mode = "MFSK"
                        draft.submode = "FT4"
                    } else if rawMode == "JS8" {
                        draft.mode = "MFSK"
                        draft.submode = "JS8"
                    } else if rawMode == "USB" || rawMode == "LSB" {
                        draft.mode = "SSB"
                        draft.submode = rawMode
                    } else {
                        draft.mode = rawMode.isEmpty ? "SSB" : rawMode
                        draft.submode = ""
                    }
                    draft.rstSent = RadioHelpers.normalizeRST(draft.rstSent, forMode: rawMode)
                    draft.rstRcvd = RadioHelpers.normalizeRST(draft.rstRcvd, forMode: rawMode)
                    onSave(draft)
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
                .disabled(draft.callsign.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .padding()
        }
        .frame(width: 700, height: 730)
    }
}
