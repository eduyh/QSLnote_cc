import SwiftUI
import AppKit
import UniformTypeIdentifiers
import QSLnoteCore
import QSLnoteShared

public struct QSLCardStudioView: View {
    @Bindable var store: LogbookStore
    @ViewState private var draftTemplate: QSLCardTemplate?
    @ViewState private var selectedElementID: UUID?
    @ViewState private var currentCardIndex: Int = 0
    @ViewState private var inspectorTab: Int = 0
    @ViewState private var dragStartMm: (x: Double, y: Double)?
    @ViewState private var customWidthText: String = "140"
    @ViewState private var customHeightText: String = "90"
    @ViewState private var undoStack: [QSLCardTemplate] = []
    @ViewState private var redoStack: [QSLCardTemplate] = []
    @FocusState private var isCanvasFocused: Bool

    public init(store: LogbookStore) {
        self.store = store
    }

    private var printPages: [QSLCardPrintPage] {
        QSLCardPrintPage.buildPages(
            from: store.printQueueQSOs,
            groupByCallsign: store.groupCardsByCallsign,
            sortOrder: store.printSortOrder
        )
    }

    private var activePage: QSLCardPrintPage? {
        guard !printPages.isEmpty else { return nil }
        let idx = min(max(0, currentCardIndex), printPages.count - 1)
        return printPages[idx]
    }

    public var body: some View {
        HSplitView {
            // Left column: Print queue
            queueSidebar
                .frame(minWidth: 200, idealWidth: 230, maxWidth: 280, maxHeight: .infinity)

            // Center column: Live WYSIWYG canvas + toolbar
            VStack(spacing: 0) {
                canvasToolbar
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(.bar)
                Divider()
                cardCanvasArea
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color(nsColor: .windowBackgroundColor).opacity(0.6))
                    .clipped()
                Divider()
                canvasBottomBar
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(.bar)
            }
            .frame(minWidth: 420, maxWidth: .infinity, maxHeight: .infinity)

            // Right column: Card & Element inspector
            inspectorPanel
                .frame(minWidth: 250, idealWidth: 290, maxWidth: 350, maxHeight: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .navigationTitle("QSLカード作成・印刷")
        .onAppear {
            syncDraftFromStore()
            store.activeQSLPreviewQSO = activePage?.qsos.first
        }
        .onChange(of: store.selectedTemplateID) { _, _ in
            syncDraftFromStore()
        }
        .onChange(of: currentCardIndex) { _, _ in
            store.activeQSLPreviewQSO = activePage?.qsos.first
        }
        .onChange(of: store.printQueueIDs) { _, _ in
            store.activeQSLPreviewQSO = activePage?.qsos.first
        }
        .onChange(of: store.printSortOrder) { _, _ in
            store.activeQSLPreviewQSO = activePage?.qsos.first
        }
    }

    private func exportCurrentCardPNG(dpi: CGFloat) {
        guard let tpl = draftTemplate, let page = activePage else { return }
        commitDraft()
        if let url = QSLCardPrintService.exportSinglePNG(
            page: page,
            template: tpl,
            station: store.stationProfile,
            dpi: dpi
        ) {
            store.showStatus("PNGを書き出しました: \(url.lastPathComponent)")
        }
    }

    private func exportAllCardsPNG(dpi: CGFloat) {
        guard let tpl = draftTemplate, !printPages.isEmpty else { return }
        commitDraft()
        if let result = QSLCardPrintService.exportBatchPNGs(
            pages: printPages,
            template: tpl,
            station: store.stationProfile,
            dpi: dpi
        ) {
            store.showStatus("PNGを \(result.count) 枚書き出しました: \(result.directory.lastPathComponent)")
        }
    }

    private func syncDraftFromStore() {
        if let tpl = store.selectedTemplate {
            draftTemplate = tpl
            let dims = tpl.pageDimensionsMm
            customWidthText = String(format: "%.0f", dims.widthMm)
            customHeightText = String(format: "%.0f", dims.heightMm)
        }
        undoStack.removeAll()
        redoStack.removeAll()
    }

    private func pushUndoSnapshot() {
        guard let current = draftTemplate else { return }
        if undoStack.last != current {
            undoStack.append(current)
            if undoStack.count > 50 {
                undoStack.removeFirst(undoStack.count - 50)
            }
            redoStack.removeAll()
        }
    }

    private func performUndo() {
        guard let previous = undoStack.popLast(), let current = draftTemplate else { return }
        redoStack.append(current)
        draftTemplate = previous
        clearStaleSelection()
        let dims = previous.pageDimensionsMm
        customWidthText = String(format: "%.0f", dims.widthMm)
        customHeightText = String(format: "%.0f", dims.heightMm)
        commitDraft()
    }

    private func performRedo() {
        guard let next = redoStack.popLast(), let current = draftTemplate else { return }
        undoStack.append(current)
        draftTemplate = next
        clearStaleSelection()
        let dims = next.pageDimensionsMm
        customWidthText = String(format: "%.0f", dims.widthMm)
        customHeightText = String(format: "%.0f", dims.heightMm)
        commitDraft()
    }

    private func commitDraft() {
        if let tpl = draftTemplate {
            store.saveTemplate(tpl)
        }
    }

    // MARK: - Left Queue Sidebar

    private var queueSidebar: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("印刷対象キュー")
                .appFont(.headline)
                .padding(.horizontal, 12)
                .padding(.top, 12)

            VStack(spacing: 6) {
                Button {
                    store.loadQueuedPaperIntoQueue()
                    currentCardIndex = 0
                } label: {
                    Label("紙QSL発送予定 (予: \(store.paperQueuedCount)) を読込", systemImage: "calendar.badge.clock")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .controlSize(.small)

                Button {
                    store.loadUnsentPaperIntoQueue()
                    currentCardIndex = 0
                } label: {
                    Label("紙QSL未発送すべてを読込", systemImage: "tray.and.arrow.down")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .controlSize(.small)

                Button {
                    if !store.selectedQSOIDs.isEmpty {
                        store.printQueueIDs = store.selectedQSOIDs
                        currentCardIndex = 0
                    }
                } label: {
                    Label("ログ選択中 (\(store.selectedQSOIDs.count)) を読込", systemImage: "checkmark.rectangle.stack")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .controlSize(.small)
                .disabled(store.selectedQSOIDs.isEmpty)

                Button {
                    store.printQueueIDs = Set(store.qsos.map(\.id))
                    currentCardIndex = 0
                } label: {
                    Label("全ログ (\(store.qsos.count)) を読込", systemImage: "square.stack.3d.up")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .controlSize(.small)
                .disabled(store.qsos.isEmpty)
            }
            .padding(.horizontal, 12)

            Toggle("同一コールサインを1枚にまとめる", isOn: $store.groupCardsByCallsign)
                .appFont(.caption)
                .padding(.horizontal, 12)
                .onChange(of: store.groupCardsByCallsign) { _, _ in
                    currentCardIndex = 0
                }

            HStack(spacing: 6) {
                Text("並び順")
                    .appFont(.caption)
                    .foregroundStyle(.secondary)
                Picker("並び順", selection: $store.printSortOrder) {
                    ForEach(RadioHelpers.QSLPrintSortOrder.allCases) { order in
                        Text(order.displayName).tag(order)
                    }
                }
                .labelsHidden()
                .controlSize(.small)
                .onChange(of: store.printSortOrder) { _, _ in
                    currentCardIndex = 0
                }
            }
            .padding(.horizontal, 12)

            Divider()

            List {
                ForEach(Array(printPages.enumerated()), id: \.element.id) { idx, page in
                    Button {
                        currentCardIndex = idx
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 4) {
                                    Text(page.targetCallsign)
                                        .appFont(.callout, weight: .bold, design: .monospaced)
                                    if let via = page.qsos.first?.qslVia.trimmingCharacters(in: .whitespacesAndNewlines),
                                       !via.isEmpty,
                                       via.uppercased() != "BURO",
                                       via.uppercased() != "BUREAU" {
                                        Text("VIA \(via.uppercased())")
                                            .appFont(size: 9, weight: .semibold, design: .monospaced)
                                            .padding(.horizontal, 4)
                                            .padding(.vertical, 0.5)
                                            .background(Color.blue.opacity(0.14), in: RoundedRectangle(cornerRadius: 3))
                                            .foregroundStyle(.blue)
                                            .lineLimit(1)
                                    }
                                }
                                Text(page.qsos.map { "\($0.band) \($0.displayMode)" }.joined(separator: ", "))
                                    .appFont(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer()
                            if page.qsos.count > 1 {
                                Text("\(page.qsos.count)件")
                                    .appFont(.caption2)
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1)
                                    .background(.quaternary, in: Capsule())
                            }
                        }
                        .padding(.vertical, 2)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .listRowBackground(
                        idx == min(currentCardIndex, max(0, printPages.count - 1))
                        ? Color.accentColor.opacity(0.18)
                        : Color.clear
                    )
                }
            }
            .listStyle(.inset)

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                Text("合計: \(printPages.count)枚 / \(store.printLayoutMode.displayName)")
                    .appFont(.caption)
                    .foregroundStyle(.secondary)
                Toggle("印刷後に「紙QSL発行済」にする", isOn: $store.markPaperSentAfterPrint)
                    .appFont(.caption)
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 10)
        }
    }

    // MARK: - Center Toolbar & Canvas

    private var canvasToolbar: some View {
        HStack(spacing: 10) {
            Picker("テンプレート", selection: Binding(
                get: { store.selectedTemplateID ?? store.templates.first?.id },
                set: { store.selectedTemplateID = $0 }
            )) {
                ForEach(store.templates) { tpl in
                    Text(tpl.name).tag(Optional(tpl.id))
                }
            }
            .frame(maxWidth: 260)

            Menu {
                Button("現在のテンプレートを複製") {
                    if let tpl = draftTemplate { store.duplicateTemplate(tpl) }
                }
                Button("標準テンプレート3種を復元") {
                    store.resetBuiltInTemplates()
                    syncDraftFromStore()
                }
                Divider()
                Button("現在のテンプレートを削除", role: .destructive) {
                    if let tpl = draftTemplate { store.deleteTemplate(id: tpl.id) }
                }
                .disabled(store.templates.count <= 1)
            } label: {
                Image(systemName: "ellipsis.circle")
            }
            .menuStyle(.borderlessButton)
            .frame(width: 28)

            Spacer()

            Button {
                performUndo()
            } label: {
                Image(systemName: "arrow.uturn.backward")
            }
            .controlSize(.small)
            .keyboardShortcut("z", modifiers: .command)
            .disabled(undoStack.isEmpty)
            .help("元に戻す (⌘Z)")

            Button {
                performRedo()
            } label: {
                Image(systemName: "arrow.uturn.forward")
            }
            .controlSize(.small)
            .keyboardShortcut("z", modifiers: [.command, .shift])
            .disabled(redoStack.isEmpty)
            .help("やり直す (⇧⌘Z)")

            if draftTemplate?.hasOverflowingElements == true {
                Button {
                    updateTemplate { $0.fitElementsToCanvas() }
                    clearStaleSelection()
                    store.showStatus("要素をカード枠内に自動調整しました。")
                } label: {
                    Label("枠内に自動調整", systemImage: "arrow.up.left.and.down.right.and.arrow.up.right.and.down.left")
                }
                .controlSize(.small)
                .buttonStyle(.bordered)
                .tint(.orange)
            }

            Menu {
                Button("テキストを追加") { addElement(.staticText("サンプルテキスト"), w: 45, h: 8, fontSize: 10) }
                Button("自局コールサイン") { addElement(.myCallsign, w: 50, h: 11, fontSize: 20, weight: .bold) }
                Button("相手局コール (To Radio)") { addElement(.toCallsign, w: 70, h: 11, fontSize: 18, weight: .bold) }
                Button("JARL 6枠コールボックス") { addElement(.jarlCallsignBoxes, w: 50, h: 11, fontSize: 13, weight: .bold) }
                Button("QSO交信データ表") { addElement(.qsoDataTable, w: 120, h: 24, fontSize: 8.5) }
                Button("PSE / TNX チェック枠") { addElement(.qslPseTnxBox, w: 38, h: 12, fontSize: 8.5) }
                Button("枠線 / 背景パネル") { addElement(.boxFrame, w: 60, h: 25, fontSize: 10) }
                Button("白背景パネル (写真用)") {
                    addPhotoPanel(colorHex: "#FFFFFF", opacity: 0.92, borderHex: "#FFFFFF", borderWidth: 0.6, shadow: true)
                }
                Button("黒半透明パネル (写真用)") {
                    addPhotoPanel(colorHex: "#0F172A", opacity: 0.70, borderHex: "#FFFFFF", borderWidth: 0.5, shadow: false)
                }
                Divider()
                Menu("個別データ項目") {
                    ForEach(QSLFieldType.allCases) { field in
                        Button(field.displayName) {
                            addElement(.singleField(field), w: 52, h: 6, fontSize: 8.5)
                        }
                    }
                }
            } label: {
                Label("要素を追加", systemImage: "plus.square.on.square")
            }
            .controlSize(.small)
        }
    }

    private var cardCanvasArea: some View {
        GeometryReader { geo in
            if let tpl = draftTemplate {
                let dims = tpl.pageDimensionsMm
                let padding: CGFloat = 24
                let availW = max(40, geo.size.width - padding * 2)
                let availH = max(40, geo.size.height - padding * 2)
                let scale = min(availW / CGFloat(dims.widthMm), availH / CGFloat(dims.heightMm))
                let canvasW = CGFloat(dims.widthMm) * scale
                let canvasH = CGFloat(dims.heightMm) * scale
                let sampleQSOs = activePage?.qsos ?? SampleData.sampleQSOs(station: store.stationProfile).prefix(1).map { $0 }

                ZStack {
                    if let cgImg = QSLCardRenderer.renderPreviewImage(
                        template: tpl,
                        qsos: sampleQSOs,
                        station: store.stationProfile,
                        dpi: 168,
                        selectedElementID: selectedElementID
                    ) {
                        Image(nsImage: NSImage(cgImage: cgImg, size: NSSize(width: canvasW, height: canvasH)))
                            .resizable()
                            .interpolation(.high)
                            .frame(width: canvasW, height: canvasH)
                            .shadow(color: .black.opacity(0.22), radius: 10, y: 4)
                    }

                    // Transparent hit-test overlay for clicking & dragging elements directly on the card
                    ZStack(alignment: .topLeading) {
                        Color.clear
                            .contentShape(Rectangle())
                            .onTapGesture {
                                selectedElementID = nil
                                isCanvasFocused = false
                            }

                        ForEach(tpl.elements) { elem in
                            if elem.isVisible {
                                let ex = CGFloat(elem.xMm) * scale
                                let ey = CGFloat(elem.yMm) * scale
                                let ew = max(8, CGFloat(elem.widthMm) * scale)
                                let eh = max(8, CGFloat(elem.heightMm) * scale)

                                Rectangle()
                                    .fill(Color.clear)
                                    .contentShape(Rectangle())
                                    .frame(width: ew, height: eh)
                                    .position(x: ex + ew / 2, y: ey + eh / 2)
                                    .onTapGesture {
                                        selectedElementID = elem.id
                                        inspectorTab = 1
                                        isCanvasFocused = true
                                    }
                                    .gesture(
                                        DragGesture(minimumDistance: 2)
                                            .onChanged { value in
                                                if selectedElementID != elem.id {
                                                    selectedElementID = elem.id
                                                    inspectorTab = 1
                                                }
                                                isCanvasFocused = true
                                                if dragStartMm == nil {
                                                    pushUndoSnapshot()
                                                    dragStartMm = (elem.xMm, elem.yMm)
                                                }
                                                guard let start = dragStartMm else { return }
                                                let dxMm = Double(value.translation.width / scale)
                                                let dyMm = Double(value.translation.height / scale)
                                                let rawX = ((start.x + dxMm) * 2).rounded() / 2
                                                let rawY = ((start.y + dyMm) * 2).rounded() / 2
                                                let newX = max(0, min(max(0, dims.widthMm - elem.widthMm), rawX))
                                                let newY = max(0, min(max(0, dims.heightMm - elem.heightMm), rawY))
                                                updateElement(id: elem.id) { e in
                                                    e.xMm = newX
                                                    e.yMm = newY
                                                }
                                            }
                                            .onEnded { _ in
                                                dragStartMm = nil
                                                commitDraft()
                                            }
                                    )
                            }
                        }
                    }
                    .frame(width: canvasW, height: canvasH)
                }
                .frame(width: geo.size.width, height: geo.size.height)
                .focusable()
                .focused($isCanvasFocused)
                .focusEffectDisabled()
                .onKeyPress(phases: .down) { press in
                    guard isCanvasFocused, selectedElementID != nil else { return .ignored }
                    let step = press.modifiers.contains(.shift) ? 2.0 : 0.5
                    switch press.key {
                    case .upArrow:
                        nudgeSelectedElement(dx: 0, dy: -step)
                        return .handled
                    case .downArrow:
                        nudgeSelectedElement(dx: 0, dy: step)
                        return .handled
                    case .leftArrow:
                        nudgeSelectedElement(dx: -step, dy: 0)
                        return .handled
                    case .rightArrow:
                        nudgeSelectedElement(dx: step, dy: 0)
                        return .handled
                    default:
                        return .ignored
                    }
                }
            } else {
                Text("テンプレートを選択してください")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    private var canvasBottomBar: some View {
        HStack(spacing: 12) {
            Button {
                currentCardIndex = max(0, currentCardIndex - 1)
            } label: {
                Image(systemName: "chevron.left")
            }
            .disabled(currentCardIndex <= 0)

            Text(printPages.isEmpty ? "0 / 0" : "\(min(currentCardIndex, printPages.count - 1) + 1) / \(printPages.count)")
                .appFont(.callout, design: .monospaced)

            Button {
                currentCardIndex = min(max(0, printPages.count - 1), currentCardIndex + 1)
            } label: {
                Image(systemName: "chevron.right")
            }
            .disabled(currentCardIndex >= printPages.count - 1)

            if let tpl = draftTemplate {
                let d = tpl.pageDimensionsMm
                Text(String(format: "%.0f × %.0f mm", d.widthMm, d.heightMm))
                    .appFont(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Picker("面付け", selection: $store.printLayoutMode) {
                ForEach(QSLPrintLayoutMode.allCases) { mode in
                    Text(mode.displayName).tag(mode)
                }
            }
            .frame(width: 195)

            Button {
                guard let tpl = draftTemplate else { return }
                commitDraft()
                if let url = QSLCardPrintService.exportPDF(
                    pages: printPages,
                    template: tpl,
                    station: store.stationProfile,
                    layoutMode: store.printLayoutMode
                ) {
                    store.showStatus("PDFを書き出しました: \(url.lastPathComponent)")
                }
            } label: {
                Label("PDF書出", systemImage: "doc.richtext")
            }
            .disabled(printPages.isEmpty || draftTemplate == nil)

            Menu {
                Button("表示中の1枚をPNG書出 (300 DPI・高画質)...") {
                    exportCurrentCardPNG(dpi: 300)
                }
                Button("表示中の1枚をPNG書出 (150 DPI・軽量)...") {
                    exportCurrentCardPNG(dpi: 150)
                }
                Divider()
                Button("キュー全 \(printPages.count) 枚をフォルダへ一括書出 (300 DPI)...") {
                    exportAllCardsPNG(dpi: 300)
                }
                Button("キュー全 \(printPages.count) 枚をフォルダへ一括書出 (150 DPI・軽量)...") {
                    exportAllCardsPNG(dpi: 150)
                }
            } label: {
                Label("PNG書出", systemImage: "photo")
            }
            .disabled(activePage == nil || draftTemplate == nil)

            Button {
                guard let tpl = draftTemplate else { return }
                commitDraft()
                let printed = QSLCardPrintService.printCards(
                    pages: printPages,
                    template: tpl,
                    station: store.stationProfile,
                    layoutMode: store.printLayoutMode
                )
                if printed && store.markPaperSentAfterPrint {
                    let ids = Set(printPages.flatMap { $0.qsos.map(\.id) })
                    store.markPaperQSLSentBatch(ids: ids)
                }
            } label: {
                Label("印刷する...", systemImage: "printer.fill")
            }
            .buttonStyle(.borderedProminent)
            .keyboardShortcut("p", modifiers: .command)
            .disabled(printPages.isEmpty || draftTemplate == nil)
        }
    }

    // MARK: - Right Inspector Panel

    private var inspectorPanel: some View {
        VStack(spacing: 0) {
            Picker("設定", selection: $inspectorTab) {
                Text("カード設定").tag(0)
                Text("要素編集").tag(1)
            }
            .pickerStyle(.segmented)
            .padding(10)

            Divider()

            ScrollView {
                if inspectorTab == 0 {
                    cardSettingsInspector
                } else {
                    elementInspector
                }
            }
        }
        .background(.background)
    }

    @ViewBuilder
    private var cardSettingsInspector: some View {
        if let tpl = draftTemplate {
            VStack(alignment: .leading, spacing: 14) {
                GroupBox("基本設定") {
                    VStack(alignment: .leading, spacing: 8) {
                        TextField("テンプレート名", text: templateBinding(\.name))

                        Picker("用紙サイズ", selection: Binding(
                            get: { tpl.cardSize.presetTag },
                            set: { tag in
                                updateTemplate { t in
                                    let newSize: QSLCardSize
                                    switch tag {
                                    case "postcard": newSize = .postcard
                                    case "jarl": newSize = .jarl
                                    case "international": newSize = .international
                                    default:
                                        let w = Double(customWidthText) ?? 140
                                        let h = Double(customHeightText) ?? 90
                                        newSize = .custom(widthMm: w, heightMm: h)
                                    }
                                    t.applyCardSize(newSize)
                                }
                                let dims = draftTemplate?.pageDimensionsMm
                                if let dims {
                                    customWidthText = String(format: "%.0f", dims.widthMm)
                                    customHeightText = String(format: "%.0f", dims.heightMm)
                                }
                            }
                        )) {
                            Text("はがき (100×148mm)").tag("postcard")
                            Text("JARL標準 (90×140mm)").tag("jarl")
                            Text("国際標準 (140×90mm)").tag("international")
                            Text("カスタムサイズ").tag("custom")
                        }

                        if case .custom = tpl.cardSize {
                            HStack {
                                TextField("幅mm", text: $customWidthText)
                                Text("×")
                                TextField("高mm", text: $customHeightText)
                                Button("適用") {
                                    let w = max(30, Double(customWidthText) ?? 140)
                                    let h = max(30, Double(customHeightText) ?? 90)
                                    updateTemplate { $0.applyCardSize(.custom(widthMm: w, heightMm: h)) }
                                }
                                .controlSize(.small)
                            }
                        }

                        Picker("向き", selection: Binding(
                            get: { tpl.orientation },
                            set: { newOrientation in
                                updateTemplate { $0.applyOrientation(newOrientation) }
                                clearStaleSelection()
                                if let dims = draftTemplate?.pageDimensionsMm {
                                    customWidthText = String(format: "%.0f", dims.widthMm)
                                    customHeightText = String(format: "%.0f", dims.heightMm)
                                }
                            }
                        )) {
                            ForEach(CardOrientation.allCases) { o in
                                Text(o.displayName).tag(o)
                            }
                        }
                        .pickerStyle(.segmented)

                        if tpl.hasOverflowingElements {
                            Button {
                                updateTemplate { $0.fitElementsToCanvas() }
                                clearStaleSelection()
                                store.showStatus("要素をカード枠内に自動調整しました。")
                            } label: {
                                Label("要素を枠内に自動調整", systemImage: "rectangle.compress.vertical")
                                    .frame(maxWidth: .infinity)
                            }
                            .controlSize(.small)
                            .buttonStyle(.bordered)
                            .tint(.orange)
                        }

                        Toggle("日時は JST で印字 (OFFでUTC)", isOn: templateBinding(\.useJST))
                    }
                    .padding(4)
                }

                GroupBox("背景デザイン・写真") {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("背景色")
                            Spacer()
                            ColorPicker("", selection: hexColorBinding(get: { tpl.backgroundColorHex }, set: { hex in
                                updateTemplate { $0.backgroundColorHex = hex }
                            }))
                            .labelsHidden()
                        }

                        HStack {
                            Button {
                                chooseBackgroundImage()
                            } label: {
                                Label(tpl.backgroundImageFilename == nil ? "背景画像を選択..." : "背景画像を変更...", systemImage: "photo")
                            }
                            .controlSize(.small)

                            if tpl.backgroundImageFilename != nil {
                                Button("削除", role: .destructive) {
                                    updateTemplate { $0.backgroundImageFilename = nil }
                                }
                                .controlSize(.small)
                            }
                        }

                        if tpl.backgroundImageFilename != nil {
                            Picker("画像配置", selection: templateBinding(\.backgroundImageScaleMode)) {
                                ForEach(QSLBackgroundScaleMode.allCases) { mode in
                                    Text(mode.displayName).tag(mode)
                                }
                            }
                            HStack {
                                Text("透過度")
                                Slider(value: templateBinding(\.backgroundImageOpacity), in: 0.05...1.0)
                                Text("\(Int(tpl.backgroundImageOpacity * 100))%")
                                    .appFont(.caption, monospacedDigit: true)
                                    .frame(width: 36, alignment: .trailing)
                            }
                        }

                        Divider()

                        Picker("写真フレーム / 帯", selection: templateBinding(\.photoFrameMode)) {
                            ForEach(QSLPhotoFrameMode.allCases) { mode in
                                Text(mode.displayName).tag(mode)
                            }
                        }

                        if tpl.photoFrameMode == .whiteBorder {
                            HStack {
                                Text("枠幅 (mm)")
                                Slider(value: templateBinding(\.photoFrameWidthMm), in: 1.5...10.0, step: 0.5)
                                Text(String(format: "%.1f", tpl.photoFrameWidthMm))
                                    .appFont(.caption, monospacedDigit: true)
                                    .frame(width: 30, alignment: .trailing)
                            }
                        }

                        HStack {
                            Text("全体フィルター")
                            ColorPicker("", selection: hexColorBinding(get: { tpl.backgroundScrimColorHex }, set: { hex in
                                updateTemplate { $0.backgroundScrimColorHex = hex }
                            }))
                            .labelsHidden()
                            Slider(value: templateBinding(\.backgroundScrimOpacity), in: 0...0.80)
                            Text("\(Int(tpl.backgroundScrimOpacity * 100))%")
                                .appFont(.caption, monospacedDigit: true)
                                .frame(width: 34, alignment: .trailing)
                        }
                    }
                    .padding(4)
                }

                GroupBox("写真向け一括プリセット") {
                    VStack(spacing: 6) {
                        HStack(spacing: 6) {
                            presetButton(.dataBoxesWhite)
                            presetButton(.whiteOutlineText)
                        }
                        HStack(spacing: 6) {
                            presetButton(.whiteTextWithShadow)
                            presetButton(.whiteFrameCard)
                        }
                    }
                    .padding(4)
                }

                GroupBox("プリンタ位置微調整") {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("横 X (mm)")
                            Spacer()
                            Stepper(value: templateBinding(\.printOffsetXMm), in: -15...15, step: 0.5) {
                                Text(String(format: "%+.1f", tpl.printOffsetXMm))
                                    .appFont(.caption, monospacedDigit: true)
                            }
                        }
                        HStack {
                            Text("縦 Y (mm)")
                            Spacer()
                            Stepper(value: templateBinding(\.printOffsetYMm), in: -15...15, step: 0.5) {
                                Text(String(format: "%+.1f", tpl.printOffsetYMm))
                                    .appFont(.caption, monospacedDigit: true)
                            }
                        }
                        Toggle("切り取り線 (トンボ) を表示", isOn: templateBinding(\.showCropMarks))
                    }
                    .padding(4)
                }

                Text("ヒント: キャンバス上の文字や表はマウスで直接ドラッグして移動できます。")
                    .appFont(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(12)
        }
    }

    @ViewBuilder
    private var elementInspector: some View {
        if let tpl = draftTemplate {
            VStack(alignment: .leading, spacing: 12) {
                GroupBox("要素レイヤー (\(tpl.elements.count))") {
                    VStack(spacing: 4) {
                        ForEach(Array(tpl.elements.enumerated()), id: \.element.id) { idx, elem in
                            HStack(spacing: 6) {
                                Button {
                                    updateElement(id: elem.id) { $0.isVisible.toggle() }
                                    commitDraft()
                                } label: {
                                    Image(systemName: elem.isVisible ? "eye" : "eye.slash")
                                        .foregroundStyle(elem.isVisible ? .primary : .tertiary)
                                }
                                .buttonStyle(.plain)

                                Button {
                                    selectedElementID = elem.id
                                } label: {
                                    Text(elem.kind.displayName)
                                        .appFont(.caption)
                                        .lineLimit(1)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .buttonStyle(.plain)

                                Button {
                                    moveElement(at: idx, offset: -1)
                                } label: {
                                    Image(systemName: "arrow.up")
                                        .appFont(.caption2)
                                }
                                .buttonStyle(.plain)
                                .disabled(idx == 0)

                                Button {
                                    moveElement(at: idx, offset: 1)
                                } label: {
                                    Image(systemName: "arrow.down")
                                        .appFont(.caption2)
                                }
                                .buttonStyle(.plain)
                                .disabled(idx >= tpl.elements.count - 1)
                            }
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(
                                selectedElementID == elem.id ? Color.accentColor.opacity(0.16) : Color.clear,
                                in: RoundedRectangle(cornerRadius: 4)
                            )
                        }
                    }
                }

                if let selID = selectedElementID,
                   let elem = tpl.elements.first(where: { $0.id == selID }) {
                    GroupBox("選択要素の詳細") {
                        VStack(alignment: .leading, spacing: 8) {
                            if case .staticText(let text) = elem.kind {
                                TextField("表示テキスト", text: Binding(
                                    get: { text },
                                    set: { newVal in
                                        updateElement(id: selID) { $0.kind = .staticText(newVal) }
                                        commitDraft()
                                    }
                                ))
                            }

                            HStack {
                                numberField("X(mm)", value: elemBinding(id: selID, \.xMm))
                                numberField("Y(mm)", value: elemBinding(id: selID, \.yMm))
                            }
                            HStack {
                                numberField("幅(mm)", value: elemBinding(id: selID, \.widthMm))
                                numberField("高(mm)", value: elemBinding(id: selID, \.heightMm))
                            }

                            Divider()

                            HStack {
                                numberField("文字pt", value: elemBinding(id: selID, \.fontSizePt))
                                Picker("太さ", selection: elemBinding(id: selID, \.fontWeight)) {
                                    ForEach(QSLFontWeight.allCases) { w in Text(w.displayName).tag(w) }
                                }
                            }
                            HStack {
                                Picker("書体", selection: elemBinding(id: selID, \.fontDesign)) {
                                    ForEach(QSLFontDesign.allCases) { d in Text(d.displayName).tag(d) }
                                }
                                Picker("揃え", selection: elemBinding(id: selID, \.alignment)) {
                                    ForEach(QSLTextAlignment.allCases) { a in Text(a.displayName).tag(a) }
                                }
                            }

                            HStack {
                                Text("文字色")
                                ColorPicker("", selection: hexColorBinding(get: { elem.textColorHex }, set: { hex in
                                    updateElement(id: selID) { $0.textColorHex = hex }
                                    commitDraft()
                                }))
                                .labelsHidden()
                                Spacer()
                                Text("背景色")
                                ColorPicker("", selection: hexColorBinding(get: { elem.backgroundColorHex }, set: { hex in
                                    updateElement(id: selID) { $0.backgroundColorHex = hex }
                                    commitDraft()
                                }))
                                .labelsHidden()
                            }

                            HStack {
                                Text("背景濃度")
                                Slider(value: elemBinding(id: selID, \.backgroundOpacity), in: 0...1)
                                Text("\(Int(elem.backgroundOpacity * 100))%")
                                    .appFont(.caption, monospacedDigit: true)
                                    .frame(width: 34, alignment: .trailing)
                            }

                            HStack {
                                Text("枠線色")
                                ColorPicker("", selection: hexColorBinding(get: { elem.borderColorHex }, set: { hex in
                                    updateElement(id: selID) { $0.borderColorHex = hex }
                                    commitDraft()
                                }))
                                .labelsHidden()
                                Spacer()
                                numberField("線幅pt", value: elemBinding(id: selID, \.borderWidthPt))
                                numberField("角丸mm", value: elemBinding(id: selID, \.cornerRadiusMm))
                            }

                            Divider()

                            Text("クイックスタイル")
                                .appFont(.caption, weight: .bold)
                                .foregroundStyle(.secondary)
                            HStack(spacing: 4) {
                                quickStyleButton("白背景") {
                                    updateElement(id: selID) { e in
                                        e.textColorHex = "#0F172A"
                                        e.backgroundColorHex = "#FFFFFF"
                                        e.backgroundOpacity = 0.92
                                        e.borderColorHex = e.kind == .jarlCallsignBoxes ? "#DC2626" : "#334155"
                                        e.borderWidthPt = 0.6
                                        e.cornerRadiusMm = e.kind == .qsoDataTable ? 0 : 1.2
                                        e.textStrokeWidthPt = 0
                                        e.shadowEnabled = true
                                        e.shadowOpacity = 0.25
                                        e.shadowRadiusPt = 3.0
                                    }
                                    commitDraft()
                                }
                                quickStyleButton("黒半透明") {
                                    updateElement(id: selID) { e in
                                        e.textColorHex = "#FFFFFF"
                                        e.backgroundColorHex = "#0F172A"
                                        e.backgroundOpacity = 0.72
                                        e.borderColorHex = "#FFFFFF"
                                        e.borderWidthPt = 0.5
                                        e.cornerRadiusMm = e.kind == .qsoDataTable ? 0 : 1.2
                                        e.textStrokeWidthPt = 0
                                    }
                                    commitDraft()
                                }
                                quickStyleButton("白フチ") {
                                    updateElement(id: selID) { e in
                                        e.textColorHex = "#0F172A"
                                        e.backgroundOpacity = 0.0
                                        e.borderWidthPt = 0.0
                                        e.textStrokeColorHex = "#FFFFFF"
                                        e.textStrokeWidthPt = e.fontSizePt >= 16 ? 2.2 : 1.4
                                        e.shadowEnabled = true
                                        e.shadowOpacity = 0.35
                                        e.shadowRadiusPt = 2.0
                                    }
                                    commitDraft()
                                }
                                quickStyleButton("白字+影") {
                                    updateElement(id: selID) { e in
                                        e.textColorHex = "#FFFFFF"
                                        e.backgroundOpacity = 0.0
                                        e.borderWidthPt = 0.0
                                        e.textStrokeWidthPt = 0
                                        e.shadowEnabled = true
                                        e.shadowColorHex = "#000000"
                                        e.shadowOpacity = 0.85
                                        e.shadowRadiusPt = 4.0
                                    }
                                    commitDraft()
                                }
                                quickStyleButton("解除") {
                                    updateElement(id: selID) { e in
                                        e.backgroundOpacity = 0.0
                                        e.borderWidthPt = 0.0
                                        e.textStrokeWidthPt = 0.0
                                        e.shadowEnabled = false
                                    }
                                    commitDraft()
                                }
                            }

                            Divider()

                            Text("文字フチ取り（白枠など）")
                                .appFont(.caption, weight: .bold)
                                .foregroundStyle(.secondary)
                            HStack {
                                ColorPicker("", selection: hexColorBinding(get: { elem.textStrokeColorHex }, set: { hex in
                                    updateElement(id: selID) { $0.textStrokeColorHex = hex }
                                    commitDraft()
                                }))
                                .labelsHidden()
                                Slider(value: elemBinding(id: selID, \.textStrokeWidthPt), in: 0...5.0, step: 0.2)
                                Text(elem.textStrokeWidthPt < 0.05 ? "OFF" : String(format: "%.1fpt", elem.textStrokeWidthPt))
                                    .appFont(.caption, monospacedDigit: true)
                                    .frame(width: 38, alignment: .trailing)
                            }

                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Toggle("ドロップシャドウ (影)", isOn: elemBinding(id: selID, \.shadowEnabled))
                                        .appFont(.caption, weight: .bold)
                                    Spacer()
                                    if elem.shadowEnabled {
                                        ColorPicker("", selection: hexColorBinding(get: { elem.shadowColorHex }, set: { hex in
                                            updateElement(id: selID) { $0.shadowColorHex = hex }
                                            commitDraft()
                                        }))
                                        .labelsHidden()
                                    }
                                }
                                if elem.shadowEnabled {
                                    HStack {
                                        Text("濃さ")
                                            .appFont(.caption)
                                            .foregroundStyle(.secondary)
                                        Slider(value: elemBinding(id: selID, \.shadowOpacity), in: 0.1...1.0)
                                        Text("\(Int(elem.shadowOpacity * 100))%")
                                            .appFont(.caption, monospacedDigit: true)
                                            .frame(width: 34, alignment: .trailing)
                                    }
                                    HStack {
                                        Text("ぼかし")
                                            .appFont(.caption)
                                            .foregroundStyle(.secondary)
                                        Slider(value: elemBinding(id: selID, \.shadowRadiusPt), in: 0...10.0, step: 0.5)
                                        Text(String(format: "%.1f", elem.shadowRadiusPt))
                                            .appFont(.caption, monospacedDigit: true)
                                            .frame(width: 30, alignment: .trailing)
                                    }
                                }
                            }

                            Button(role: .destructive) {
                                deleteElement(id: selID)
                            } label: {
                                Label("この要素を削除", systemImage: "trash")
                                    .frame(maxWidth: .infinity)
                            }
                            .controlSize(.small)
                        }
                        .padding(4)
                    }
                } else {
                    Text("キャンバスまたは上のレイヤーから要素を選択すると位置や書式を編集できます。")
                        .appFont(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 4)
                }
            }
            .padding(12)
        }
    }

    // MARK: - Helpers

    private func updateTemplate(_ mutate: (inout QSLCardTemplate) -> Void) {
        guard var tpl = draftTemplate else { return }
        pushUndoSnapshot()
        mutate(&tpl)
        draftTemplate = tpl
        commitDraft()
    }

    private func nudgeSelectedElement(dx: Double, dy: Double) {
        guard let selID = selectedElementID,
              var tpl = draftTemplate,
              let idx = tpl.elements.firstIndex(where: { $0.id == selID }) else { return }
        pushUndoSnapshot()
        let dims = tpl.pageDimensionsMm
        var e = tpl.elements[idx]
        e.xMm = max(0, min(max(0, dims.widthMm - e.widthMm), ((e.xMm + dx) * 2).rounded() / 2))
        e.yMm = max(0, min(max(0, dims.heightMm - e.heightMm), ((e.yMm + dy) * 2).rounded() / 2))
        tpl.elements[idx] = e
        draftTemplate = tpl
        commitDraft()
    }

    private func clearStaleSelection() {
        guard let selID = selectedElementID else { return }
        if draftTemplate?.elements.contains(where: { $0.id == selID }) != true {
            selectedElementID = nil
        }
    }

    private func updateElement(id: UUID, _ mutate: (inout QSLCardElement) -> Void) {
        guard var tpl = draftTemplate,
              let idx = tpl.elements.firstIndex(where: { $0.id == id }) else { return }
        mutate(&tpl.elements[idx])
        draftTemplate = tpl
    }

    private func addElement(
        _ kind: QSLCardElementKind,
        w: Double,
        h: Double,
        fontSize: Double,
        weight: QSLFontWeight = .regular
    ) {
        guard var tpl = draftTemplate else { return }
        pushUndoSnapshot()
        let dims = tpl.pageDimensionsMm
        let newElem = QSLCardElement(
            kind: kind,
            xMm: max(4, (dims.widthMm - w) / 2),
            yMm: max(4, (dims.heightMm - h) / 2),
            widthMm: w,
            heightMm: h,
            fontSizePt: fontSize,
            fontWeight: weight,
            borderWidthPt: kind == .boxFrame ? 1.0 : 0.0
        )
        tpl.elements.append(newElem)
        draftTemplate = tpl
        selectedElementID = newElem.id
        inspectorTab = 1
        commitDraft()
    }

    private func addPhotoPanel(colorHex: String, opacity: Double, borderHex: String, borderWidth: Double, shadow: Bool) {
        guard var tpl = draftTemplate else { return }
        pushUndoSnapshot()
        let dims = tpl.pageDimensionsMm
        let w = min(128.0, dims.widthMm - 14)
        let h = min(44.0, dims.heightMm - 14)
        let panel = QSLCardElement(
            kind: .boxFrame,
            xMm: max(4, (dims.widthMm - w) / 2),
            yMm: max(4, dims.heightMm - h - 7),
            widthMm: w,
            heightMm: h,
            backgroundColorHex: colorHex,
            backgroundOpacity: opacity,
            borderColorHex: borderHex,
            borderWidthPt: borderWidth,
            cornerRadiusMm: 2.0,
            shadowEnabled: shadow,
            shadowColorHex: "#000000",
            shadowOpacity: 0.25,
            shadowRadiusPt: 4.0
        )
        // Place behind text/table elements so existing data stays visible on top
        tpl.elements.insert(panel, at: 0)
        draftTemplate = tpl
        selectedElementID = panel.id
        inspectorTab = 1
        commitDraft()
    }

    private func presetButton(_ preset: QSLPhotoReadabilityPreset) -> some View {
        Button {
            updateTemplate { $0.applyPhotoReadabilityPreset(preset) }
            store.showStatus("プリセット「\(preset.displayName)」を適用しました。")
        } label: {
            Text(preset.shortLabel)
                .appFont(.caption)
                .frame(maxWidth: .infinity)
        }
        .controlSize(.small)
        .buttonStyle(.bordered)
    }

    private func quickStyleButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .controlSize(.mini)
            .buttonStyle(.bordered)
    }

    private func deleteElement(id: UUID) {
        guard var tpl = draftTemplate else { return }
        pushUndoSnapshot()
        tpl.elements.removeAll { $0.id == id }
        draftTemplate = tpl
        if selectedElementID == id { selectedElementID = nil }
        commitDraft()
    }

    private func moveElement(at index: Int, offset: Int) {
        guard var tpl = draftTemplate else { return }
        let target = index + offset
        guard target >= 0 && target < tpl.elements.count else { return }
        pushUndoSnapshot()
        tpl.elements.swapAt(index, target)
        draftTemplate = tpl
        commitDraft()
    }

    private func chooseBackgroundImage() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.png, .jpeg, .tiff, .heic, .webP]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let filename = try AppStoragePaths.copyImageToCardAssets(from: url)
            updateTemplate { $0.backgroundImageFilename = filename }
            store.showStatus("背景画像を読み込みました。")
        } catch {
            store.errorMessage = "背景画像の読み込みに失敗しました: \(error.localizedDescription)"
        }
    }

    private func templateBinding<T>(_ keyPath: WritableKeyPath<QSLCardTemplate, T>) -> Binding<T> {
        Binding(
            get: { draftTemplate![keyPath: keyPath] },
            set: { newVal in
                guard var tpl = draftTemplate else { return }
                pushUndoSnapshot()
                tpl[keyPath: keyPath] = newVal
                draftTemplate = tpl
                commitDraft()
            }
        )
    }

    private func elemBinding<T>(id: UUID, _ keyPath: WritableKeyPath<QSLCardElement, T>) -> Binding<T> {
        Binding(
            get: {
                draftTemplate?.elements.first(where: { $0.id == id })?[keyPath: keyPath]
                    ?? QSLCardElement(kind: .staticText(""), xMm: 0, yMm: 0, widthMm: 10, heightMm: 10)[keyPath: keyPath]
            },
            set: { newVal in
                pushUndoSnapshot()
                updateElement(id: id) { $0[keyPath: keyPath] = newVal }
                commitDraft()
            }
        )
    }

    private func numberField(_ label: String, value: Binding<Double>) -> some View {
        HStack(spacing: 4) {
            Text(label)
                .appFont(.caption)
                .foregroundStyle(.secondary)
            TextField("", value: value, format: .number.precision(.fractionLength(0...1)))
                .textFieldStyle(.roundedBorder)
                .appFont(.caption, monospacedDigit: true)
        }
    }

    private func hexColorBinding(get: @escaping () -> String, set: @escaping (String) -> Void) -> Binding<Color> {
        Binding(
            get: {
                let (r, g, b) = RadioHelpers.rgbComponents(fromHex: get())
                return Color(.sRGB, red: r, green: g, blue: b, opacity: 1)
            },
            set: { newColor in
                if let ns = NSColor(newColor).usingColorSpace(.sRGB) {
                    set(RadioHelpers.hexString(r: ns.redComponent, g: ns.greenComponent, b: ns.blueComponent))
                }
            }
        )
    }
}
