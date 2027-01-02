#if os(macOS)
import Foundation
import CoreGraphics
import CoreText
import AppKit

public struct QSLCardPrintPage: Identifiable, Sendable {
    public let id: UUID
    public let targetCallsign: String
    public let qsos: [QSORecord]

    public init(id: UUID = UUID(), targetCallsign: String, qsos: [QSORecord]) {
        self.id = id
        self.targetCallsign = targetCallsign
        self.qsos = qsos
    }

    public static func buildPages(
        from qsos: [QSORecord],
        groupByCallsign: Bool,
        maxPerCard: Int = 4,
        sortOrder: RadioHelpers.QSLPrintSortOrder = .chronological
    ) -> [QSLCardPrintPage] {
        guard !qsos.isEmpty else { return [] }
        var pages: [QSLCardPrintPage]
        if !groupByCallsign {
            pages = qsos.map { QSLCardPrintPage(targetCallsign: $0.callsign, qsos: [$0]) }
        } else {
            var order: [String] = []
            var grouped: [String: [QSORecord]] = [:]
            for qso in qsos {
                let key = qso.callsign.uppercased()
                if grouped[key] == nil {
                    order.append(key)
                    grouped[key] = []
                }
                grouped[key]?.append(qso)
            }

            pages = []
            let chunkSize = max(1, maxPerCard)
            for call in order {
                let items = (grouped[call] ?? []).sorted { $0.qsoDateTime < $1.qsoDateTime }
                var idx = 0
                while idx < items.count {
                    let end = min(items.count, idx + chunkSize)
                    pages.append(QSLCardPrintPage(targetCallsign: call, qsos: Array(items[idx..<end])))
                    idx = end
                }
            }
        }

        switch sortOrder {
        case .jarlBureau:
            pages.sort { a, b in
                let ka = RadioHelpers.jarlBureauSortKey(forCallsign: a.targetCallsign, qslVia: a.qsos.first?.qslVia ?? "")
                let kb = RadioHelpers.jarlBureauSortKey(forCallsign: b.targetCallsign, qslVia: b.qsos.first?.qslVia ?? "")
                if ka != kb { return ka < kb }
                return (a.qsos.first?.qsoDateTime ?? .distantPast) < (b.qsos.first?.qsoDateTime ?? .distantPast)
            }
        case .callsignAZ:
            pages.sort { a, b in
                let ca = a.targetCallsign.uppercased()
                let cb = b.targetCallsign.uppercased()
                if ca != cb { return ca < cb }
                return (a.qsos.first?.qsoDateTime ?? .distantPast) < (b.qsos.first?.qsoDateTime ?? .distantPast)
            }
        case .chronological:
            break
        }
        return pages
    }
}

public enum QSLCardRenderer {
    public static let mmToPt: CGFloat = 72.0 / 25.4
    public static let a4WidthMm: CGFloat = 210.0
    public static let a4HeightMm: CGFloat = 297.0

    public static func paperSizePt(template: QSLCardTemplate, layoutMode: QSLPrintLayoutMode) -> CGSize {
        switch layoutMode {
        case .singleCard:
            let dims = template.pageDimensionsMm
            return CGSize(width: CGFloat(dims.widthMm) * mmToPt, height: CGFloat(dims.heightMm) * mmToPt)
        case .a4TwoUp, .a4FourUp:
            return CGSize(width: a4WidthMm * mmToPt, height: a4HeightMm * mmToPt)
        }
    }

    public static func sheetCount(cardCount: Int, layoutMode: QSLPrintLayoutMode) -> Int {
        guard cardCount > 0 else { return 0 }
        let per = layoutMode.cardsPerPage
        return (cardCount + per - 1) / per
    }

    /// Returns card slot rectangles in flipped coordinates (top-left origin) on a sheet.
    public static func cardSlots(template: QSLCardTemplate, layoutMode: QSLPrintLayoutMode) -> [CGRect] {
        let dims = template.pageDimensionsMm
        let cardW = CGFloat(dims.widthMm) * mmToPt
        let cardH = CGFloat(dims.heightMm) * mmToPt

        switch layoutMode {
        case .singleCard:
            return [CGRect(x: 0, y: 0, width: cardW, height: cardH)]
        case .a4TwoUp:
            let sheetW = a4WidthMm * mmToPt
            let sheetH = a4HeightMm * mmToPt

            // Candidate 1: vertical stacking (2 rows x 1 col)
            let vMarginX: CGFloat = 6 * mmToPt
            let vMarginY: CGFloat = 6 * mmToPt
            let vGap: CGFloat = 8 * mmToPt
            let vScale = min(1.0, min((sheetW - vMarginX * 2) / cardW, (sheetH - vMarginY * 2 - vGap) / (cardH * 2)))

            // Candidate 2: side-by-side (1 row x 2 cols; fits two 100x148mm portrait postcards at 1:1!)
            let hMarginX: CGFloat = 3 * mmToPt
            let hMarginY: CGFloat = 6 * mmToPt
            let hGap: CGFloat = 4 * mmToPt
            let hScale = min(1.0, min((sheetW - hMarginX * 2 - hGap) / (cardW * 2), (sheetH - hMarginY * 2) / cardH))

            let useHorizontal: Bool
            if cardW >= cardH && vScale >= 1.0 {
                useHorizontal = false
            } else if abs(hScale - vScale) < 0.001 {
                useHorizontal = cardH > cardW
            } else {
                useHorizontal = hScale > vScale
            }

            if useHorizontal {
                let sw = cardW * hScale
                let sh = cardH * hScale
                let startX = (sheetW - (sw * 2 + hGap)) / 2
                let startY = (sheetH - sh) / 2
                return [
                    CGRect(x: startX, y: startY, width: sw, height: sh),
                    CGRect(x: startX + sw + hGap, y: startY, width: sw, height: sh)
                ]
            } else {
                let sw = cardW * vScale
                let sh = cardH * vScale
                let startX = (sheetW - sw) / 2
                let startY = (sheetH - (sh * 2 + vGap)) / 2
                return [
                    CGRect(x: startX, y: startY, width: sw, height: sh),
                    CGRect(x: startX, y: startY + sh + vGap, width: sw, height: sh)
                ]
            }
        case .a4FourUp:
            let sheetW = a4WidthMm * mmToPt
            let sheetH = a4HeightMm * mmToPt
            // Scale down proportionally if card is wider than half A4 (e.g. 148mm postcard landscape -> fit comfortably)
            let marginX: CGFloat = 8 * mmToPt
            let marginY: CGFloat = 10 * mmToPt
            let gapX: CGFloat = 6 * mmToPt
            let gapY: CGFloat = 8 * mmToPt
            let maxSlotW = (sheetW - marginX * 2 - gapX) / 2
            let maxSlotH = (sheetH - marginY * 2 - gapY) / 2
            let scale = min(1.0, min(maxSlotW / cardW, maxSlotH / cardH))
            let sw = cardW * scale
            let sh = cardH * scale
            let startX = (sheetW - (sw * 2 + gapX)) / 2
            let startY = (sheetH - (sh * 2 + gapY)) / 2
            return [
                CGRect(x: startX, y: startY, width: sw, height: sh),
                CGRect(x: startX + sw + gapX, y: startY, width: sw, height: sh),
                CGRect(x: startX, y: startY + sh + gapY, width: sw, height: sh),
                CGRect(x: startX + sw + gapX, y: startY + sh + gapY, width: sw, height: sh)
            ]
        }
    }

    /// Renders a sheet (1-up, 2-up, or 4-up) into a flipped CGContext (top-left origin).
    public static func renderSheet(
        sheetIndex: Int,
        pages: [QSLCardPrintPage],
        template: QSLCardTemplate,
        station: StationProfile,
        layoutMode: QSLPrintLayoutMode,
        in ctx: CGContext,
        backgroundImage: CGImage? = nil
    ) {
        let sheetSize = paperSizePt(template: template, layoutMode: layoutMode)
        ctx.saveGState()
        ctx.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))
        ctx.fill(CGRect(origin: .zero, size: sheetSize))

        let slots = cardSlots(template: template, layoutMode: layoutMode)
        let startIdx = sheetIndex * layoutMode.cardsPerPage
        let showMarks = layoutMode != .singleCard || template.showCropMarks

        for (slotIdx, slotRect) in slots.enumerated() {
            let pageIdx = startIdx + slotIdx
            guard pageIdx < pages.count else { break }
            let page = pages[pageIdx]
            renderCard(
                in: ctx,
                rect: slotRect,
                template: template,
                qsos: page.qsos,
                station: station,
                includeCropMarks: showMarks,
                backgroundImage: backgroundImage
            )
        }
        ctx.restoreGState()
    }

    /// Renders a single QSL card into `rect` inside a FLIPPED CGContext (origin top-left).
    public static func renderCard(
        in ctx: CGContext,
        rect: CGRect,
        template: QSLCardTemplate,
        qsos: [QSORecord],
        station: StationProfile,
        includeCropMarks: Bool = false,
        backgroundImage: CGImage? = nil,
        selectedElementID: UUID? = nil
    ) {
        let dims = template.pageDimensionsMm
        let cardWmm = CGFloat(dims.widthMm)
        let cardHmm = CGFloat(dims.heightMm)
        guard cardWmm > 0, cardHmm > 0 else { return }

        let scaleX = rect.width / (cardWmm * mmToPt)
        let scaleY = rect.height / (cardHmm * mmToPt)

        ctx.saveGState()

        // Optional crop marks outside card rect
        if includeCropMarks {
            drawCropMarks(in: ctx, rect: rect)
        }

        // Clip to card boundary
        ctx.addRect(rect)
        ctx.clip()

        // Transform to card-local unscaled point coordinates (top-left origin)
        ctx.translateBy(x: rect.origin.x, y: rect.origin.y)
        ctx.scaleBy(x: scaleX, y: scaleY)

        // Apply print offset calibration
        let offsetX = CGFloat(template.printOffsetXMm) * mmToPt
        let offsetY = CGFloat(template.printOffsetYMm) * mmToPt
        let localBounds = CGRect(x: 0, y: 0, width: cardWmm * mmToPt, height: cardHmm * mmToPt)

        // Background color
        ctx.setFillColor(RadioHelpers.cgColor(fromHex: template.backgroundColorHex))
        ctx.fill(localBounds)

        // Background image
        if let image = backgroundImage ?? loadBackgroundImage(filename: template.backgroundImageFilename) {
            drawBackgroundImage(
                image,
                in: ctx,
                bounds: localBounds,
                scaleMode: template.backgroundImageScaleMode,
                opacity: template.backgroundImageOpacity
            )
        }

        // Background scrim (overall dim/lighten tint for readability over busy photos)
        if template.backgroundScrimOpacity > 0.001 {
            ctx.saveGState()
            ctx.setFillColor(RadioHelpers.cgColor(fromHex: template.backgroundScrimColorHex, alpha: template.backgroundScrimOpacity))
            ctx.fill(localBounds)
            ctx.restoreGState()
        }

        // Photo frame / band / bottom gradient scrim
        drawPhotoFrame(template: template, in: localBounds, ctx: ctx)

        // Apply offset for printable elements
        ctx.translateBy(x: offsetX, y: offsetY)

        // Wrap AppKit NSGraphicsContext as flipped for crisp text + Japanese fallback
        let nsContext = NSGraphicsContext(cgContext: ctx, flipped: true)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = nsContext

        for element in template.elements where element.isVisible {
            let elemRect = CGRect(
                x: CGFloat(element.xMm) * mmToPt,
                y: CGFloat(element.yMm) * mmToPt,
                width: CGFloat(element.widthMm) * mmToPt,
                height: CGFloat(element.heightMm) * mmToPt
            )
            drawElement(element, in: elemRect, ctx: ctx, template: template, qsos: qsos, station: station)

            if let selID = selectedElementID, selID == element.id {
                ctx.saveGState()
                ctx.setStrokeColor(CGColor(srgbRed: 0.145, green: 0.388, blue: 0.922, alpha: 0.95))
                ctx.setLineWidth(1.5)
                ctx.setLineDash(phase: 0, lengths: [4, 3])
                ctx.stroke(elemRect)
                ctx.restoreGState()
            }
        }

        NSGraphicsContext.restoreGraphicsState()
        ctx.restoreGState()
    }

    public static func renderPDFData(
        pages: [QSLCardPrintPage],
        template: QSLCardTemplate,
        station: StationProfile,
        layoutMode: QSLPrintLayoutMode = .singleCard,
        backgroundImage: CGImage? = nil
    ) -> Data {
        let data = NSMutableData()
        guard let consumer = CGDataConsumer(data: data as CFMutableData) else {
            return Data()
        }

        let size = paperSizePt(template: template, layoutMode: layoutMode)
        var mediaBox = CGRect(origin: .zero, size: size)
        guard let pdfCtx = CGContext(consumer: consumer, mediaBox: &mediaBox, nil) else {
            return Data()
        }

        let totalSheets = max(1, sheetCount(cardCount: pages.count, layoutMode: layoutMode))
        let bgImg = backgroundImage ?? loadBackgroundImage(filename: template.backgroundImageFilename)

        for sheetIdx in 0..<totalSheets {
            pdfCtx.beginPDFPage(nil)
            // Flip PDF page coordinate space so (0, 0) is top-left
            pdfCtx.saveGState()
            pdfCtx.translateBy(x: 0, y: size.height)
            pdfCtx.scaleBy(x: 1, y: -1)

            renderSheet(
                sheetIndex: sheetIdx,
                pages: pages,
                template: template,
                station: station,
                layoutMode: layoutMode,
                in: pdfCtx,
                backgroundImage: bgImg
            )
            pdfCtx.restoreGState()
            pdfCtx.endPDFPage()
        }

        pdfCtx.closePDF()
        return data as Data
    }

    public static func renderPreviewImage(
        template: QSLCardTemplate,
        qsos: [QSORecord],
        station: StationProfile,
        dpi: CGFloat = 150,
        backgroundImage: CGImage? = nil,
        selectedElementID: UUID? = nil,
        includeCropMarks: Bool? = nil
    ) -> CGImage? {
        let dims = template.pageDimensionsMm
        let pxPerMm = dpi / 25.4
        let widthPx = max(1, Int((CGFloat(dims.widthMm) * pxPerMm).rounded()))
        let heightPx = max(1, Int((CGFloat(dims.heightMm) * pxPerMm).rounded()))

        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: widthPx,
            height: heightPx,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }

        // Flip bitmap context to top-left origin
        ctx.translateBy(x: 0, y: CGFloat(heightPx))
        ctx.scaleBy(x: 1, y: -1)

        let scale = dpi / 72.0
        ctx.scaleBy(x: scale, y: scale)

        let cardRect = CGRect(
            x: 0,
            y: 0,
            width: CGFloat(dims.widthMm) * mmToPt,
            height: CGFloat(dims.heightMm) * mmToPt
        )
        renderCard(
            in: ctx,
            rect: cardRect,
            template: template,
            qsos: qsos,
            station: station,
            includeCropMarks: includeCropMarks ?? template.showCropMarks,
            backgroundImage: backgroundImage,
            selectedElementID: selectedElementID
        )
        return ctx.makeImage()
    }

    public static func renderPNGData(
        template: QSLCardTemplate,
        qsos: [QSORecord],
        station: StationProfile,
        dpi: CGFloat = 300,
        backgroundImage: CGImage? = nil,
        includeCropMarks: Bool = false
    ) -> Data? {
        guard let cgImage = renderPreviewImage(
            template: template,
            qsos: qsos,
            station: station,
            dpi: dpi,
            backgroundImage: backgroundImage,
            selectedElementID: nil,
            includeCropMarks: includeCropMarks
        ) else {
            return nil
        }
        let rep = NSBitmapImageRep(cgImage: cgImage)
        return rep.representation(using: .png, properties: [:])
    }

    public static func pngFilename(
        for page: QSLCardPrintPage,
        index: Int? = nil,
        timezone: DisplayTimezone = .jst
    ) -> String {
        let unsafeChars = CharacterSet(charactersIn: ":/\\*?\"<>| \t\r\n")
        let replaced = page.targetCallsign
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .uppercased()
            .replacingOccurrences(of: "/", with: "-")
        let safeCall = replaced
            .unicodeScalars
            .map { unsafeChars.contains($0) ? "_" : String($0) }
            .joined()
        let callPart = safeCall.isEmpty ? "CARD" : safeCall

        let datePart: String
        if let qsoDate = page.qsos.first?.qsoDateTime {
            if timezone == .utc {
                datePart = RadioHelpers.formatADIFDateUTC(qsoDate)
            } else {
                datePart = RadioHelpers.formatDateOnly(qsoDate, timezone: timezone)
                    .replacingOccurrences(of: "-", with: "")
                    .replacingOccurrences(of: "/", with: "")
            }
        } else {
            datePart = RadioHelpers.formatADIFDateUTC(Date())
        }

        if let index {
            return String(format: "%03d_QSL_%@_%@.png", index, callPart, datePart)
        }
        return "QSL_\(callPart)_\(datePart).png"
    }

    public static func loadBackgroundImage(filename: String?) -> CGImage? {
        guard let url = AppStoragePaths.urlForCardAsset(filename: filename),
              let nsImage = NSImage(contentsOf: url) else {
            return nil
        }
        return nsImage.cgImage(forProposedRect: nil, context: nil, hints: nil)
    }

    // MARK: - Private drawing helpers

    private static func drawCropMarks(in ctx: CGContext, rect: CGRect) {
        ctx.saveGState()
        ctx.setStrokeColor(CGColor(srgbRed: 0.25, green: 0.25, blue: 0.25, alpha: 0.8))
        ctx.setLineWidth(0.45)

        let offset: CGFloat = 1.5 * mmToPt
        let len: CGFloat = 4.0 * mmToPt

        let corners: [(CGPoint, CGFloat, CGFloat)] = [
            (CGPoint(x: rect.minX, y: rect.minY), -1, -1),
            (CGPoint(x: rect.maxX, y: rect.minY), 1, -1),
            (CGPoint(x: rect.minX, y: rect.maxY), -1, 1),
            (CGPoint(x: rect.maxX, y: rect.maxY), 1, 1)
        ]

        for (pt, dx, dy) in corners {
            ctx.move(to: CGPoint(x: pt.x + dx * offset, y: pt.y))
            ctx.addLine(to: CGPoint(x: pt.x + dx * (offset + len), y: pt.y))
            ctx.move(to: CGPoint(x: pt.x, y: pt.y + dy * offset))
            ctx.addLine(to: CGPoint(x: pt.x, y: pt.y + dy * (offset + len)))
        }
        ctx.strokePath()
        ctx.restoreGState()
    }

    private static func drawBackgroundImage(
        _ image: CGImage,
        in ctx: CGContext,
        bounds: CGRect,
        scaleMode: QSLBackgroundScaleMode,
        opacity: Double
    ) {
        let imgW = CGFloat(image.width)
        let imgH = CGFloat(image.height)
        guard imgW > 0, imgH > 0 else { return }

        let targetRect: CGRect
        let imgAspect = imgW / imgH
        let boxAspect = bounds.width / bounds.height

        switch scaleMode {
        case .fill:
            if imgAspect > boxAspect {
                let h = bounds.height
                let w = h * imgAspect
                targetRect = CGRect(x: bounds.midX - w / 2, y: bounds.minY, width: w, height: h)
            } else {
                let w = bounds.width
                let h = w / imgAspect
                targetRect = CGRect(x: bounds.minX, y: bounds.midY - h / 2, width: w, height: h)
            }
        case .fit:
            if imgAspect > boxAspect {
                let w = bounds.width
                let h = w / imgAspect
                targetRect = CGRect(x: bounds.minX, y: bounds.midY - h / 2, width: w, height: h)
            } else {
                let h = bounds.height
                let w = h * imgAspect
                targetRect = CGRect(x: bounds.midX - w / 2, y: bounds.minY, width: w, height: h)
            }
        }

        ctx.saveGState()
        ctx.setAlpha(CGFloat(max(0, min(1, opacity))))
        // IMPORTANT: In a flipped CGContext, CGContext.draw draws images upside-down unless we invert Y locally!
        ctx.translateBy(x: 0, y: bounds.height)
        ctx.scaleBy(x: 1, y: -1)
        let flippedTarget = CGRect(
            x: targetRect.origin.x,
            y: bounds.height - targetRect.maxY,
            width: targetRect.width,
            height: targetRect.height
        )
        ctx.draw(image, in: flippedTarget)
        ctx.restoreGState()
    }

    private static func drawPhotoFrame(template: QSLCardTemplate, in bounds: CGRect, ctx: CGContext) {
        switch template.photoFrameMode {
        case .none:
            break

        case .whiteBorder:
            let w = max(1.0, CGFloat(template.photoFrameWidthMm)) * mmToPt
            ctx.saveGState()
            ctx.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))
            ctx.fill(CGRect(x: 0, y: 0, width: bounds.width, height: w))
            ctx.fill(CGRect(x: 0, y: bounds.height - w, width: bounds.width, height: w))
            ctx.fill(CGRect(x: 0, y: 0, width: w, height: bounds.height))
            ctx.fill(CGRect(x: bounds.width - w, y: 0, width: w, height: bounds.height))
            ctx.restoreGState()

        case .polaroidBottom:
            let topY = bounds.height * 0.45
            let bandRect = CGRect(x: 0, y: topY, width: bounds.width, height: bounds.height - topY)
            ctx.saveGState()
            ctx.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.94))
            ctx.fill(bandRect)
            ctx.setStrokeColor(CGColor(srgbRed: 0.80, green: 0.84, blue: 0.88, alpha: 0.95))
            ctx.setLineWidth(0.6)
            ctx.move(to: CGPoint(x: 0, y: topY))
            ctx.addLine(to: CGPoint(x: bounds.width, y: topY))
            ctx.strokePath()
            ctx.restoreGState()

        case .glassScrimBottom:
            let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
            let bottomAlpha = max(0.62, template.backgroundScrimOpacity)
            let startColor = RadioHelpers.cgColor(fromHex: template.backgroundScrimColorHex, alpha: 0.0)
            let endColor = RadioHelpers.cgColor(fromHex: template.backgroundScrimColorHex, alpha: bottomAlpha)
            guard let gradient = CGGradient(
                colorsSpace: colorSpace,
                colors: [startColor, endColor] as CFArray,
                locations: [0.0, 1.0]
            ) else { return }
            ctx.saveGState()
            ctx.drawLinearGradient(
                gradient,
                start: CGPoint(x: 0, y: bounds.height * 0.30),
                end: CGPoint(x: 0, y: bounds.height),
                options: [.drawsAfterEndLocation]
            )
            ctx.restoreGState()
        }
    }

    private static func drawElement(
        _ elem: QSLCardElement,
        in rect: CGRect,
        ctx: CGContext,
        template: QSLCardTemplate,
        qsos: [QSORecord],
        station: StationProfile
    ) {
        let primaryQSO = qsos.first
        let cornerPt = CGFloat(elem.cornerRadiusMm) * mmToPt

        // Draw box background & border for generic elements (table & jarl boxes handle their own borders)
        let drawsOwnFrame: Bool = {
            switch elem.kind {
            case .qsoDataTable, .jarlCallsignBoxes: return true
            default: return false
            }
        }()

        if !drawsOwnFrame {
            drawRoundedBackgroundAndBorder(
                in: ctx,
                rect: rect,
                cornerRadius: cornerPt,
                bgHex: elem.backgroundColorHex,
                bgOpacity: elem.backgroundOpacity,
                borderHex: elem.borderColorHex,
                borderWidth: CGFloat(elem.borderWidthPt),
                shadowElement: elem
            )
        }

        let tz: DisplayTimezone = template.useJST ? .jst : .utc

        switch elem.kind {
        case .boxFrame:
            break

        case .staticText(let text):
            drawText(text, in: rect.insetBy(dx: 2, dy: 1), element: elem)

        case .myCallsign:
            let resolved = (primaryQSO?.myCallsign.isEmpty == false ? primaryQSO?.myCallsign : nil) ?? station.myCallsign
            let display = resolved.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "YOUR CALL" : resolved.uppercased()
            drawText(display, in: rect.insetBy(dx: 2, dy: 1), element: elem)

        case .toCallsign:
            let call = primaryQSO?.callsign.uppercased() ?? "JJ1*XX"
            drawText("TO \(call)", in: rect.insetBy(dx: 4, dy: 1), element: elem)

        case .jarlCallsignBoxes:
            let call = primaryQSO?.callsign.uppercased() ?? "JJ1*XX"
            drawJARLBoxes(callsign: call, in: rect, ctx: ctx, element: elem)

        case .qslPseTnxBox:
            let received = qsos.contains(where: { $0.paperQslRcvd })
            drawPseTnxBox(isThankYou: received, in: rect, ctx: ctx, element: elem)

        case .qsoDataTable:
            drawQSOTable(qsos: qsos, timezone: tz, in: rect, ctx: ctx, element: elem)

        case .singleField(let fieldType):
            let text = fieldText(fieldType, qso: primaryQSO, station: station, timezone: tz)
            drawText(text, in: rect.insetBy(dx: 2, dy: 0.5), element: elem)
        }
    }

    private static func drawRoundedBackgroundAndBorder(
        in ctx: CGContext,
        rect: CGRect,
        cornerRadius: CGFloat,
        bgHex: String,
        bgOpacity: Double,
        borderHex: String,
        borderWidth: CGFloat,
        shadowElement: QSLCardElement? = nil
    ) {
        let clampedR = min(cornerRadius, min(rect.width, rect.height) / 2)
        let path = CGPath(roundedRect: rect, cornerWidth: clampedR, cornerHeight: clampedR, transform: nil)
        if bgOpacity > 0.001 {
            ctx.saveGState()
            if let s = shadowElement, s.shadowEnabled {
                applyShadow(from: s, in: ctx)
            }
            ctx.addPath(path)
            ctx.setFillColor(RadioHelpers.cgColor(fromHex: bgHex, alpha: bgOpacity))
            ctx.fillPath()
            ctx.restoreGState()
        }
        if borderWidth > 0.01 {
            ctx.saveGState()
            ctx.addPath(path)
            ctx.setStrokeColor(RadioHelpers.cgColor(fromHex: borderHex, alpha: 1.0))
            ctx.setLineWidth(borderWidth)
            ctx.strokePath()
            ctx.restoreGState()
        }
    }

    private static func applyShadow(from element: QSLCardElement, in ctx: CGContext) {
        guard element.shadowEnabled, element.shadowOpacity > 0.001 else { return }
        let color = RadioHelpers.cgColor(fromHex: element.shadowColorHex, alpha: element.shadowOpacity)
        // CoreGraphics shadow offset is in base (unflipped) space; negate Y so shadow falls downward visually.
        ctx.setShadow(
            offset: CGSize(width: CGFloat(element.shadowOffsetXPt), height: -CGFloat(element.shadowOffsetYPt)),
            blur: CGFloat(max(0, element.shadowRadiusPt)),
            color: color
        )
    }

    private static func makeNSShadow(from element: QSLCardElement) -> NSShadow? {
        guard element.shadowEnabled, element.shadowOpacity > 0.001 else { return nil }
        let shadow = NSShadow()
        shadow.shadowColor = nsColor(hex: element.shadowColorHex, alpha: element.shadowOpacity)
        shadow.shadowBlurRadius = CGFloat(max(0, element.shadowRadiusPt))
        // NSShadow offsets align with base coordinates when drawing in a flipped CGContext; negate Y to fall downward visually.
        shadow.shadowOffset = NSSize(width: CGFloat(element.shadowOffsetXPt), height: -CGFloat(element.shadowOffsetYPt))
        return shadow
    }

    private static func drawJARLBoxes(callsign: String, in rect: CGRect, ctx: CGContext, element: QSLCardElement) {
        let labelHeight: CGFloat = min(9, rect.height * 0.28)
        let labelRect = CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: labelHeight)
        let boxArea = CGRect(x: rect.minX, y: rect.minY + labelHeight, width: rect.width, height: rect.height - labelHeight)

        // Small header caption with optional subtle backdrop for contrast over dark/colorful photos
        let captionFont = nsFont(size: 5.5, weight: .semibold, design: .sans)
        let captionColor = nsColor(hex: element.borderColorHex)
        if element.backgroundOpacity > 0.001 {
            let captionBg = CGRect(x: rect.minX, y: rect.minY, width: min(rect.width, 62), height: labelHeight)
            ctx.saveGState()
            if element.shadowEnabled { applyShadow(from: element, in: ctx) }
            ctx.setFillColor(RadioHelpers.cgColor(fromHex: element.backgroundColorHex, alpha: element.backgroundOpacity))
            ctx.fill(captionBg)
            ctx.restoreGState()
        }
        drawAttributedString("TO RADIO (JARL)", font: captionFont, color: captionColor, alignment: .left, in: labelRect.insetBy(dx: 1.5, dy: 0), verticallyCentered: true)

        if element.backgroundOpacity > 0.001 {
            ctx.saveGState()
            if element.shadowEnabled { applyShadow(from: element, in: ctx) }
            ctx.setFillColor(RadioHelpers.cgColor(fromHex: element.backgroundColorHex, alpha: element.backgroundOpacity))
            ctx.fill(boxArea)
            ctx.restoreGState()
        }

        let boxCount = 6
        let cellW = boxArea.width / CGFloat(boxCount)
        let chars = Array(callsign.replacingOccurrences(of: " ", with: "").uppercased())
        let displayChars: [String] = (0..<boxCount).map { idx in
            idx < chars.count ? String(chars[idx]) : ""
        }

        ctx.saveGState()
        ctx.setStrokeColor(RadioHelpers.cgColor(fromHex: element.borderColorHex))
        ctx.setLineWidth(max(0.5, CGFloat(element.borderWidthPt)))
        ctx.stroke(boxArea)

        for i in 1..<boxCount {
            let x = boxArea.minX + cellW * CGFloat(i)
            ctx.move(to: CGPoint(x: x, y: boxArea.minY))
            ctx.addLine(to: CGPoint(x: x, y: boxArea.maxY))
        }
        ctx.strokePath()
        ctx.restoreGState()

        let charFont = nsFont(size: CGFloat(element.fontSizePt), weight: element.fontWeight, design: element.fontDesign)
        let charColor = nsColor(hex: element.textColorHex)

        for i in 0..<boxCount {
            let cellRect = CGRect(x: boxArea.minX + cellW * CGFloat(i), y: boxArea.minY, width: cellW, height: boxArea.height)
            drawAttributedString(displayChars[i], font: charFont, color: charColor, alignment: .center, in: cellRect, verticallyCentered: true)
        }
    }

    private static func drawPseTnxBox(isThankYou: Bool, in rect: CGRect, ctx: CGContext, element: QSLCardElement) {
        let halfW = rect.width / 2
        let pseRect = CGRect(x: rect.minX, y: rect.minY, width: halfW, height: rect.height)
        let tnxRect = CGRect(x: rect.minX + halfW, y: rect.minY, width: halfW, height: rect.height)

        // Divider line
        ctx.saveGState()
        ctx.setStrokeColor(RadioHelpers.cgColor(fromHex: element.borderColorHex, alpha: 0.7))
        ctx.setLineWidth(0.6)
        ctx.move(to: CGPoint(x: rect.midX, y: rect.minY + 3))
        ctx.addLine(to: CGPoint(x: rect.midX, y: rect.maxY - 3))
        ctx.strokePath()
        ctx.restoreGState()

        let labelFont = nsFont(size: max(6.5, CGFloat(element.fontSizePt)), weight: .bold, design: .sans)
        let subFont = nsFont(size: max(5.5, CGFloat(element.fontSizePt) * 0.72), weight: .medium, design: .sans)
        let activeColor = nsColor(hex: element.textColorHex)
        let dimColor = nsColor(hex: element.textColorHex, alpha: 0.35)

        let pseMark = isThankYou ? "☐" : "☑"
        let tnxMark = isThankYou ? "☑" : "☐"

        drawAttributedString("\(pseMark) PSE\nQSL", font: labelFont, color: isThankYou ? dimColor : activeColor, alignment: .center, in: pseRect.insetBy(dx: 1, dy: 2), verticallyCentered: true)
        drawAttributedString("\(tnxMark) TNX\nQSL", font: labelFont, color: isThankYou ? activeColor : dimColor, alignment: .center, in: tnxRect.insetBy(dx: 1, dy: 2), verticallyCentered: true)
        _ = subFont
    }

    private static func drawQSOTable(
        qsos: [QSORecord],
        timezone: DisplayTimezone,
        in rect: CGRect,
        ctx: CGContext,
        element: QSLCardElement
    ) {
        let headers = ["DATE", "TIME (\(timezone.shortLabel))", "FREQ / BAND", "MODE", "RST", "GL / JCC"]
        let colWeights: [CGFloat] = [1.35, 1.36, 1.44, 0.80, 0.75, 1.35]
        let totalWeight = colWeights.reduce(0, +)
        let colWidths = colWeights.map { rect.width * ($0 / totalWeight) }

        let rowCount = max(1, min(4, max(qsos.count, 1)))
        let headerH = min(14.0, rect.height * 0.28)
        let bodyH = rect.height - headerH
        let rowH = bodyH / CGFloat(rowCount)

        // Background
        if element.backgroundOpacity > 0.001 {
            ctx.saveGState()
            if element.shadowEnabled { applyShadow(from: element, in: ctx) }
            ctx.setFillColor(RadioHelpers.cgColor(fromHex: element.backgroundColorHex, alpha: element.backgroundOpacity))
            ctx.fill(rect)
            ctx.restoreGState()
        }

        // Header fill
        ctx.saveGState()
        ctx.setFillColor(RadioHelpers.cgColor(fromHex: element.borderColorHex, alpha: 0.14))
        ctx.fill(CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: headerH))
        ctx.restoreGState()

        // Borders & Grid
        ctx.saveGState()
        ctx.setStrokeColor(RadioHelpers.cgColor(fromHex: element.borderColorHex))
        ctx.setLineWidth(max(0.5, CGFloat(element.borderWidthPt)))
        ctx.stroke(rect)

        // Horizontal header divider
        ctx.move(to: CGPoint(x: rect.minX, y: rect.minY + headerH))
        ctx.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + headerH))

        // Row dividers
        for r in 1..<rowCount {
            let y = rect.minY + headerH + rowH * CGFloat(r)
            ctx.move(to: CGPoint(x: rect.minX, y: y))
            ctx.addLine(to: CGPoint(x: rect.maxX, y: y))
        }

        // Column dividers
        var xCursor = rect.minX
        for c in 0..<(colWidths.count - 1) {
            xCursor += colWidths[c]
            ctx.move(to: CGPoint(x: xCursor, y: rect.minY))
            ctx.addLine(to: CGPoint(x: xCursor, y: rect.maxY))
        }
        ctx.strokePath()
        ctx.restoreGState()

        // Draw Header Text
        let widthScale = min(1.0, rect.width / 260.0)
        let headerFont = nsFont(size: max(4.8, CGFloat(element.fontSizePt) * 0.75 * widthScale), weight: .bold, design: .sans)
        let textColor = nsColor(hex: element.textColorHex)
        xCursor = rect.minX
        for (idx, h) in headers.enumerated() {
            let cell = CGRect(x: xCursor, y: rect.minY, width: colWidths[idx], height: headerH)
            drawAttributedString(h, font: headerFont, color: textColor, alignment: .center, in: cell.insetBy(dx: 1, dy: 0), verticallyCentered: true)
            xCursor += colWidths[idx]
        }

        // Draw Data Rows
        let baseBodySize: CGFloat = rowH < 24 ? CGFloat(element.fontSizePt) * 0.80 : CGFloat(element.fontSizePt)
        let effectiveBodySize: CGFloat = max(5.5, baseBodySize * widthScale)
        let bodyFont = nsFont(size: effectiveBodySize, weight: element.fontWeight, design: element.fontDesign)
        let useCompactDate = colWidths[0] < 48
        let displayQSOs = qsos.isEmpty ? [QSORecord(callsign: "JJ1*XX", band: "40m", mode: "SSB")] : Array(qsos.prefix(rowCount))
        for (rowIdx, qso) in displayQSOs.enumerated() {
            let y = rect.minY + headerH + rowH * CGFloat(rowIdx)
            let freqBand: String
            if let _ = qso.frequencyMHz {
                freqBand = rowH < 24 ? "\(qso.formattedFrequency) (\(qso.band))" : "\(qso.formattedFrequency)MHz\n(\(qso.band))"
            } else {
                freqBand = qso.band
            }
            let extra = !qso.jccJcg.isEmpty ? qso.jccJcg : qso.gridSquare
            let dateStr = useCompactDate
                ? RadioHelpers.formatCompactDate(qso.qsoDateTime, timezone: timezone)
                : RadioHelpers.formatDateOnly(qso.qsoDateTime, timezone: timezone)
            let formattedTime = RadioHelpers.formatTimeOnly(qso.qsoDateTime, timezone: timezone)
            let timeStr = (colWidths[1] < 42 && rowH >= 22)
                ? "\(formattedTime)\n\(timezone.shortLabel)"
                : "\(formattedTime) \(timezone.shortLabel)"
            let values: [String] = [
                dateStr,
                timeStr,
                freqBand,
                qso.displayMode,
                "\(qso.rstSent)",
                extra.isEmpty ? "-" : extra
            ]
            xCursor = rect.minX
            for (cIdx, val) in values.enumerated() {
                let cell = CGRect(x: xCursor, y: y, width: colWidths[cIdx], height: rowH)
                drawAttributedString(val, font: bodyFont, color: textColor, alignment: .center, in: cell.insetBy(dx: 1, dy: 1), verticallyCentered: true)
                xCursor += colWidths[cIdx]
            }
        }
    }

    private static func fieldText(
        _ field: QSLFieldType,
        qso: QSORecord?,
        station: StationProfile,
        timezone: DisplayTimezone
    ) -> String {
        switch field {
        case .qsoDate:
            return qso.map { RadioHelpers.formatDateOnly($0.qsoDateTime, timezone: timezone) } ?? ""
        case .qsoTime:
            return qso.map { "\(RadioHelpers.formatTimeOnly($0.qsoDateTime, timezone: timezone)) \(timezone.shortLabel)" } ?? ""
        case .band:
            return qso?.band ?? ""
        case .frequency:
            return qso?.frequencyMHz != nil ? "\(qso!.formattedFrequency) MHz" : ""
        case .mode:
            return qso?.displayMode ?? ""
        case .rstSent:
            return qso.map { "RST \($0.rstSent)" } ?? ""
        case .rstRcvd:
            return qso.map { "RCVD \($0.rstRcvd)" } ?? ""
        case .power:
            return qso?.formattedPower ?? (station.defaultPowerWatts.map { "\(Int($0))W" } ?? "")
        case .operatorName:
            return qso?.operatorName ?? ""
        case .theirQth:
            return qso?.qth ?? ""
        case .theirGrid:
            return qso?.gridSquare ?? ""
        case .jccJcg:
            return qso?.jccJcg ?? ""
        case .myRig:
            let rig = (qso?.myRig.isEmpty == false ? qso?.myRig : nil) ?? station.defaultRig
            return rig.isEmpty ? "" : "RIG: \(rig)"
        case .myAntenna:
            let ant = (qso?.myAntenna.isEmpty == false ? qso?.myAntenna : nil) ?? station.defaultAntenna
            return ant.isEmpty ? "" : "ANT: \(ant)"
        case .myQth:
            let qth = (qso?.myQth.isEmpty == false ? qso?.myQth : nil) ?? station.myQth
            return qth.isEmpty ? "" : "QTH: \(qth)"
        case .myGrid:
            let gl = (qso?.myGridSquare.isEmpty == false ? qso?.myGridSquare : nil) ?? station.myGridSquare
            return gl.isEmpty ? "" : "GL: \(gl)"
        case .myJccJcg:
            return (qso?.myJccJcg.isEmpty == false ? qso?.myJccJcg : nil) ?? station.myJccJcg
        case .remarks:
            return qso?.remarks ?? ""
        case .qslMessage:
            return (qso?.qslMessage.isEmpty == false ? qso?.qslMessage : nil) ?? station.defaultQslMessage
        case .qslMethod:
            return qso?.paperQslMethod.displayName ?? ""
        case .myOperatorName:
            return station.operatorName
        case .myPotaRef:
            let p = qso?.myPotaRef ?? ""
            return p.isEmpty ? "" : "POTA: \(p)"
        case .theirPotaRef:
            let p = qso?.theirPotaRef ?? ""
            return p.isEmpty ? "" : "POTA: \(p)"
        }
    }

    private static func drawText(_ text: String, in rect: CGRect, element: QSLCardElement) {
        let font = nsFont(size: CGFloat(element.fontSizePt), weight: element.fontWeight, design: element.fontDesign)
        let color = nsColor(hex: element.textColorHex)
        let align: NSTextAlignment
        switch element.alignment {
        case .leading: align = .left
        case .center: align = .center
        case .trailing: align = .right
        }
        // Only apply text shadow directly when the element has no opaque box (box already casts shadow)
        let applyTextShadow = element.shadowEnabled && element.backgroundOpacity < 0.15
        let textShadow = applyTextShadow ? makeNSShadow(from: element) : nil
        let strokeColor = element.textStrokeWidthPt > 0.01 ? nsColor(hex: element.textStrokeColorHex) : nil
        let strokeWidthPt = CGFloat(max(0, element.textStrokeWidthPt))
        drawAttributedString(
            text,
            font: font,
            color: color,
            alignment: align,
            in: rect,
            verticallyCentered: true,
            strokeColor: strokeColor,
            strokeWidthPt: strokeWidthPt,
            shadow: textShadow
        )
    }

    private static func drawAttributedString(
        _ text: String,
        font: NSFont,
        color: NSColor,
        alignment: NSTextAlignment,
        in rect: CGRect,
        verticallyCentered: Bool,
        strokeColor: NSColor? = nil,
        strokeWidthPt: CGFloat = 0,
        shadow: NSShadow? = nil
    ) {
        guard !text.isEmpty, rect.width > 1, rect.height > 1 else { return }

        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = alignment
        paragraph.lineBreakMode = .byTruncatingTail

        let baseAttrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: color,
            .paragraphStyle: paragraph
        ]
        let attrStr = NSAttributedString(string: text, attributes: baseAttrs)
        let measured = attrStr.boundingRect(
            with: CGSize(width: rect.width, height: rect.height * 1.5),
            options: [.usesLineFragmentOrigin, .usesFontLeading]
        )

        let drawRect: CGRect
        if verticallyCentered && measured.height < rect.height {
            let yOffset = (rect.height - measured.height) / 2
            drawRect = CGRect(x: rect.minX, y: rect.minY + yOffset, width: rect.width, height: measured.height + 2)
        } else {
            drawRect = rect
        }

        if let strokeColor, strokeWidthPt > 0.01 {
            // Two-pass halo stroke: rounded outer stroke behind crisp fill.
            let strokePercent = max(3.0, (strokeWidthPt / max(1.0, font.pointSize)) * 200.0)
            var strokeAttrs: [NSAttributedString.Key: Any] = [
                .font: font,
                .paragraphStyle: paragraph,
                .strokeColor: strokeColor,
                .strokeWidth: strokePercent
            ]
            if let shadow {
                strokeAttrs[.shadow] = shadow
            }
            let pad = min(4.0, ceil(strokeWidthPt))
            let strokeRect = drawRect.insetBy(dx: -pad, dy: -pad * 0.5)
            let cgCtx = NSGraphicsContext.current?.cgContext
            cgCtx?.saveGState()
            cgCtx?.setLineJoin(.round)
            cgCtx?.setLineCap(.round)
            NSAttributedString(string: text, attributes: strokeAttrs)
                .draw(with: strokeRect, options: [.usesLineFragmentOrigin, .usesFontLeading])
            cgCtx?.restoreGState()

            // Crisp fill pass on top (no stroke, no shadow)
            let fillAttrs: [NSAttributedString.Key: Any] = [
                .font: font,
                .foregroundColor: color,
                .paragraphStyle: paragraph
            ]
            NSAttributedString(string: text, attributes: fillAttrs)
                .draw(with: strokeRect, options: [.usesLineFragmentOrigin, .usesFontLeading])
        } else if let shadow {
            var shadowAttrs = baseAttrs
            shadowAttrs[.shadow] = shadow
            NSAttributedString(string: text, attributes: shadowAttrs)
                .draw(with: drawRect, options: [.usesLineFragmentOrigin, .usesFontLeading])
        } else {
            attrStr.draw(with: drawRect, options: [.usesLineFragmentOrigin, .usesFontLeading])
        }
    }

    private static func nsFont(size: CGFloat, weight: QSLFontWeight, design: QSLFontDesign) -> NSFont {
        let nsWeight: NSFont.Weight
        switch weight {
        case .regular: nsWeight = .regular
        case .medium: nsWeight = .medium
        case .semibold: nsWeight = .semibold
        case .bold: nsWeight = .bold
        }

        let base: NSFont
        switch design {
        case .sans:
            base = NSFont.systemFont(ofSize: size, weight: nsWeight)
        case .mono:
            base = NSFont.monospacedSystemFont(ofSize: size, weight: nsWeight)
        case .serif:
            let sys = NSFont.systemFont(ofSize: size, weight: nsWeight)
            if let desc = sys.fontDescriptor.withDesign(.serif), let serif = NSFont(descriptor: desc, size: size) {
                base = serif
            } else {
                base = sys
            }
        }
        return base
    }

    private static func nsColor(hex: String, alpha: Double = 1.0) -> NSColor {
        let (r, g, b) = RadioHelpers.rgbComponents(fromHex: hex)
        return NSColor(srgbRed: r, green: g, blue: b, alpha: max(0, min(1, alpha)))
    }
}
#endif
