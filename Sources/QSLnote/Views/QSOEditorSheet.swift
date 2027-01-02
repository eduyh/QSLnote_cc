import SwiftUI
import QSLnoteCore
import QSLnoteShared

public struct QSOEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @ViewState private var draft: QSORecord
    @ViewState private var frequencyText: String
    @ViewState private var powerText: String
    @ViewState private var modeSelection: String
    @ViewState private var isAwardSectionExpanded: Bool
    let isNew: Bool
    let timezone: DisplayTimezone
    let onSave: (QSORecord) -> Void

    public init(qso: QSORecord, isNew: Bool, timezone: DisplayTimezone, onSave: @escaping (QSORecord) -> Void) {
        self._draft = ViewState(initialValue: qso)
        self._frequencyText = ViewState(initialValue: qso.frequencyMHz.map { String(format: "%.3f", $0) } ?? "")
        self._powerText = ViewState(initialValue: qso.txPowerWatts.map { $0.rounded() == $0 ? "\(Int($0))" : String(format: "%.1f", $0) } ?? "")
        self._modeSelection = ViewState(initialValue: qso.displayMode.isEmpty ? "SSB" : qso.displayMode)

        let awardValues = [
            qso.theirPotaRef, qso.sotaRef, qso.satName,
            qso.contestId, qso.stxString, qso.srxString,
            qso.otherAward, qso.dxcc, qso.continent,
            qso.ituZone, qso.cqZone, qso.iota, qso.state
        ]
        let hasAwardData = awardValues.contains { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        self._isAwardSectionExpanded = ViewState(initialValue: hasAwardData)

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

    private var filledAwardFieldCount: Int {
        let fields = [
            draft.theirPotaRef, draft.sotaRef, draft.satName,
            draft.contestId, draft.stxString, draft.srxString,
            draft.otherAward, draft.dxcc, draft.continent,
            draft.ituZone, draft.cqZone, draft.iota, draft.state
        ]
        return fields.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }.count
    }

    private var isCallsignEmpty: Bool {
        draft.callsign.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    public var body: some View {
        VStack(spacing: 0) {
            headerBar

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    basicInfoCard
                    partnerInfoCard
                    myStationCard
                    qslStatusCard
                    messageAndRemarksCard
                    awardDetailsCard
                }
                .padding(16)
            }
            .background(Color(nsColor: .windowBackgroundColor))

            Divider()

            footerBar
        }
        .frame(minWidth: 740, idealWidth: 780, minHeight: 660, idealHeight: 760)
    }

    // MARK: - Header & Footer

    private var headerBar: some View {
        HStack(spacing: 12) {
            Image(systemName: isNew ? "plus.circle.fill" : "pencil.circle.fill")
                .appFont(.title2)
                .foregroundStyle(.tint)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Text(isNew ? "新規QSO登録" : "QSO編集")
                        .appFont(.title3, weight: .bold)

                    if !draft.callsign.trimmingCharacters(in: .whitespaces).isEmpty {
                        Text(draft.callsign.trimmingCharacters(in: .whitespaces).uppercased())
                            .appFont(.subheadline, weight: .bold, design: .monospaced)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(Color.accentColor.opacity(0.14), in: RoundedRectangle(cornerRadius: 5))
                            .foregroundStyle(.tint)
                    }
                }

                if !isNew {
                    Text("\(draft.band) / \(modeSelection) ・ \(RadioHelpers.formatDateTime(draft.qsoDateTime, timezone: timezone))")
                        .appFont(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            Text(timezone.shortLabel)
                .appFont(.caption, weight: .bold)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 5))
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .background(.bar)
    }

    private var footerBar: some View {
        HStack(spacing: 12) {
            Button("キャンセル") {
                dismiss()
            }
            .keyboardShortcut(.cancelAction)

            Spacer()

            if isCallsignEmpty {
                Text("コールサインを入力してください")
                    .appFont(.caption)
                    .foregroundStyle(.secondary)
            }

            Button(isNew ? "登録" : "保存") {
                saveAndDismiss()
            }
            .buttonStyle(.borderedProminent)
            .keyboardShortcut(.defaultAction)
            .disabled(isCallsignEmpty)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .background(.bar)
    }

    // MARK: - Cards

    private var basicInfoCard: some View {
        editorCard(title: "基本交信情報", icon: "antenna.radiowaves.left.and.right") {
            HStack(alignment: .top, spacing: 12) {
                textInput(
                    "相手コールサイン",
                    placeholder: "例: JA1ABC",
                    text: $draft.callsign,
                    monospaced: true,
                    bold: true,
                    uppercase: true
                )

                fieldBox("日時 (\(timezone.shortLabel))") {
                    DatePicker("", selection: $draft.qsoDateTime)
                        .labelsHidden()
                        .datePickerStyle(.field)
                        .environment(\.timeZone, timezone.timeZone)
                        .frame(minWidth: 220, maxWidth: .infinity, alignment: .leading)
                }
            }

            HStack(alignment: .top, spacing: 12) {
                fieldBox("周波数 (MHz)") {
                    TextField("例: 7.074", text: $frequencyText)
                        .textFieldStyle(.roundedBorder)
                        .appFont(.body, design: .monospaced)
                        .onChange(of: frequencyText) { _, val in
                            if let f = Double(val), let detected = RadioHelpers.band(forFrequencyMHz: f) {
                                draft.band = detected
                            }
                        }
                }

                fieldBox("バンド") {
                    Picker("", selection: $draft.band) {
                        ForEach(RadioHelpers.bands, id: \.name) { def in
                            Text(def.menuLabel).tag(def.name)
                        }
                    }
                    .labelsHidden()
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                fieldBox("モード") {
                    Picker("", selection: $modeSelection) {
                        ForEach(availableModeOptions, id: \.self) { m in
                            Text(m).tag(m)
                        }
                    }
                    .labelsHidden()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .onChange(of: modeSelection) { _, newMode in
                        if isNew {
                            let def = RadioHelpers.defaultRST(forMode: newMode)
                            draft.rstSent = def
                            draft.rstRcvd = def
                        }
                    }
                }
            }

            HStack(alignment: .top, spacing: 12) {
                textInput("RST (送信)", placeholder: "59", text: $draft.rstSent, monospaced: true)
                textInput("RST (受信)", placeholder: "59", text: $draft.rstRcvd, monospaced: true)
                textInput("送信出力 (W)", placeholder: "50", text: $powerText, monospaced: true)
            }
        }
    }

    private var partnerInfoCard: some View {
        editorCard(title: "相手局情報", icon: "person.text.rectangle") {
            HStack(alignment: .top, spacing: 12) {
                textInput("オペレーター名", text: $draft.operatorName)
                textInput("相手QTH", text: $draft.qth)
            }

            HStack(alignment: .top, spacing: 12) {
                textInput("相手JCC / JCG", placeholder: "数字のみ可", text: $draft.jccJcg)
                textInput("相手グリッドロケーター (GL)", placeholder: "例: PM95VQ", text: $draft.gridSquare, monospaced: true, uppercase: true)
                textInput("相手リグ", text: $draft.theirRig)
            }

            HStack(alignment: .top, spacing: 12) {
                textInput("国 / エンティティ", placeholder: "例: Japan", text: $draft.country)
                textInput("QSL Via", placeholder: "例: Bureau / Direct", text: $draft.qslVia)
            }
        }
    }

    private var myStationCard: some View {
        editorCard(title: "自局運用情報", icon: "house.and.flag") {
            HStack(alignment: .top, spacing: 12) {
                textInput("自局コールサイン", placeholder: "例: JA1XYZ/1", text: $draft.myCallsign, monospaced: true, uppercase: true)
                textInput("自局QTH", text: $draft.myQth)
                textInput("自局GL", placeholder: "例: PM95VQ", text: $draft.myGridSquare, monospaced: true, uppercase: true)
            }

            HStack(alignment: .top, spacing: 12) {
                textInput("自局JCC / JCG", placeholder: "数字のみ可", text: $draft.myJccJcg)
                textInput("自局POTA", placeholder: "例: JP-0001", text: $draft.myPotaRef, monospaced: true, uppercase: true)
                textInput("自局SOTA", placeholder: "例: JA/TK-001", text: $draft.mySotaRef, monospaced: true, uppercase: true)
            }

            HStack(alignment: .top, spacing: 12) {
                textInput("使用リグ", text: $draft.myRig)
                textInput("使用アンテナ", text: $draft.myAntenna)
            }
        }
    }

    private var qslStatusCard: some View {
        editorCard(title: "QSL 状況（送信・受領）", icon: "envelope.badge") {
            Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 10) {
                GridRow {
                    Text("種別")
                        .appFont(.caption, weight: .bold)
                        .foregroundStyle(.secondary)
                        .frame(width: 88, alignment: .leading)
                    Text("送信 (— / 予 / 送)")
                        .appFont(.caption, weight: .bold)
                        .foregroundStyle(.secondary)
                        .frame(width: 132, alignment: .leading)
                    Text("受領 (— / 未 / 受)")
                        .appFont(.caption, weight: .bold)
                        .foregroundStyle(.secondary)
                        .frame(width: 132, alignment: .leading)
                    Text("送付方法・種別")
                        .appFont(.caption, weight: .bold)
                        .foregroundStyle(.secondary)
                }

                Divider()
                    .gridCellColumns(4)

                GridRow {
                    Text("紙QSL")
                        .appFont(.callout, weight: .bold)
                        .frame(width: 88, alignment: .leading)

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
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .frame(width: 132)

                    Picker("紙受", selection: $draft.paperQslRcvdStatus) {
                        ForEach(QSLReceiveStatus.allCases) { st in Text(st.shortLabel).tag(st) }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .frame(width: 132)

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
                    .labelsHidden()
                    .frame(maxWidth: 220, alignment: .leading)
                }

                GridRow {
                    Text("eQSL")
                        .appFont(.callout, weight: .bold)
                        .frame(width: 88, alignment: .leading)

                    Picker("eQSL送", selection: $draft.eqslStatus) {
                        ForEach(QSLSendStatus.allCases) { st in Text(st.shortLabel).tag(st) }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .frame(width: 132)

                    Picker("eQSL受", selection: $draft.eqslRcvdStatus) {
                        ForEach(QSLReceiveStatus.allCases) { st in Text(st.shortLabel).tag(st) }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .frame(width: 132)

                    Text("eQSL.cc")
                        .appFont(.caption)
                        .foregroundStyle(.secondary)
                }

                GridRow {
                    Text("LoTW")
                        .appFont(.callout, weight: .bold)
                        .frame(width: 88, alignment: .leading)

                    Picker("LoTW送", selection: $draft.lotwStatus) {
                        ForEach(QSLSendStatus.allCases) { st in Text(st.shortLabel).tag(st) }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .frame(width: 132)

                    Picker("LoTW受", selection: $draft.lotwRcvdStatus) {
                        ForEach(QSLReceiveStatus.allCases) { st in Text(st.shortLabel).tag(st) }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .frame(width: 132)

                    Text("ARRL Logbook of The World")
                        .appFont(.caption)
                        .foregroundStyle(.secondary)
                }

                GridRow {
                    Text("汎用電子QSL")
                        .appFont(.callout, weight: .bold)
                        .frame(width: 88, alignment: .leading)

                    Picker("汎用送", selection: $draft.customEqslStatus) {
                        ForEach(QSLSendStatus.allCases) { st in Text(st.shortLabel).tag(st) }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .frame(width: 132)

                    Picker("汎用受", selection: $draft.customEqslRcvdStatus) {
                        ForEach(QSLReceiveStatus.allCases) { st in Text(st.shortLabel).tag(st) }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .frame(width: 132)

                    Text("ClubLog / HamQTH 等")
                        .appFont(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var messageAndRemarksCard: some View {
        editorCard(title: "QSLメッセージ・備考", icon: "text.bubble") {
            textInput("QSLカード付記欄 (QSLMSG)", placeholder: "カードに印字するメッセージ", text: $draft.qslMessage)

            fieldBox("備考 / メモ") {
                TextField("交信メモ・備考", text: $draft.remarks, axis: .vertical)
                    .textFieldStyle(.roundedBorder)
                    .lineLimit(3...5)
            }
        }
    }

    private var awardDetailsCard: some View {
        let count = filledAwardFieldCount
        return VStack(alignment: .leading, spacing: 0) {
            DisclosureGroup(isExpanded: $isAwardSectionExpanded) {
                VStack(alignment: .leading, spacing: 10) {
                    Divider()
                        .padding(.top, 8)
                        .padding(.bottom, 2)

                    HStack(alignment: .top, spacing: 12) {
                        textInput("相手POTA", placeholder: "例: JP-0001", text: $draft.theirPotaRef, monospaced: true, uppercase: true)
                        textInput("相手SOTA", placeholder: "例: JA/TK-001", text: $draft.sotaRef, monospaced: true, uppercase: true)
                        textInput("衛星 (SAT_NAME)", placeholder: "例: SO-50", text: $draft.satName, monospaced: true, uppercase: true)
                    }

                    HStack(alignment: .top, spacing: 12) {
                        textInput("コンテスト名", text: $draft.contestId)
                        textInput("送信No (STX)", text: $draft.stxString, monospaced: true)
                        textInput("受信No (SRX)", text: $draft.srxString, monospaced: true)
                    }

                    HStack(alignment: .top, spacing: 12) {
                        textInput("その他アワード (藩・城・道の駅・WWFF等)", text: $draft.otherAward)
                        textInput("DXCC", placeholder: "339", text: $draft.dxcc, monospaced: true)
                            .frame(width: 90)
                        textInput("大陸", placeholder: "AS", text: $draft.continent, monospaced: true, uppercase: true)
                            .frame(width: 90)
                    }

                    HStack(alignment: .top, spacing: 12) {
                        textInput("ITU Zone", text: $draft.ituZone, monospaced: true)
                        textInput("CQ Zone", text: $draft.cqZone, monospaced: true)
                        textInput("IOTA", placeholder: "AS-007", text: $draft.iota, monospaced: true, uppercase: true)
                        textInput("STATE", text: $draft.state, monospaced: true, uppercase: true)
                    }
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "trophy")
                        .foregroundStyle(.secondary)
                    Text("アワード・コンテスト・DX詳細")
                        .appFont(.headline)
                    Spacer()
                    Text(count > 0 ? "入力済 \(count)項目" : "未入力")
                        .appFont(.caption2, weight: .bold)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(count > 0 ? Color.accentColor.opacity(0.14) : Color.secondary.opacity(0.12), in: Capsule())
                        .foregroundStyle(count > 0 ? Color.accentColor : Color.secondary)
                }
                .contentShape(Rectangle())
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(Color(nsColor: .controlBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }

    // MARK: - Reusable Layout Helpers

    private func editorCard<Content: View>(title: String, icon: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .foregroundStyle(.secondary)
                Text(title)
                    .appFont(.headline)
                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.top, 11)
            .padding(.bottom, 8)

            Divider()
                .padding(.horizontal, 14)

            VStack(alignment: .leading, spacing: 10) {
                content()
            }
            .padding(.horizontal, 14)
            .padding(.top, 10)
            .padding(.bottom, 14)
        }
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(Color(nsColor: .controlBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }

    private func fieldBox<Content: View>(_ label: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .appFont(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func textInput(
        _ label: String,
        placeholder: String = "",
        text: Binding<String>,
        monospaced: Bool = false,
        bold: Bool = false,
        uppercase: Bool = false
    ) -> some View {
        fieldBox(label) {
            TextField(placeholder, text: text)
                .textFieldStyle(.roundedBorder)
                .appFont(.body, weight: bold ? .bold : .regular, design: monospaced ? .monospaced : .default)
                .onChange(of: text.wrappedValue) { _, newValue in
                    guard uppercase else { return }
                    let upper = newValue.uppercased()
                    if upper != newValue {
                        text.wrappedValue = upper
                    }
                }
        }
    }

    // MARK: - Save

    private func saveAndDismiss() {
        draft.callsign = draft.callsign.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        draft.myCallsign = draft.myCallsign.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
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
}
