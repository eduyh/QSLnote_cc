import Foundation

public enum QSLCardSize: Codable, Equatable, Hashable, Sendable {
    case postcard          // 100 x 148 mm (日本のはがき)
    case jarl              // 90 x 140 mm (JARL標準QSLカード)
    case international     // 140 x 90 mm (国際標準)
    case custom(widthMm: Double, heightMm: Double)

    /// Portrait base dimensions (shorter x longer) for postcard/jarl, or explicit for custom.
    public var rawWidthMm: Double {
        switch self {
        case .postcard: return 148
        case .jarl: return 140
        case .international: return 140
        case .custom(let w, _): return max(30, w)
        }
    }

    public var rawHeightMm: Double {
        switch self {
        case .postcard: return 100
        case .jarl: return 90
        case .international: return 90
        case .custom(_, let h): return max(30, h)
        }
    }

    public var displayName: String {
        switch self {
        case .postcard: return "はがき (100×148mm)"
        case .jarl: return "JARL標準 (90×140mm)"
        case .international: return "国際標準 (140×90mm)"
        case .custom(let w, let h):
            return String(format: "カスタム (%.0f×%.0fmm)", w, h)
        }
    }

    public var presetTag: String {
        switch self {
        case .postcard: return "postcard"
        case .jarl: return "jarl"
        case .international: return "international"
        case .custom: return "custom"
        }
    }

    public func dimensions(for orientation: CardOrientation) -> (widthMm: Double, heightMm: Double) {
        let a = rawWidthMm
        let b = rawHeightMm
        let longSide = max(a, b)
        let shortSide = min(a, b)
        switch orientation {
        case .landscape:
            return (longSide, shortSide)
        case .portrait:
            return (shortSide, longSide)
        }
    }
}

public enum CardOrientation: String, Codable, CaseIterable, Identifiable, Sendable {
    case landscape
    case portrait

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .landscape: return "横向き"
        case .portrait: return "縦向き"
        }
    }
}

public enum QSLBackgroundScaleMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case fill
    case fit

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .fill: return "全面に拡大 (Fill)"
        case .fit: return "全体を収める (Fit)"
        }
    }
}

public enum QSLTextAlignment: String, Codable, CaseIterable, Identifiable, Sendable {
    case leading
    case center
    case trailing

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .leading: return "左揃え"
        case .center: return "中央揃え"
        case .trailing: return "右揃え"
        }
    }
}

public enum QSLFontWeight: String, Codable, CaseIterable, Identifiable, Sendable {
    case regular
    case medium
    case semibold
    case bold

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .regular: return "標準"
        case .medium: return "中太"
        case .semibold: return "やや太"
        case .bold: return "太字"
        }
    }
}

public enum QSLFontDesign: String, Codable, CaseIterable, Identifiable, Sendable {
    case sans
    case mono
    case serif

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .sans: return "ゴシック"
        case .mono: return "等幅"
        case .serif: return "明朝"
        }
    }
}

public enum QSLFieldType: String, Codable, CaseIterable, Identifiable, Sendable {
    case qsoDate
    case qsoTime
    case band
    case frequency
    case mode
    case rstSent
    case rstRcvd
    case power
    case operatorName
    case theirQth
    case theirGrid
    case jccJcg
    case myRig
    case myAntenna
    case myQth
    case myGrid
    case myJccJcg
    case remarks
    case qslMessage
    case qslMethod
    case myOperatorName
    case myPotaRef
    case theirPotaRef

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .qsoDate: return "交信日"
        case .qsoTime: return "交信時刻"
        case .band: return "バンド"
        case .frequency: return "周波数 (MHz)"
        case .mode: return "モード"
        case .rstSent: return "RST (送信)"
        case .rstRcvd: return "RST (受信)"
        case .power: return "出力"
        case .operatorName: return "相手オペレーター"
        case .theirQth: return "相手QTH"
        case .theirGrid: return "相手GL"
        case .jccJcg: return "JCC/JCG"
        case .myRig: return "使用リグ"
        case .myAntenna: return "使用アンテナ"
        case .myQth: return "自局QTH"
        case .myGrid: return "自局GL"
        case .myJccJcg: return "自局JCC/JCG"
        case .remarks: return "備考"
        case .qslMessage: return "QSLメッセージ"
        case .qslMethod: return "送付方法"
        case .myOperatorName: return "自局オペレーター"
        case .myPotaRef: return "自局POTA"
        case .theirPotaRef: return "相手POTA"
        }
    }
}

public enum QSLCardElementKind: Codable, Equatable, Hashable, Sendable {
    case staticText(String)
    case myCallsign
    case toCallsign
    case jarlCallsignBoxes
    case qsoDataTable
    case singleField(QSLFieldType)
    case qslPseTnxBox
    case boxFrame

    public var displayName: String {
        switch self {
        case .staticText(let text):
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty { return "テキスト" }
            return "テキスト: \(String(trimmed.prefix(12)))"
        case .myCallsign: return "自局コールサイン"
        case .toCallsign: return "相手局コール (To Radio)"
        case .jarlCallsignBoxes: return "JARLコールサイン6枠"
        case .qsoDataTable: return "QSO交信データ表"
        case .singleField(let field): return "項目: \(field.displayName)"
        case .qslPseTnxBox: return "PSE / TNX チェック枠"
        case .boxFrame: return "枠線 / 背景パネル"
        }
    }

    public var isStaticText: Bool {
        if case .staticText = self { return true }
        return false
    }
}

public enum QSLPhotoFrameMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case none
    case whiteBorder
    case polaroidBottom
    case glassScrimBottom

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .none: return "なし"
        case .whiteBorder: return "白枠 (フチあり)"
        case .polaroidBottom: return "下部白帯 (データ領域)"
        case .glassScrimBottom: return "下部グラデーション暗幕"
        }
    }
}

public enum QSLPhotoReadabilityPreset: String, CaseIterable, Identifiable, Sendable {
    case dataBoxesWhite
    case whiteOutlineText
    case whiteTextWithShadow
    case whiteFrameCard

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .dataBoxesWhite: return "データ枠だけ白背景"
        case .whiteOutlineText: return "白フチ文字（写真透過）"
        case .whiteTextWithShadow: return "白文字＋ドロップシャドウ"
        case .whiteFrameCard: return "白枠＋白データカード"
        }
    }

    public var shortLabel: String {
        switch self {
        case .dataBoxesWhite: return "データ枠だけ白背景"
        case .whiteOutlineText: return "白フチ文字"
        case .whiteTextWithShadow: return "白文字＋影"
        case .whiteFrameCard: return "白枠＋白カード"
        }
    }
}

public struct QSLCardElement: Identifiable, Codable, Equatable, Hashable, Sendable {
    public var id: UUID
    public var kind: QSLCardElementKind
    public var xMm: Double
    public var yMm: Double
    public var widthMm: Double
    public var heightMm: Double
    public var fontSizePt: Double
    public var fontWeight: QSLFontWeight
    public var fontDesign: QSLFontDesign
    public var textColorHex: String
    public var backgroundColorHex: String
    public var backgroundOpacity: Double
    public var borderColorHex: String
    public var borderWidthPt: Double
    public var cornerRadiusMm: Double
    public var alignment: QSLTextAlignment
    public var isVisible: Bool
    // Photo readability styling
    public var textStrokeColorHex: String
    public var textStrokeWidthPt: Double
    public var shadowEnabled: Bool
    public var shadowColorHex: String
    public var shadowOpacity: Double
    public var shadowRadiusPt: Double
    public var shadowOffsetXPt: Double
    public var shadowOffsetYPt: Double

    public init(
        id: UUID = UUID(),
        kind: QSLCardElementKind,
        xMm: Double,
        yMm: Double,
        widthMm: Double,
        heightMm: Double,
        fontSizePt: Double = 10,
        fontWeight: QSLFontWeight = .regular,
        fontDesign: QSLFontDesign = .sans,
        textColorHex: String = "#111827",
        backgroundColorHex: String = "#FFFFFF",
        backgroundOpacity: Double = 0.0,
        borderColorHex: String = "#374151",
        borderWidthPt: Double = 0.0,
        cornerRadiusMm: Double = 0.0,
        alignment: QSLTextAlignment = .leading,
        isVisible: Bool = true,
        textStrokeColorHex: String = "#FFFFFF",
        textStrokeWidthPt: Double = 0.0,
        shadowEnabled: Bool = false,
        shadowColorHex: String = "#000000",
        shadowOpacity: Double = 0.65,
        shadowRadiusPt: Double = 3.0,
        shadowOffsetXPt: Double = 1.0,
        shadowOffsetYPt: Double = 1.5
    ) {
        self.id = id
        self.kind = kind
        self.xMm = xMm
        self.yMm = yMm
        self.widthMm = widthMm
        self.heightMm = heightMm
        self.fontSizePt = fontSizePt
        self.fontWeight = fontWeight
        self.fontDesign = fontDesign
        self.textColorHex = textColorHex
        self.backgroundColorHex = backgroundColorHex
        self.backgroundOpacity = backgroundOpacity
        self.borderColorHex = borderColorHex
        self.borderWidthPt = borderWidthPt
        self.cornerRadiusMm = cornerRadiusMm
        self.alignment = alignment
        self.isVisible = isVisible
        self.textStrokeColorHex = textStrokeColorHex
        self.textStrokeWidthPt = textStrokeWidthPt
        self.shadowEnabled = shadowEnabled
        self.shadowColorHex = shadowColorHex
        self.shadowOpacity = shadowOpacity
        self.shadowRadiusPt = shadowRadiusPt
        self.shadowOffsetXPt = shadowOffsetXPt
        self.shadowOffsetYPt = shadowOffsetYPt
    }

    private enum CodingKeys: String, CodingKey {
        case id, kind, xMm, yMm, widthMm, heightMm
        case fontSizePt, fontWeight, fontDesign, textColorHex
        case backgroundColorHex, backgroundOpacity
        case borderColorHex, borderWidthPt, cornerRadiusMm
        case alignment, isVisible
        case textStrokeColorHex, textStrokeWidthPt
        case shadowEnabled, shadowColorHex, shadowOpacity, shadowRadiusPt, shadowOffsetXPt, shadowOffsetYPt
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        kind = try c.decode(QSLCardElementKind.self, forKey: .kind)
        xMm = try c.decodeIfPresent(Double.self, forKey: .xMm) ?? 0
        yMm = try c.decodeIfPresent(Double.self, forKey: .yMm) ?? 0
        widthMm = try c.decodeIfPresent(Double.self, forKey: .widthMm) ?? 20
        heightMm = try c.decodeIfPresent(Double.self, forKey: .heightMm) ?? 10
        fontSizePt = try c.decodeIfPresent(Double.self, forKey: .fontSizePt) ?? 10
        fontWeight = try c.decodeIfPresent(QSLFontWeight.self, forKey: .fontWeight) ?? .regular
        fontDesign = try c.decodeIfPresent(QSLFontDesign.self, forKey: .fontDesign) ?? .sans
        textColorHex = try c.decodeIfPresent(String.self, forKey: .textColorHex) ?? "#111827"
        backgroundColorHex = try c.decodeIfPresent(String.self, forKey: .backgroundColorHex) ?? "#FFFFFF"
        backgroundOpacity = try c.decodeIfPresent(Double.self, forKey: .backgroundOpacity) ?? 0.0
        borderColorHex = try c.decodeIfPresent(String.self, forKey: .borderColorHex) ?? "#374151"
        borderWidthPt = try c.decodeIfPresent(Double.self, forKey: .borderWidthPt) ?? 0.0
        cornerRadiusMm = try c.decodeIfPresent(Double.self, forKey: .cornerRadiusMm) ?? 0.0
        alignment = try c.decodeIfPresent(QSLTextAlignment.self, forKey: .alignment) ?? .leading
        isVisible = try c.decodeIfPresent(Bool.self, forKey: .isVisible) ?? true
        textStrokeColorHex = try c.decodeIfPresent(String.self, forKey: .textStrokeColorHex) ?? "#FFFFFF"
        textStrokeWidthPt = try c.decodeIfPresent(Double.self, forKey: .textStrokeWidthPt) ?? 0.0
        shadowEnabled = try c.decodeIfPresent(Bool.self, forKey: .shadowEnabled) ?? false
        shadowColorHex = try c.decodeIfPresent(String.self, forKey: .shadowColorHex) ?? "#000000"
        shadowOpacity = try c.decodeIfPresent(Double.self, forKey: .shadowOpacity) ?? 0.65
        shadowRadiusPt = try c.decodeIfPresent(Double.self, forKey: .shadowRadiusPt) ?? 3.0
        shadowOffsetXPt = try c.decodeIfPresent(Double.self, forKey: .shadowOffsetXPt) ?? 1.0
        shadowOffsetYPt = try c.decodeIfPresent(Double.self, forKey: .shadowOffsetYPt) ?? 1.5
    }
}

public enum QSLPrintLayoutMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case singleCard
    case a4TwoUp
    case a4FourUp

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .singleCard: return "原寸1枚/ページ"
        case .a4TwoUp: return "A4 2面付け (トンボ付)"
        case .a4FourUp: return "A4 4面付け (トンボ付)"
        }
    }

    public var cardsPerPage: Int {
        switch self {
        case .singleCard: return 1
        case .a4TwoUp: return 2
        case .a4FourUp: return 4
        }
    }
}

public struct QSLCardTemplate: Identifiable, Codable, Equatable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var cardSize: QSLCardSize
    public var orientation: CardOrientation
    public var backgroundColorHex: String
    public var backgroundImageFilename: String?
    public var backgroundImageScaleMode: QSLBackgroundScaleMode
    public var backgroundImageOpacity: Double
    public var backgroundScrimColorHex: String
    public var backgroundScrimOpacity: Double
    public var photoFrameMode: QSLPhotoFrameMode
    public var photoFrameWidthMm: Double
    public var printOffsetXMm: Double
    public var printOffsetYMm: Double
    public var showCropMarks: Bool
    public var useJST: Bool
    public var elements: [QSLCardElement]
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        name: String,
        cardSize: QSLCardSize = .jarl,
        orientation: CardOrientation = .landscape,
        backgroundColorHex: String = "#FFFFFF",
        backgroundImageFilename: String? = nil,
        backgroundImageScaleMode: QSLBackgroundScaleMode = .fill,
        backgroundImageOpacity: Double = 1.0,
        backgroundScrimColorHex: String = "#000000",
        backgroundScrimOpacity: Double = 0.0,
        photoFrameMode: QSLPhotoFrameMode = .none,
        photoFrameWidthMm: Double = 4.0,
        printOffsetXMm: Double = 0,
        printOffsetYMm: Double = 0,
        showCropMarks: Bool = false,
        useJST: Bool = true,
        elements: [QSLCardElement] = [],
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.cardSize = cardSize
        self.orientation = orientation
        self.backgroundColorHex = backgroundColorHex
        self.backgroundImageFilename = backgroundImageFilename
        self.backgroundImageScaleMode = backgroundImageScaleMode
        self.backgroundImageOpacity = backgroundImageOpacity
        self.backgroundScrimColorHex = backgroundScrimColorHex
        self.backgroundScrimOpacity = backgroundScrimOpacity
        self.photoFrameMode = photoFrameMode
        self.photoFrameWidthMm = photoFrameWidthMm
        self.printOffsetXMm = printOffsetXMm
        self.printOffsetYMm = printOffsetYMm
        self.showCropMarks = showCropMarks
        self.useJST = useJST
        self.elements = elements
        self.updatedAt = updatedAt
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, cardSize, orientation
        case backgroundColorHex, backgroundImageFilename, backgroundImageScaleMode, backgroundImageOpacity
        case backgroundScrimColorHex, backgroundScrimOpacity, photoFrameMode, photoFrameWidthMm
        case printOffsetXMm, printOffsetYMm, showCropMarks, useJST, elements, updatedAt
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? "QSL Card"
        cardSize = try c.decodeIfPresent(QSLCardSize.self, forKey: .cardSize) ?? .jarl
        orientation = try c.decodeIfPresent(CardOrientation.self, forKey: .orientation) ?? .landscape
        backgroundColorHex = try c.decodeIfPresent(String.self, forKey: .backgroundColorHex) ?? "#FFFFFF"
        backgroundImageFilename = try c.decodeIfPresent(String.self, forKey: .backgroundImageFilename)
        backgroundImageScaleMode = try c.decodeIfPresent(QSLBackgroundScaleMode.self, forKey: .backgroundImageScaleMode) ?? .fill
        backgroundImageOpacity = try c.decodeIfPresent(Double.self, forKey: .backgroundImageOpacity) ?? 1.0
        backgroundScrimColorHex = try c.decodeIfPresent(String.self, forKey: .backgroundScrimColorHex) ?? "#000000"
        backgroundScrimOpacity = try c.decodeIfPresent(Double.self, forKey: .backgroundScrimOpacity) ?? 0.0
        photoFrameMode = try c.decodeIfPresent(QSLPhotoFrameMode.self, forKey: .photoFrameMode) ?? .none
        photoFrameWidthMm = try c.decodeIfPresent(Double.self, forKey: .photoFrameWidthMm) ?? 4.0
        printOffsetXMm = try c.decodeIfPresent(Double.self, forKey: .printOffsetXMm) ?? 0
        printOffsetYMm = try c.decodeIfPresent(Double.self, forKey: .printOffsetYMm) ?? 0
        showCropMarks = try c.decodeIfPresent(Bool.self, forKey: .showCropMarks) ?? false
        useJST = try c.decodeIfPresent(Bool.self, forKey: .useJST) ?? true
        elements = try c.decodeIfPresent([QSLCardElement].self, forKey: .elements) ?? []
        updatedAt = try c.decodeIfPresent(Date.self, forKey: .updatedAt) ?? Date()
    }

    /// Applies a one-click readability preset tailored for photo-backed QSL cards.
    public mutating func applyPhotoReadabilityPreset(_ preset: QSLPhotoReadabilityPreset) {
        switch preset {
        case .dataBoxesWhite:
            photoFrameMode = .none
            backgroundScrimOpacity = 0.0
            for idx in elements.indices {
                var e = elements[idx]
                switch e.kind {
                case .boxFrame:
                    e.backgroundOpacity = 0.0
                    e.borderWidthPt = 0.0
                    e.shadowEnabled = false
                case .myCallsign, .staticText:
                    e.textColorHex = "#FFFFFF"
                    e.backgroundOpacity = 0.0
                    e.borderWidthPt = 0.0
                    e.textStrokeWidthPt = 0.0
                    e.shadowEnabled = true
                    e.shadowColorHex = "#000000"
                    e.shadowOpacity = 0.80
                    e.shadowRadiusPt = 3.5
                    e.shadowOffsetXPt = 1.0
                    e.shadowOffsetYPt = 1.5
                case .toCallsign, .qslPseTnxBox, .qsoDataTable, .jarlCallsignBoxes, .singleField:
                    e.textColorHex = "#0F172A"
                    e.backgroundColorHex = "#FFFFFF"
                    e.backgroundOpacity = 0.93
                    if e.kind == .jarlCallsignBoxes {
                        e.borderColorHex = "#DC2626"
                        e.borderWidthPt = max(0.8, e.borderWidthPt)
                    } else {
                        e.borderColorHex = "#334155"
                        e.borderWidthPt = 0.6
                        if e.kind != .qsoDataTable {
                            e.cornerRadiusMm = 1.2
                        }
                    }
                    e.textStrokeWidthPt = 0.0
                    e.shadowEnabled = true
                    e.shadowColorHex = "#000000"
                    e.shadowOpacity = 0.28
                    e.shadowRadiusPt = 3.0
                    e.shadowOffsetXPt = 0.8
                    e.shadowOffsetYPt = 1.2
                }
                elements[idx] = e
            }

        case .whiteOutlineText:
            photoFrameMode = .none
            backgroundScrimOpacity = 0.0
            for idx in elements.indices {
                var e = elements[idx]
                switch e.kind {
                case .boxFrame:
                    e.backgroundOpacity = 0.0
                    e.borderWidthPt = 0.0
                    e.shadowEnabled = false
                case .myCallsign, .toCallsign, .staticText, .singleField:
                    e.textColorHex = "#0F172A"
                    e.backgroundOpacity = 0.0
                    e.borderWidthPt = 0.0
                    e.textStrokeColorHex = "#FFFFFF"
                    let isLarge = (e.kind == .myCallsign || e.kind == .toCallsign || e.fontSizePt >= 16)
                    e.textStrokeWidthPt = isLarge ? 2.2 : 1.4
                    e.shadowEnabled = true
                    e.shadowColorHex = "#000000"
                    e.shadowOpacity = 0.35
                    e.shadowRadiusPt = 2.0
                    e.shadowOffsetXPt = 0.5
                    e.shadowOffsetYPt = 1.0
                case .qsoDataTable, .jarlCallsignBoxes, .qslPseTnxBox:
                    e.textColorHex = "#0F172A"
                    e.backgroundColorHex = "#FFFFFF"
                    e.backgroundOpacity = 0.86
                    e.borderColorHex = e.kind == .jarlCallsignBoxes ? "#DC2626" : "#334155"
                    e.borderWidthPt = max(0.7, e.borderWidthPt)
                    e.textStrokeWidthPt = 0.0
                    e.shadowEnabled = true
                    e.shadowColorHex = "#000000"
                    e.shadowOpacity = 0.22
                    e.shadowRadiusPt = 2.5
                    e.shadowOffsetXPt = 0.5
                    e.shadowOffsetYPt = 1.0
                }
                elements[idx] = e
            }

        case .whiteTextWithShadow:
            photoFrameMode = .glassScrimBottom
            backgroundScrimColorHex = "#000000"
            backgroundScrimOpacity = 0.25
            for idx in elements.indices {
                var e = elements[idx]
                switch e.kind {
                case .boxFrame:
                    e.backgroundOpacity = 0.0
                    e.borderWidthPt = 0.0
                    e.shadowEnabled = false
                case .myCallsign, .toCallsign, .staticText, .singleField:
                    e.textColorHex = "#FFFFFF"
                    e.backgroundOpacity = 0.0
                    e.borderWidthPt = 0.0
                    e.textStrokeWidthPt = 0.0
                    e.shadowEnabled = true
                    e.shadowColorHex = "#000000"
                    e.shadowOpacity = 0.85
                    e.shadowRadiusPt = 4.0
                    e.shadowOffsetXPt = 1.0
                    e.shadowOffsetYPt = 1.5
                case .qsoDataTable, .qslPseTnxBox:
                    e.textColorHex = "#FFFFFF"
                    e.backgroundColorHex = "#0F172A"
                    e.backgroundOpacity = 0.72
                    e.borderColorHex = "#E2E8F0"
                    e.borderWidthPt = 0.6
                    e.textStrokeWidthPt = 0.0
                    e.shadowEnabled = true
                    e.shadowColorHex = "#000000"
                    e.shadowOpacity = 0.35
                    e.shadowRadiusPt = 3.0
                    e.shadowOffsetXPt = 0.8
                    e.shadowOffsetYPt = 1.2
                case .jarlCallsignBoxes:
                    e.textColorHex = "#0F172A"
                    e.backgroundColorHex = "#FFFFFF"
                    e.backgroundOpacity = 0.92
                    e.borderColorHex = "#DC2626"
                    e.borderWidthPt = max(0.8, e.borderWidthPt)
                    e.textStrokeWidthPt = 0.0
                    e.shadowEnabled = true
                    e.shadowColorHex = "#000000"
                    e.shadowOpacity = 0.35
                    e.shadowRadiusPt = 3.0
                    e.shadowOffsetXPt = 0.8
                    e.shadowOffsetYPt = 1.2
                }
                elements[idx] = e
            }

        case .whiteFrameCard:
            photoFrameMode = .whiteBorder
            photoFrameWidthMm = 4.0
            backgroundScrimOpacity = 0.0
            for idx in elements.indices {
                var e = elements[idx]
                switch e.kind {
                case .boxFrame:
                    e.backgroundColorHex = "#FFFFFF"
                    e.backgroundOpacity = 0.90
                    e.borderColorHex = "#FFFFFF"
                    e.borderWidthPt = 0.8
                    e.cornerRadiusMm = 2.0
                    e.shadowEnabled = true
                    e.shadowColorHex = "#000000"
                    e.shadowOpacity = 0.25
                    e.shadowRadiusPt = 4.0
                    e.shadowOffsetXPt = 0.8
                    e.shadowOffsetYPt = 1.5
                case .myCallsign, .staticText:
                    e.textColorHex = "#FFFFFF"
                    e.backgroundColorHex = "#0F172A"
                    e.backgroundOpacity = 0.68
                    e.borderColorHex = "#FFFFFF"
                    e.borderWidthPt = 0.6
                    e.cornerRadiusMm = 1.5
                    e.textStrokeWidthPt = 0.0
                    e.shadowEnabled = true
                    e.shadowColorHex = "#000000"
                    e.shadowOpacity = 0.45
                    e.shadowRadiusPt = 3.0
                    e.shadowOffsetXPt = 0.8
                    e.shadowOffsetYPt = 1.2
                case .qsoDataTable, .qslPseTnxBox, .jarlCallsignBoxes:
                    e.textColorHex = "#0F172A"
                    e.backgroundColorHex = "#FFFFFF"
                    e.backgroundOpacity = 0.95
                    e.borderColorHex = e.kind == .jarlCallsignBoxes ? "#DC2626" : "#334155"
                    e.borderWidthPt = max(0.6, e.borderWidthPt)
                    e.textStrokeWidthPt = 0.0
                    e.shadowEnabled = false
                case .toCallsign, .singleField:
                    e.textColorHex = "#0F172A"
                    e.backgroundColorHex = "#FFFFFF"
                    e.backgroundOpacity = 0.88
                    e.borderWidthPt = 0.0
                    e.cornerRadiusMm = 1.0
                    e.textStrokeWidthPt = 0.0
                    e.shadowEnabled = false
                }
                elements[idx] = e
            }
        }
        updatedAt = Date()
    }

    public var pageDimensionsMm: (widthMm: Double, heightMm: Double) {
        cardSize.dimensions(for: orientation)
    }

    public var widthMm: Double { pageDimensionsMm.widthMm }
    public var heightMm: Double { pageDimensionsMm.heightMm }

    public var hasOverflowingElements: Bool {
        let dims = pageDimensionsMm
        return elements.contains { elem in
            guard elem.isVisible else { return false }
            return elem.xMm < -1.5
                || elem.yMm < -1.5
                || elem.xMm + elem.widthMm > dims.widthMm + 1.5
                || elem.yMm + elem.heightMm > dims.heightMm + 1.5
        }
    }

    /// Switches orientation and reflows elements (using tailored built-in portrait/landscape layouts when applicable).
    public mutating func applyOrientation(_ newOrientation: CardOrientation) {
        guard orientation != newOrientation else { return }
        let oldDims = pageDimensionsMm
        orientation = newOrientation
        let newDims = pageDimensionsMm

        if let tailored = Self.tailoredBuiltInElements(id: id, orientation: newOrientation, targetSize: cardSize, currentElements: elements) {
            elements = tailored
        } else {
            remapElements(from: oldDims, to: newDims)
        }
        updatedAt = Date()
    }

    /// Changes card size and scales elements proportionally to stay within the new bounds.
    public mutating func applyCardSize(_ newSize: QSLCardSize) {
        let oldDims = pageDimensionsMm
        guard oldDims.widthMm != newSize.dimensions(for: orientation).widthMm ||
              oldDims.heightMm != newSize.dimensions(for: orientation).heightMm else {
            cardSize = newSize
            return
        }
        cardSize = newSize
        let newDims = pageDimensionsMm
        remapElements(from: oldDims, to: newDims)
        updatedAt = Date()
    }

    /// Restores tailored built-in layout (if applicable) or scales/clamps overflowing elements inside the canvas.
    public mutating func fitElementsToCanvas() {
        let dims = pageDimensionsMm
        if let tailored = Self.tailoredBuiltInElements(id: id, orientation: orientation, targetSize: cardSize, currentElements: elements) {
            elements = tailored
            updatedAt = Date()
            return
        }

        let visibleIndices = elements.indices.filter { elements[$0].isVisible }
        guard !visibleIndices.isEmpty else { return }

        var minX = Double.infinity
        var minY = Double.infinity
        var maxX = -Double.infinity
        var maxY = -Double.infinity
        for idx in visibleIndices {
            let e = elements[idx]
            minX = min(minX, e.xMm)
            minY = min(minY, e.yMm)
            maxX = max(maxX, e.xMm + e.widthMm)
            maxY = max(maxY, e.yMm + e.heightMm)
        }

        let margin = 2.0
        let contentW = max(1.0, maxX - minX)
        let contentH = max(1.0, maxY - minY)
        let availW = max(10.0, dims.widthMm - margin * 2)
        let availH = max(10.0, dims.heightMm - margin * 2)

        let scale = min(1.0, min(availW / contentW, availH / contentH))
        let offsetX: Double
        if minX < 0 || maxX > dims.widthMm || scale < 1.0 {
            offsetX = margin + (availW - contentW * scale) / 2
        } else {
            offsetX = minX
        }
        let offsetY: Double
        if minY < 0 || maxY > dims.heightMm || scale < 1.0 {
            offsetY = margin + (availH - contentH * scale) / 2
        } else {
            offsetY = minY
        }

        for idx in elements.indices {
            var e = elements[idx]
            e.xMm = (e.xMm - minX) * scale + offsetX
            e.yMm = (e.yMm - minY) * scale + offsetY
            e.widthMm = min(dims.widthMm, max(2.0, e.widthMm * scale))
            e.heightMm = min(dims.heightMm, max(2.0, e.heightMm * scale))
            if scale < 0.99 {
                e.fontSizePt = min(36.0, max(6.0, e.fontSizePt * scale))
            }
            e.xMm = max(0, min(dims.widthMm - e.widthMm, e.xMm))
            e.yMm = max(0, min(dims.heightMm - e.heightMm, e.yMm))
            elements[idx] = e
        }
        updatedAt = Date()
    }

    private mutating func remapElements(from oldDims: (widthMm: Double, heightMm: Double), to newDims: (widthMm: Double, heightMm: Double)) {
        guard oldDims.widthMm > 0, oldDims.heightMm > 0, newDims.widthMm > 0, newDims.heightMm > 0 else { return }
        let sx = newDims.widthMm / oldDims.widthMm
        let sy = newDims.heightMm / oldDims.heightMm
        let fontScale = min(sx, sy)

        for idx in elements.indices {
            var e = elements[idx]
            e.xMm = e.xMm * sx
            e.yMm = e.yMm * sy
            e.widthMm = min(newDims.widthMm, max(2.0, e.widthMm * sx))
            e.heightMm = min(newDims.heightMm, max(2.0, e.heightMm * sy))
            e.xMm = max(0, min(newDims.widthMm - e.widthMm, e.xMm))
            e.yMm = max(0, min(newDims.heightMm - e.heightMm, e.yMm))
            e.fontSizePt = min(36.0, max(6.0, e.fontSizePt * fontScale))
            elements[idx] = e
        }
    }

    private static func tailoredBuiltInElements(
        id: UUID,
        orientation: CardOrientation,
        targetSize: QSLCardSize,
        currentElements: [QSLCardElement]
    ) -> [QSLCardElement]? {
        let nativeSize: QSLCardSize
        let baseElements: [QSLCardElement]
        switch id {
        case jarlStandardID:
            nativeSize = .jarl
            baseElements = orientation == .portrait ? jarlStandardPortraitElements : jarlStandard.elements
        case postcardPhotoID:
            nativeSize = .postcard
            baseElements = orientation == .portrait ? postcardPhotoPortraitElements : postcardPhoto.elements
        case postcardDataOnlyID:
            nativeSize = .postcard
            baseElements = orientation == .portrait ? postcardDataOnlyPortraitElements : postcardDataOnly.elements
        default:
            return nil
        }

        let currentKinds = currentElements.map(\.kind)
        let baseKinds = baseElements.map(\.kind)
        guard currentKinds.count == baseKinds.count, Set(currentKinds) == Set(baseKinds) else {
            return nil
        }

        let nativeDims = nativeSize.dimensions(for: orientation)
        let targetDims = targetSize.dimensions(for: orientation)
        let sx = targetDims.widthMm / nativeDims.widthMm
        let sy = targetDims.heightMm / nativeDims.heightMm
        if abs(sx - 1.0) < 0.001 && abs(sy - 1.0) < 0.001 {
            return baseElements
        }

        let fontScale = min(sx, sy)
        return baseElements.map { orig in
            var e = orig
            e.xMm *= sx
            e.yMm *= sy
            e.widthMm = min(targetDims.widthMm, max(2.0, e.widthMm * sx))
            e.heightMm = min(targetDims.heightMm, max(2.0, e.heightMm * sy))
            e.xMm = max(0, min(targetDims.widthMm - e.widthMm, e.xMm))
            e.yMm = max(0, min(targetDims.heightMm - e.heightMm, e.yMm))
            e.fontSizePt = min(36.0, max(6.0, e.fontSizePt * fontScale))
            return e
        }
    }

    public static let jarlStandardID = UUID(uuidString: "11111111-1111-4111-8111-111111111101")!
    public static let postcardPhotoID = UUID(uuidString: "11111111-1111-4111-8111-111111111102")!
    public static let postcardDataOnlyID = UUID(uuidString: "11111111-1111-4111-8111-111111111103")!

    public static var builtInTemplates: [QSLCardTemplate] {
        [jarlStandard, postcardPhoto, postcardDataOnly]
    }

    /// 1. JARL標準カード (90 x 140 mm 横)
    public static var jarlStandard: QSLCardTemplate {
        QSLCardTemplate(
            id: jarlStandardID,
            name: "JARL標準カード (90×140mm)",
            cardSize: .jarl,
            orientation: .landscape,
            backgroundColorHex: "#FFFFFF",
            showCropMarks: false,
            useJST: true,
            elements: [
                // Outer decorative border
                QSLCardElement(
                    kind: .boxFrame,
                    xMm: 4, yMm: 4, widthMm: 132, heightMm: 82,
                    backgroundColorHex: "#FFFFFF", backgroundOpacity: 0,
                    borderColorHex: "#1E3A8A", borderWidthPt: 1.0, cornerRadiusMm: 1.5
                ),
                // Top left JARL 6-box callsign entry for bureau sorting
                QSLCardElement(
                    kind: .jarlCallsignBoxes,
                    xMm: 8, yMm: 7.5, widthMm: 50, heightMm: 11,
                    fontSizePt: 13, fontWeight: .bold, fontDesign: .mono,
                    textColorHex: "#111827", backgroundColorHex: "#FFFFFF", backgroundOpacity: 1.0,
                    borderColorHex: "#DC2626", borderWidthPt: 0.9, alignment: .center
                ),
                // Header My Callsign
                QSLCardElement(
                    kind: .myCallsign,
                    xMm: 60, yMm: 7.5, widthMm: 71, heightMm: 11.5,
                    fontSizePt: 23, fontWeight: .bold, fontDesign: .sans,
                    textColorHex: "#1E3A8A", alignment: .trailing
                ),
                // To Radio label
                QSLCardElement(
                    kind: .staticText("Confirming QSO with"),
                    xMm: 8, yMm: 21.5, widthMm: 45, heightMm: 5,
                    fontSizePt: 7.5, fontWeight: .medium, fontDesign: .sans,
                    textColorHex: "#4B5563", alignment: .leading
                ),
                // Target callsign
                QSLCardElement(
                    kind: .toCallsign,
                    xMm: 8, yMm: 25.5, widthMm: 82, heightMm: 12,
                    fontSizePt: 22, fontWeight: .bold, fontDesign: .mono,
                    textColorHex: "#111827",
                    backgroundColorHex: "#EFF6FF", backgroundOpacity: 1.0,
                    borderColorHex: "#1E3A8A", borderWidthPt: 0.7, cornerRadiusMm: 1.0,
                    alignment: .center
                ),
                // PSE / TNX Box
                QSLCardElement(
                    kind: .qslPseTnxBox,
                    xMm: 93, yMm: 25.5, widthMm: 38, heightMm: 12,
                    fontSizePt: 8.5, fontWeight: .semibold, fontDesign: .sans,
                    textColorHex: "#1E3A8A",
                    backgroundColorHex: "#F8FAFC", backgroundOpacity: 1.0,
                    borderColorHex: "#1E3A8A", borderWidthPt: 0.7, cornerRadiusMm: 1.0,
                    alignment: .center
                ),
                // QSO Data Table
                QSLCardElement(
                    kind: .qsoDataTable,
                    xMm: 8, yMm: 41, widthMm: 123, heightMm: 23,
                    fontSizePt: 8.5, fontWeight: .medium, fontDesign: .mono,
                    textColorHex: "#111827",
                    backgroundColorHex: "#FFFFFF", backgroundOpacity: 1.0,
                    borderColorHex: "#1E3A8A", borderWidthPt: 0.7,
                    alignment: .center
                ),
                // Rig & Antenna row
                QSLCardElement(
                    kind: .singleField(.myRig),
                    xMm: 8, yMm: 66.5, widthMm: 40, heightMm: 5.5,
                    fontSizePt: 7.5, fontWeight: .regular, fontDesign: .sans,
                    textColorHex: "#374151", alignment: .leading
                ),
                QSLCardElement(
                    kind: .singleField(.myAntenna),
                    xMm: 49, yMm: 66.5, widthMm: 42, heightMm: 5.5,
                    fontSizePt: 7.5, fontWeight: .regular, fontDesign: .sans,
                    textColorHex: "#374151", alignment: .leading
                ),
                QSLCardElement(
                    kind: .singleField(.myJccJcg),
                    xMm: 92, yMm: 66.5, widthMm: 39, heightMm: 5.5,
                    fontSizePt: 7.5, fontWeight: .semibold, fontDesign: .sans,
                    textColorHex: "#1E3A8A", alignment: .trailing
                ),
                // Station QTH
                QSLCardElement(
                    kind: .singleField(.myQth),
                    xMm: 8, yMm: 72.5, widthMm: 72, heightMm: 5.5,
                    fontSizePt: 7.5, fontWeight: .regular, fontDesign: .sans,
                    textColorHex: "#374151", alignment: .leading
                ),
                QSLCardElement(
                    kind: .singleField(.myGrid),
                    xMm: 82, yMm: 72.5, widthMm: 49, heightMm: 5.5,
                    fontSizePt: 7.5, fontWeight: .regular, fontDesign: .mono,
                    textColorHex: "#374151", alignment: .trailing
                ),
                // Footer message
                QSLCardElement(
                    kind: .singleField(.qslMessage),
                    xMm: 8, yMm: 78.5, widthMm: 123, heightMm: 5.5,
                    fontSizePt: 8, fontWeight: .semibold, fontDesign: .sans,
                    textColorHex: "#1E3A8A", alignment: .center
                )
            ]
        )
    }

    /// 2. はがきフォトカード (100 x 148 mm 横)
    public static var postcardPhoto: QSLCardTemplate {
        QSLCardTemplate(
            id: postcardPhotoID,
            name: "はがきフォトカード (100×148mm)",
            cardSize: .postcard,
            orientation: .landscape,
            backgroundColorHex: "#E0F2FE",
            showCropMarks: false,
            useJST: true,
            elements: [
                // Semi-transparent white card overlay for readability over photos
                QSLCardElement(
                    kind: .boxFrame,
                    xMm: 7, yMm: 45, widthMm: 134, heightMm: 48,
                    backgroundColorHex: "#FFFFFF", backgroundOpacity: 0.88,
                    borderColorHex: "#FFFFFF", borderWidthPt: 0.8, cornerRadiusMm: 2.5
                ),
                // Top callsign pill
                QSLCardElement(
                    kind: .myCallsign,
                    xMm: 8, yMm: 7, widthMm: 74, heightMm: 13,
                    fontSizePt: 26, fontWeight: .bold, fontDesign: .sans,
                    textColorHex: "#FFFFFF",
                    backgroundColorHex: "#0F172A", backgroundOpacity: 0.72,
                    borderColorHex: "#FFFFFF", borderWidthPt: 0.6, cornerRadiusMm: 2.0,
                    alignment: .center
                ),
                // JARL boxes top right
                QSLCardElement(
                    kind: .jarlCallsignBoxes,
                    xMm: 89, yMm: 7.5, widthMm: 51, heightMm: 11.5,
                    fontSizePt: 13, fontWeight: .bold, fontDesign: .mono,
                    textColorHex: "#0F172A",
                    backgroundColorHex: "#FFFFFF", backgroundOpacity: 0.92,
                    borderColorHex: "#DC2626", borderWidthPt: 0.9, alignment: .center
                ),
                // Title subtitle
                QSLCardElement(
                    kind: .staticText("AMATEUR RADIO STATION QSL"),
                    xMm: 8, yMm: 22, widthMm: 74, heightMm: 5.5,
                    fontSizePt: 7.5, fontWeight: .semibold, fontDesign: .sans,
                    textColorHex: "#FFFFFF",
                    backgroundColorHex: "#0F172A", backgroundOpacity: 0.55,
                    cornerRadiusMm: 1.0, alignment: .center
                ),
                // To callsign inside overlay
                QSLCardElement(
                    kind: .toCallsign,
                    xMm: 11, yMm: 48.5, widthMm: 84, heightMm: 11,
                    fontSizePt: 20, fontWeight: .bold, fontDesign: .mono,
                    textColorHex: "#0F172A", alignment: .leading
                ),
                // PSE/TNX box inside overlay
                QSLCardElement(
                    kind: .qslPseTnxBox,
                    xMm: 99, yMm: 48.5, widthMm: 38, heightMm: 11,
                    fontSizePt: 8.5, fontWeight: .semibold, fontDesign: .sans,
                    textColorHex: "#0F172A",
                    backgroundColorHex: "#F1F5F9", backgroundOpacity: 0.95,
                    borderColorHex: "#334155", borderWidthPt: 0.6, cornerRadiusMm: 1.0,
                    alignment: .center
                ),
                // QSO Table
                QSLCardElement(
                    kind: .qsoDataTable,
                    xMm: 11, yMm: 61.5, widthMm: 126, heightMm: 21,
                    fontSizePt: 8.5, fontWeight: .medium, fontDesign: .mono,
                    textColorHex: "#0F172A",
                    backgroundColorHex: "#FFFFFF", backgroundOpacity: 0.95,
                    borderColorHex: "#334155", borderWidthPt: 0.6,
                    alignment: .center
                ),
                // Footer info
                QSLCardElement(
                    kind: .singleField(.myQth),
                    xMm: 11, yMm: 84.5, widthMm: 65, heightMm: 5.5,
                    fontSizePt: 7.5, fontWeight: .regular, fontDesign: .sans,
                    textColorHex: "#334155", alignment: .leading
                ),
                QSLCardElement(
                    kind: .singleField(.qslMessage),
                    xMm: 76, yMm: 84.5, widthMm: 61, heightMm: 5.5,
                    fontSizePt: 7.5, fontWeight: .semibold, fontDesign: .sans,
                    textColorHex: "#0369A1", alignment: .trailing
                )
            ]
        )
    }

    /// 3. はがき裏面データ印字 (100 x 148 mm 横) - 既製カードへのデータ差し込み用
    public static var postcardDataOnly: QSLCardTemplate {
        QSLCardTemplate(
            id: postcardDataOnlyID,
            name: "はがき裏面データ印字 (100×148mm)",
            cardSize: .postcard,
            orientation: .landscape,
            backgroundColorHex: "#FFFFFF",
            showCropMarks: false,
            useJST: true,
            elements: [
                QSLCardElement(
                    kind: .jarlCallsignBoxes,
                    xMm: 10, yMm: 10, widthMm: 54, heightMm: 12,
                    fontSizePt: 14, fontWeight: .bold, fontDesign: .mono,
                    textColorHex: "#000000", backgroundColorHex: "#FFFFFF", backgroundOpacity: 0,
                    borderColorHex: "#000000", borderWidthPt: 0.8, alignment: .center
                ),
                QSLCardElement(
                    kind: .toCallsign,
                    xMm: 10, yMm: 30, widthMm: 82, heightMm: 12,
                    fontSizePt: 21, fontWeight: .bold, fontDesign: .mono,
                    textColorHex: "#000000", alignment: .leading
                ),
                QSLCardElement(
                    kind: .qslPseTnxBox,
                    xMm: 98, yMm: 30, widthMm: 40, heightMm: 12,
                    fontSizePt: 9, fontWeight: .semibold, fontDesign: .sans,
                    textColorHex: "#000000", backgroundColorHex: "#FFFFFF", backgroundOpacity: 0,
                    borderColorHex: "#000000", borderWidthPt: 0.7, alignment: .center
                ),
                QSLCardElement(
                    kind: .qsoDataTable,
                    xMm: 10, yMm: 47, widthMm: 128, heightMm: 26,
                    fontSizePt: 9, fontWeight: .medium, fontDesign: .mono,
                    textColorHex: "#000000", backgroundColorHex: "#FFFFFF", backgroundOpacity: 0,
                    borderColorHex: "#000000", borderWidthPt: 0.7, alignment: .center
                ),
                QSLCardElement(
                    kind: .singleField(.myRig),
                    xMm: 10, yMm: 77, widthMm: 60, heightMm: 5.5,
                    fontSizePt: 8, fontWeight: .regular, fontDesign: .sans,
                    textColorHex: "#000000", alignment: .leading
                ),
                QSLCardElement(
                    kind: .singleField(.myAntenna),
                    xMm: 74, yMm: 77, widthMm: 64, heightMm: 5.5,
                    fontSizePt: 8, fontWeight: .regular, fontDesign: .sans,
                    textColorHex: "#000000", alignment: .trailing
                ),
                QSLCardElement(
                    kind: .singleField(.remarks),
                    xMm: 10, yMm: 84, widthMm: 128, heightMm: 6,
                    fontSizePt: 8, fontWeight: .regular, fontDesign: .sans,
                    textColorHex: "#000000", alignment: .leading
                )
            ]
        )
    }

    // MARK: - Tailored Portrait Built-in Layouts

    /// JARL標準カード 縦向き (90 x 140 mm)
    static var jarlStandardPortraitElements: [QSLCardElement] {
        [
            QSLCardElement(
                kind: .boxFrame,
                xMm: 4, yMm: 4, widthMm: 82, heightMm: 132,
                backgroundColorHex: "#FFFFFF", backgroundOpacity: 0,
                borderColorHex: "#1E3A8A", borderWidthPt: 1.0, cornerRadiusMm: 1.5
            ),
            QSLCardElement(
                kind: .jarlCallsignBoxes,
                xMm: 7, yMm: 7.5, widthMm: 52, heightMm: 11.5,
                fontSizePt: 13, fontWeight: .bold, fontDesign: .mono,
                textColorHex: "#111827", backgroundColorHex: "#FFFFFF", backgroundOpacity: 1.0,
                borderColorHex: "#DC2626", borderWidthPt: 0.9, alignment: .center
            ),
            QSLCardElement(
                kind: .myCallsign,
                xMm: 7, yMm: 22, widthMm: 76, heightMm: 12,
                fontSizePt: 22, fontWeight: .bold, fontDesign: .sans,
                textColorHex: "#1E3A8A", alignment: .center
            ),
            QSLCardElement(
                kind: .staticText("Confirming QSO with"),
                xMm: 7, yMm: 36, widthMm: 76, heightMm: 5,
                fontSizePt: 7.5, fontWeight: .medium, fontDesign: .sans,
                textColorHex: "#4B5563", alignment: .leading
            ),
            QSLCardElement(
                kind: .toCallsign,
                xMm: 7, yMm: 41, widthMm: 76, heightMm: 12,
                fontSizePt: 20, fontWeight: .bold, fontDesign: .mono,
                textColorHex: "#111827",
                backgroundColorHex: "#EFF6FF", backgroundOpacity: 1.0,
                borderColorHex: "#1E3A8A", borderWidthPt: 0.7, cornerRadiusMm: 1.0,
                alignment: .center
            ),
            QSLCardElement(
                kind: .qslPseTnxBox,
                xMm: 24, yMm: 55.5, widthMm: 42, heightMm: 11.5,
                fontSizePt: 8.5, fontWeight: .semibold, fontDesign: .sans,
                textColorHex: "#1E3A8A",
                backgroundColorHex: "#F8FAFC", backgroundOpacity: 1.0,
                borderColorHex: "#1E3A8A", borderWidthPt: 0.7, cornerRadiusMm: 1.0,
                alignment: .center
            ),
            QSLCardElement(
                kind: .qsoDataTable,
                xMm: 7, yMm: 70, widthMm: 76, heightMm: 32,
                fontSizePt: 7.5, fontWeight: .medium, fontDesign: .mono,
                textColorHex: "#111827",
                backgroundColorHex: "#FFFFFF", backgroundOpacity: 1.0,
                borderColorHex: "#1E3A8A", borderWidthPt: 0.7,
                alignment: .center
            ),
            QSLCardElement(
                kind: .singleField(.myRig),
                xMm: 7, yMm: 105, widthMm: 76, heightMm: 5.5,
                fontSizePt: 7.5, fontWeight: .regular, fontDesign: .sans,
                textColorHex: "#374151", alignment: .leading
            ),
            QSLCardElement(
                kind: .singleField(.myAntenna),
                xMm: 7, yMm: 111, widthMm: 76, heightMm: 5.5,
                fontSizePt: 7.5, fontWeight: .regular, fontDesign: .sans,
                textColorHex: "#374151", alignment: .leading
            ),
            QSLCardElement(
                kind: .singleField(.myQth),
                xMm: 7, yMm: 117, widthMm: 48, heightMm: 5.5,
                fontSizePt: 7.5, fontWeight: .regular, fontDesign: .sans,
                textColorHex: "#374151", alignment: .leading
            ),
            QSLCardElement(
                kind: .singleField(.myJccJcg),
                xMm: 55, yMm: 117, widthMm: 28, heightMm: 5.5,
                fontSizePt: 7.5, fontWeight: .semibold, fontDesign: .sans,
                textColorHex: "#1E3A8A", alignment: .trailing
            ),
            QSLCardElement(
                kind: .singleField(.myGrid),
                xMm: 7, yMm: 123, widthMm: 76, heightMm: 5.5,
                fontSizePt: 7.5, fontWeight: .regular, fontDesign: .mono,
                textColorHex: "#374151", alignment: .leading
            ),
            QSLCardElement(
                kind: .singleField(.qslMessage),
                xMm: 7, yMm: 129, widthMm: 76, heightMm: 5.5,
                fontSizePt: 7.5, fontWeight: .semibold, fontDesign: .sans,
                textColorHex: "#1E3A8A", alignment: .center
            )
        ]
    }

    /// はがきフォトカード 縦向き (100 x 148 mm)
    static var postcardPhotoPortraitElements: [QSLCardElement] {
        [
            QSLCardElement(
                kind: .boxFrame,
                xMm: 6, yMm: 74, widthMm: 88, heightMm: 67,
                backgroundColorHex: "#FFFFFF", backgroundOpacity: 0.88,
                borderColorHex: "#FFFFFF", borderWidthPt: 0.8, cornerRadiusMm: 2.5
            ),
            QSLCardElement(
                kind: .myCallsign,
                xMm: 8, yMm: 7, widthMm: 84, heightMm: 12.5,
                fontSizePt: 23, fontWeight: .bold, fontDesign: .sans,
                textColorHex: "#FFFFFF",
                backgroundColorHex: "#0F172A", backgroundOpacity: 0.72,
                borderColorHex: "#FFFFFF", borderWidthPt: 0.6, cornerRadiusMm: 2.0,
                alignment: .center
            ),
            QSLCardElement(
                kind: .staticText("AMATEUR RADIO STATION QSL"),
                xMm: 8, yMm: 21, widthMm: 84, heightMm: 5.5,
                fontSizePt: 7.5, fontWeight: .semibold, fontDesign: .sans,
                textColorHex: "#FFFFFF",
                backgroundColorHex: "#0F172A", backgroundOpacity: 0.55,
                cornerRadiusMm: 1.0, alignment: .center
            ),
            QSLCardElement(
                kind: .jarlCallsignBoxes,
                xMm: 41, yMm: 29, widthMm: 51, heightMm: 11.5,
                fontSizePt: 13, fontWeight: .bold, fontDesign: .mono,
                textColorHex: "#0F172A",
                backgroundColorHex: "#FFFFFF", backgroundOpacity: 0.92,
                borderColorHex: "#DC2626", borderWidthPt: 0.9, alignment: .center
            ),
            QSLCardElement(
                kind: .toCallsign,
                xMm: 9, yMm: 77, widthMm: 82, heightMm: 10.5,
                fontSizePt: 18, fontWeight: .bold, fontDesign: .mono,
                textColorHex: "#0F172A", alignment: .center
            ),
            QSLCardElement(
                kind: .qslPseTnxBox,
                xMm: 29, yMm: 89, widthMm: 42, heightMm: 11,
                fontSizePt: 8.5, fontWeight: .semibold, fontDesign: .sans,
                textColorHex: "#0F172A",
                backgroundColorHex: "#F1F5F9", backgroundOpacity: 0.95,
                borderColorHex: "#334155", borderWidthPt: 0.6, cornerRadiusMm: 1.0,
                alignment: .center
            ),
            QSLCardElement(
                kind: .qsoDataTable,
                xMm: 9, yMm: 102, widthMm: 82, heightMm: 25,
                fontSizePt: 7.5, fontWeight: .medium, fontDesign: .mono,
                textColorHex: "#0F172A",
                backgroundColorHex: "#FFFFFF", backgroundOpacity: 0.95,
                borderColorHex: "#334155", borderWidthPt: 0.6,
                alignment: .center
            ),
            QSLCardElement(
                kind: .singleField(.myQth),
                xMm: 9, yMm: 129, widthMm: 82, heightMm: 5,
                fontSizePt: 7.5, fontWeight: .regular, fontDesign: .sans,
                textColorHex: "#334155", alignment: .leading
            ),
            QSLCardElement(
                kind: .singleField(.qslMessage),
                xMm: 9, yMm: 134.5, widthMm: 82, heightMm: 5,
                fontSizePt: 7.5, fontWeight: .semibold, fontDesign: .sans,
                textColorHex: "#0369A1", alignment: .center
            )
        ]
    }

    /// はがき裏面データ印字 縦向き (100 x 148 mm)
    static var postcardDataOnlyPortraitElements: [QSLCardElement] {
        [
            QSLCardElement(
                kind: .jarlCallsignBoxes,
                xMm: 8, yMm: 8, widthMm: 54, heightMm: 12,
                fontSizePt: 14, fontWeight: .bold, fontDesign: .mono,
                textColorHex: "#000000", backgroundColorHex: "#FFFFFF", backgroundOpacity: 0,
                borderColorHex: "#000000", borderWidthPt: 0.8, alignment: .center
            ),
            QSLCardElement(
                kind: .toCallsign,
                xMm: 8, yMm: 26, widthMm: 84, heightMm: 12,
                fontSizePt: 20, fontWeight: .bold, fontDesign: .mono,
                textColorHex: "#000000", alignment: .leading
            ),
            QSLCardElement(
                kind: .qslPseTnxBox,
                xMm: 50, yMm: 41, widthMm: 42, heightMm: 12,
                fontSizePt: 9, fontWeight: .semibold, fontDesign: .sans,
                textColorHex: "#000000", backgroundColorHex: "#FFFFFF", backgroundOpacity: 0,
                borderColorHex: "#000000", borderWidthPt: 0.7, alignment: .center
            ),
            QSLCardElement(
                kind: .qsoDataTable,
                xMm: 8, yMm: 58, widthMm: 84, heightMm: 36,
                fontSizePt: 8, fontWeight: .medium, fontDesign: .mono,
                textColorHex: "#000000", backgroundColorHex: "#FFFFFF", backgroundOpacity: 0,
                borderColorHex: "#000000", borderWidthPt: 0.7, alignment: .center
            ),
            QSLCardElement(
                kind: .singleField(.myRig),
                xMm: 8, yMm: 99, widthMm: 84, heightMm: 5.5,
                fontSizePt: 8, fontWeight: .regular, fontDesign: .sans,
                textColorHex: "#000000", alignment: .leading
            ),
            QSLCardElement(
                kind: .singleField(.myAntenna),
                xMm: 8, yMm: 106, widthMm: 84, heightMm: 5.5,
                fontSizePt: 8, fontWeight: .regular, fontDesign: .sans,
                textColorHex: "#000000", alignment: .leading
            ),
            QSLCardElement(
                kind: .singleField(.remarks),
                xMm: 8, yMm: 114, widthMm: 84, heightMm: 10,
                fontSizePt: 8, fontWeight: .regular, fontDesign: .sans,
                textColorHex: "#000000", alignment: .leading
            )
        ]
    }
}
