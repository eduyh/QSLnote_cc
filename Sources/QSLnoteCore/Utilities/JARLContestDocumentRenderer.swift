#if os(macOS)
import Foundation
import CoreGraphics
import AppKit

public enum JARLDocumentKind: String, CaseIterable, Identifiable, Sendable {
    case summaryOnly
    case logSheetOnly
    case combined

    public var id: String { rawValue }
}

/// Renders A4 portrait JARL Contest / QSO Party (NYP) Summary Sheet
/// and multi-page Paper Log Sheet PDFs matching the official JARL forms:
/// - summary-sheet.pdf (JARL 主催コンテスト用サマリーシート)
/// - logsheet.pdf (LOG SHEET / 50 rows per page)
public enum JARLContestDocumentRenderer {
    public static let mmToPt: CGFloat = 72.0 / 25.4
    public static let a4PortraitSizePt = CGSize(width: 210.0 * mmToPt, height: 297.0 * mmToPt)
    public static let marginPt: CGFloat = 48.0
    public static let rowsPerLogPage: Int = 50

    public static func logPageCount(report: JARLContestCompiledReport) -> Int {
        max(1, Int(ceil(Double(max(1, report.rows.count)) / Double(rowsPerLogPage))))
    }

    public static func pageCount(report: JARLContestCompiledReport, kind: JARLDocumentKind) -> Int {
        switch kind {
        case .summaryOnly:
            return 1
        case .logSheetOnly:
            return logPageCount(report: report)
        case .combined:
            return 1 + logPageCount(report: report)
        }
    }

    public static func renderPDFData(
        report: JARLContestCompiledReport,
        info: JARLContestSubmissionInfo,
        kind: JARLDocumentKind
    ) -> Data {
        let data = NSMutableData()
        var mediaBox = CGRect(origin: .zero, size: a4PortraitSizePt)
        guard let consumer = CGDataConsumer(data: data as CFMutableData),
              let pdfCtx = CGContext(consumer: consumer, mediaBox: &mediaBox, nil) else {
            return Data()
        }

        let totalPages = pageCount(report: report, kind: kind)
        for idx in 0..<totalPages {
            pdfCtx.beginPDFPage(nil)
            pdfCtx.saveGState()
            // Flip coordinate system to top-left origin
            pdfCtx.translateBy(x: 0, y: a4PortraitSizePt.height)
            pdfCtx.scaleBy(x: 1, y: -1)
            renderPage(pageIndex: idx, report: report, info: info, kind: kind, in: pdfCtx)
            pdfCtx.restoreGState()
            pdfCtx.endPDFPage()
        }

        pdfCtx.closePDF()
        return data as Data
    }

    public static func renderPreviewImage(
        pageIndex: Int,
        report: JARLContestCompiledReport,
        info: JARLContestSubmissionInfo,
        kind: JARLDocumentKind,
        dpi: CGFloat = 144
    ) -> CGImage? {
        let scale = dpi / 72.0
        let widthPx = max(1, Int((a4PortraitSizePt.width * scale).rounded()))
        let heightPx = max(1, Int((a4PortraitSizePt.height * scale).rounded()))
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

        ctx.translateBy(x: 0, y: CGFloat(heightPx))
        ctx.scaleBy(x: 1, y: -1)
        ctx.scaleBy(x: scale, y: scale)
        renderPage(pageIndex: pageIndex, report: report, info: info, kind: kind, in: ctx)
        return ctx.makeImage()
    }

    /// Expects a flipped (top-left origin) CGContext in A4 portrait point coordinates.
    public static func renderPage(
        pageIndex: Int,
        report: JARLContestCompiledReport,
        info: JARLContestSubmissionInfo,
        kind: JARLDocumentKind,
        in ctx: CGContext
    ) {
        let nsCtx = NSGraphicsContext(cgContext: ctx, flipped: true)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = nsCtx
        defer { NSGraphicsContext.restoreGraphicsState() }

        // White paper background
        ctx.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))
        ctx.fill(CGRect(origin: .zero, size: a4PortraitSizePt))

        switch kind {
        case .summaryOnly:
            drawSummarySheet(report: report, info: info, in: ctx)
        case .logSheetOnly:
            let totalLogPages = logPageCount(report: report)
            drawLogSheetPage(logPageIndex: pageIndex, totalLogPages: totalLogPages, report: report, info: info, in: ctx)
        case .combined:
            if pageIndex == 0 {
                drawSummarySheet(report: report, info: info, in: ctx)
            } else {
                let totalLogPages = logPageCount(report: report)
                drawLogSheetPage(logPageIndex: pageIndex - 1, totalLogPages: totalLogPages, report: report, info: info, in: ctx)
            }
        }
    }

    // MARK: - Summary Sheet Page (matches official summary-sheet.pdf)

    private static let fixedSummaryBands: [(key: String, display: String)] = [
        ("1.9", "1.9MHz"),
        ("3.5", "3.5MHz"),
        ("7", "7MHz"),
        ("14", "14MHz"),
        ("21", "21MHz"),
        ("28", "28MHz"),
        ("50", "50MHz"),
        ("144", "144MHz"),
        ("430", "430MHz"),
        ("1200", "1200MHz"),
        ("2400", "2400MHz"),
        ("5600", "5600MHz"),
        ("10G", "10.1GHz")
    ]

    private static func drawSummarySheet(
        report: JARLContestCompiledReport,
        info: JARLContestSubmissionInfo,
        in ctx: CGContext
    ) {
        let x0 = marginPt
        let contentW = a4PortraitSizePt.width - marginPt * 2 // ~499.28 pt
        let xEnd = x0 + contentW
        let isNYP = info.preset.isNYP

        // Header: Title (left) & 整理 No dashed box (right)
        drawText(
            "JARL 主催コンテスト用サマリーシート",
            in: CGRect(x: x0, y: 44, width: contentW - 84, height: 22),
            font: gothicFont(size: 15, weight: .bold),
            color: .black,
            alignment: .left
        )

        let seiriW: CGFloat = 68
        let seiriX = xEnd - seiriW
        drawText(
            "整理 No",
            in: CGRect(x: seiriX, y: 33, width: seiriW, height: 11),
            font: gothicFont(size: 7.5),
            color: .black,
            alignment: .left
        )
        drawDashedRect(CGRect(x: seiriX, y: 45, width: seiriW, height: 26), lineWidth: 0.7, dash: [1.6, 1.6], in: ctx)

        // MARK: Upper Two-Column Section
        let yTop: CGFloat = 82
        let tblHeaderH: CGFloat = 28
        let tblRowH: CGFloat = 14.5
        let tblRowCount = 16
        let tblBodyH = tblRowH * CGFloat(tblRowCount) // 232 pt
        let yTotal = yTop + tblHeaderH + tblBodyH      // 342 pt
        let totalRowH: CGFloat = 26

        // Map report band summaries onto the 13 fixed rows + up to 3 extra rows
        var summaryByKey: [String: JARLContestBandSummary] = [:]
        var extraBands: [JARLContestBandSummary] = []
        let fixedKeys = Set(fixedSummaryBands.map(\.key))
        for bs in report.bandSummaries {
            if fixedKeys.contains(bs.bandLabel) {
                summaryByKey[bs.bandLabel] = bs
            } else {
                extraBands.append(bs)
            }
        }

        // Table 1: バンド | 交信局数
        let t1X = x0
        let bandColW: CGFloat = 58
        let qsoColW: CGFloat = 58
        let t1W = bandColW + qsoColW // 116 pt

        drawBorderedRect(CGRect(x: t1X, y: yTop, width: t1W, height: tblHeaderH), lineWidth: 0.8, in: ctx)
        drawTextCenteredVertically("バンド", in: CGRect(x: t1X, y: yTop, width: bandColW, height: tblHeaderH), font: minchoFont(size: 9), alignment: .center)
        drawTextCenteredVertically("交信局数", in: CGRect(x: t1X + bandColW, y: yTop, width: qsoColW, height: tblHeaderH), font: minchoFont(size: 9), alignment: .center)
        drawLine(from: CGPoint(x: t1X + bandColW, y: yTop), to: CGPoint(x: t1X + bandColW, y: yTop + tblHeaderH), width: 0.6, in: ctx)

        // Table 2: 得点
        let t2X = t1X + t1W + 14 // x0 + 130
        let t2W: CGFloat = 52
        drawBorderedRect(CGRect(x: t2X, y: yTop, width: t2W, height: tblHeaderH), lineWidth: 0.8, in: ctx)
        drawTextCenteredVertically("得　点", in: CGRect(x: t2X, y: yTop, width: t2W, height: tblHeaderH), font: minchoFont(size: 9), alignment: .center)

        // Table 3: マルチプライヤー
        let t3X = t2X + t2W + 20 // x0 + 202
        let t3W: CGFloat = 64
        drawBorderedRect(CGRect(x: t3X, y: yTop, width: t3W, height: tblHeaderH), lineWidth: 0.8, in: ctx)
        drawTextCenteredVertically("マルチプライヤー", in: CGRect(x: t3X + 1, y: yTop, width: t3W - 2, height: tblHeaderH), font: minchoFont(size: 7.2), alignment: .center)

        // Draw 16 rows across all 3 tables
        for i in 0..<tblRowCount {
            let ry = yTop + tblHeaderH + CGFloat(i) * tblRowH
            let bandLabel: String
            let bandSummary: JARLContestBandSummary?
            if i < fixedSummaryBands.count {
                bandLabel = fixedSummaryBands[i].display
                bandSummary = summaryByKey[fixedSummaryBands[i].key]
            } else {
                let extraIdx = i - fixedSummaryBands.count
                if extraIdx < extraBands.count {
                    let b = extraBands[extraIdx]
                    bandLabel = b.bandLabel.hasSuffix("Hz") || b.bandLabel.hasSuffix("G")
                        ? (b.bandLabel.hasSuffix("G") ? "\(b.bandLabel)Hz" : b.bandLabel)
                        : "\(b.bandLabel)MHz"
                    bandSummary = b
                } else {
                    bandLabel = ""
                    bandSummary = nil
                }
            }

            // Table 1 cells
            let rBand = CGRect(x: t1X, y: ry, width: bandColW, height: tblRowH)
            let rQSO = CGRect(x: t1X + bandColW, y: ry, width: qsoColW, height: tblRowH)
            drawBorderedRect(rBand, lineWidth: 0.55, in: ctx)
            drawBorderedRect(rQSO, lineWidth: 0.55, in: ctx)
            if !bandLabel.isEmpty {
                drawTextCenteredVertically(
                    bandLabel,
                    in: rBand.insetBy(dx: 4, dy: 0),
                    font: minchoFont(size: 8.5),
                    alignment: .right
                )
            }
            if let bs = bandSummary, bs.validQSOCount > 0 {
                drawTextCenteredVertically(
                    "\(bs.validQSOCount)",
                    in: rQSO,
                    font: valueFont(size: 8.8, monospaced: true),
                    alignment: .center
                )
            }

            // Table 2 cell (得点 - blank for NYP per official qp/sum.pdf)
            let rPts = CGRect(x: t2X, y: ry, width: t2W, height: tblRowH)
            drawBorderedRect(rPts, lineWidth: 0.55, in: ctx)
            if !isNYP, let bs = bandSummary, bs.points > 0 {
                drawTextCenteredVertically(
                    "\(bs.points)",
                    in: rPts,
                    font: valueFont(size: 8.8, monospaced: true),
                    alignment: .center
                )
            }

            // Table 3 cell (マルチプライヤー - blank for NYP per official qp/sum.pdf)
            let rMult = CGRect(x: t3X, y: ry, width: t3W, height: tblRowH)
            drawBorderedRect(rMult, lineWidth: 0.55, in: ctx)
            if !isNYP, let bs = bandSummary, bs.multiplierCount > 0 {
                drawTextCenteredVertically(
                    "\(bs.multiplierCount)",
                    in: rMult,
                    font: valueFont(size: 8.8, monospaced: true),
                    alignment: .center
                )
            }
        }

        // Crisp outer frames for the 3 band tables
        drawBorderedRect(CGRect(x: t1X, y: yTop, width: t1W, height: tblHeaderH + tblBodyH), lineWidth: 0.9, in: ctx)
        drawBorderedRect(CGRect(x: t2X, y: yTop, width: t2W, height: tblHeaderH + tblBodyH), lineWidth: 0.9, in: ctx)
        drawBorderedRect(CGRect(x: t3X, y: yTop, width: t3W, height: tblHeaderH + tblBodyH), lineWidth: 0.9, in: ctx)

        // Bottom Total Row (aligned at yTotal = 342)
        drawTextCenteredVertically("合　計", in: CGRect(x: t1X, y: yTotal, width: bandColW, height: totalRowH), font: minchoFont(size: 9.5), alignment: .center)

        let totalQSORect = CGRect(x: t1X + bandColW, y: yTotal, width: qsoColW, height: totalRowH)
        drawBorderedRect(totalQSORect, lineWidth: 0.9, in: ctx)
        if report.validQSOs > 0 {
            drawTextCenteredVertically("\(report.validQSOs)", in: totalQSORect, font: valueFont(size: 10, monospaced: true, weight: .semibold), alignment: .center)
        }

        let totalPtsRect = CGRect(x: t2X, y: yTotal, width: t2W, height: totalRowH)
        drawBorderedRect(totalPtsRect, lineWidth: 0.9, in: ctx)
        if !isNYP && report.totalPoints > 0 {
            drawTextCenteredVertically("\(report.totalPoints)", in: totalPtsRect, font: valueFont(size: 10, monospaced: true, weight: .semibold), alignment: .center)
        }

        drawTextCenteredVertically("×", in: CGRect(x: t2X + t2W, y: yTotal, width: t3X - (t2X + t2W), height: totalRowH), font: minchoFont(size: 12), alignment: .center)

        let totalMultRect = CGRect(x: t3X, y: yTotal, width: t3W, height: totalRowH)
        drawBorderedRect(totalMultRect, lineWidth: 0.9, in: ctx)
        if !isNYP && report.totalMultipliers > 0 {
            drawTextCenteredVertically("\(report.totalMultipliers)", in: totalMultRect, font: valueFont(size: 10, monospaced: true, weight: .semibold), alignment: .center)
        }

        // Right Column: Contest Name, Category, Callsign, Op Callsign, Total Score
        let xRight = x0 + 286
        let rightW = xEnd - xRight // ~213.28 pt

        // コンテストの名称
        let contestTitle = info.contestName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? info.preset.officialContestName
            : info.contestName
        drawText("コンテストの名称", in: CGRect(x: xRight + 2, y: 82, width: rightW, height: 13), font: minchoFont(size: 9), color: .black, alignment: .left)
        let contestBox = CGRect(x: xRight, y: 96, width: rightW, height: 44)
        drawBorderedRect(contestBox, lineWidth: 1.8, in: ctx)
        let contestFontSize: CGFloat = contestTitle.count > 16 ? 10.0 : (contestTitle.count > 12 ? 11.2 : 12.5)
        drawTextCenteredVertically(contestTitle, in: contestBox.insetBy(dx: 8, dy: 2), font: minchoFont(size: contestFontSize, bold: true), alignment: .center)

        // 参加部門および種目など
        drawText("参加部門および種目など", in: CGRect(x: xRight + 2, y: 146, width: rightW, height: 13), font: minchoFont(size: 9), color: .black, alignment: .left)
        let catBox = CGRect(x: xRight, y: 160, width: rightW, height: 56)
        let catCodeW: CGFloat = 72
        let catHeaderH: CGFloat = 15
        drawBorderedRect(catBox, lineWidth: 0.9, in: ctx)
        drawLine(from: CGPoint(x: xRight, y: catBox.minY + catHeaderH), to: CGPoint(x: xRight + rightW, y: catBox.minY + catHeaderH), width: 0.6, in: ctx)
        drawLine(from: CGPoint(x: xRight + catCodeW, y: catBox.minY), to: CGPoint(x: xRight + catCodeW, y: catBox.maxY), width: 0.6, in: ctx)
        drawTextCenteredVertically("コードナンバー", in: CGRect(x: xRight, y: catBox.minY, width: catCodeW, height: catHeaderH), font: minchoFont(size: 8), alignment: .center)
        drawTextCenteredVertically("名　　称", in: CGRect(x: xRight + catCodeW, y: catBox.minY, width: rightW - catCodeW, height: catHeaderH), font: minchoFont(size: 8), alignment: .center)
        drawTextCenteredVertically(info.categoryCode.uppercased(), in: CGRect(x: xRight + 2, y: catBox.minY + catHeaderH, width: catCodeW - 4, height: catBox.height - catHeaderH), font: valueFont(size: 11.5, monospaced: true, weight: .semibold), alignment: .center)
        let catNameStr = info.resolvedCategoryName
        let catNameFontSize: CGFloat = catNameStr.count > 12 ? 8.2 : 9.8
        drawTextCenteredVertically(catNameStr, in: CGRect(x: xRight + catCodeW + 6, y: catBox.minY + catHeaderH, width: rightW - catCodeW - 12, height: catBox.height - catHeaderH), font: minchoFont(size: catNameFontSize), alignment: .center)

        // コールサイン
        drawText("コールサイン", in: CGRect(x: xRight + 2, y: 222, width: rightW, height: 13), font: minchoFont(size: 9), color: .black, alignment: .left)
        let callBox = CGRect(x: xRight, y: 236, width: rightW, height: 30)
        drawBorderedRect(callBox, lineWidth: 0.9, in: ctx)
        drawTextCenteredVertically(info.callsign.uppercased(), in: callBox.insetBy(dx: 8, dy: 0), font: valueFont(size: 13, monospaced: true, weight: .bold), alignment: .center)

        // 運用者のコールサイン
        drawText("運用者のコールサイン", in: CGRect(x: xRight + 2, y: 272, width: rightW, height: 12), font: minchoFont(size: 8.5), color: .black, alignment: .left)
        drawText("（シングルオペで上記と異なる場合）", in: CGRect(x: xRight + 4, y: 284, width: rightW, height: 11), font: minchoFont(size: 7.2), color: .black, alignment: .left)
        let opCallBox = CGRect(x: xRight, y: 297, width: rightW * 0.88, height: 28)
        drawBorderedRect(opCallBox, lineWidth: 0.8, in: ctx)
        if !info.opCallsign.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            drawTextCenteredVertically(info.opCallsign.uppercased(), in: opCallBox.insetBy(dx: 8, dy: 0), font: valueFont(size: 11.5, monospaced: true, weight: .semibold), alignment: .center)
        }

        // Formula row: × [FD] ＝ [総得点]
        drawTextCenteredVertically("×", in: CGRect(x: t3X + t3W, y: yTotal, width: xRight - (t3X + t3W), height: totalRowH), font: minchoFont(size: 12), alignment: .center)
        let fdBox = CGRect(x: xRight, y: yTotal, width: 28, height: totalRowH)
        drawBorderedRect(fdBox, lineWidth: 0.9, in: ctx)
        let fdTrimmed = info.fdCoefficient.trimmingCharacters(in: .whitespacesAndNewlines)
        if info.preset.requiresFDFields || !fdTrimmed.isEmpty {
            drawTextCenteredVertically(fdTrimmed, in: fdBox, font: valueFont(size: 10.5, monospaced: true, weight: .semibold), alignment: .center)
        }
        drawTextCenteredVertically("＝", in: CGRect(x: fdBox.maxX, y: yTotal, width: 20, height: totalRowH), font: minchoFont(size: 12), alignment: .center)

        let totalScoreBox = CGRect(x: fdBox.maxX + 20, y: yTotal, width: xEnd - (fdBox.maxX + 20), height: totalRowH)
        drawText("総得点", in: CGRect(x: totalScoreBox.minX + 2, y: yTotal - 14, width: totalScoreBox.width, height: 13), font: minchoFont(size: 9.2), color: .black, alignment: .left)
        drawBorderedRect(totalScoreBox, lineWidth: 1.8, in: ctx)
        if !isNYP {
            drawTextCenteredVertically("\(report.totalScore)", in: totalScoreBox.insetBy(dx: 6, dy: 0), font: valueFont(size: 13, monospaced: true, weight: .bold), alignment: .center)
        }
        drawText("↑フィールドデーコンテストの場合は、局種係数を記入", in: CGRect(x: xRight + 2, y: yTotal + 29, width: rightW + 4, height: 11), font: minchoFont(size: 6.8), color: .black, alignment: .left)

        // MARK: Middle Entrant & Registered Club Section
        let midLeftEnd = x0 + 304
        let midFont = minchoFont(size: 9.0)
        let midValFont = valueFont(size: 9.2)
        let cleanAddress = stripLeadingPostalMark(info.address)

        // Line 1: 連絡先：〒 ____
        let addrLabelW: CGFloat = 52
        drawText("連絡先：〒", in: CGRect(x: x0, y: 400, width: addrLabelW, height: 14), font: midFont, color: .black, alignment: .left)
        let addrLine1Rect = CGRect(x: x0 + addrLabelW, y: 399, width: midLeftEnd - (x0 + addrLabelW), height: 14)
        drawUnderline(fromX: addrLine1Rect.minX, toX: addrLine1Rect.maxX, y: 414, in: ctx)

        // Line 2: ____ TEL：____
        let addrLine2Rect = CGRect(x: x0, y: 420, width: 158, height: 14)
        drawUnderline(fromX: addrLine2Rect.minX, toX: addrLine2Rect.maxX, y: 435, in: ctx)
        drawWrappedLines(cleanAddress, lineRects: [addrLine1Rect, addrLine2Rect], font: midValFont, color: .black)

        drawText("TEL：", in: CGRect(x: x0 + 162, y: 421, width: 28, height: 14), font: midFont, color: .black, alignment: .left)
        let telRect = CGRect(x: x0 + 190, y: 420, width: midLeftEnd - (x0 + 190), height: 14)
        drawUnderline(fromX: telRect.minX, toX: telRect.maxX, y: 435, in: ctx)
        drawTextCenteredVertically(info.tel, in: telRect.insetBy(dx: 2, dy: 0), font: valueFont(size: 9.2, monospaced: true), alignment: .left)

        // Line 3: 局免許者の氏名（社団の名称）：____
        let nameLabelW: CGFloat = 136
        drawText("局免許者の氏名（社団の名称）：", in: CGRect(x: x0, y: 442, width: nameLabelW, height: 14), font: midFont, color: .black, alignment: .left)
        let nameRect = CGRect(x: x0 + nameLabelW, y: 441, width: midLeftEnd - (x0 + nameLabelW), height: 14)
        drawUnderline(fromX: nameRect.minX, toX: nameRect.maxX, y: 456, in: ctx)
        drawTextCenteredVertically(info.name, in: nameRect.insetBy(dx: 4, dy: 0), font: midValFont, alignment: .left)

        // Line 4: E-mail：____
        let emailLabelW: CGFloat = 42
        drawText("E-mail：", in: CGRect(x: x0, y: 463, width: emailLabelW, height: 14), font: midFont, color: .black, alignment: .left)
        let emailRect = CGRect(x: x0 + emailLabelW, y: 462, width: midLeftEnd - (x0 + emailLabelW), height: 14)
        drawUnderline(fromX: emailRect.minX, toX: emailRect.maxX, y: 477, in: ctx)
        drawTextCenteredVertically(info.email, in: emailRect.insetBy(dx: 2, dy: 0), font: valueFont(size: 9.0, monospaced: true), alignment: .left)

        // Line 5: 局免許者の無線従事者資格：____
        let licLabelW: CGFloat = 118
        drawText("局免許者の無線従事者資格：", in: CGRect(x: x0, y: 484, width: licLabelW, height: 14), font: midFont, color: .black, alignment: .left)
        let licRect = CGRect(x: x0 + licLabelW, y: 483, width: midLeftEnd - (x0 + licLabelW), height: 14)
        drawUnderline(fromX: licRect.minX, toX: licRect.maxX, y: 498, in: ctx)
        drawTextCenteredVertically(info.licenseClass, in: licRect.insetBy(dx: 4, dy: 0), font: midValFont, alignment: .left)

        // Right: 登録クラブ対抗 table
        let clubX = x0 + 320
        let clubW = xEnd - clubX // ~179.28 pt
        let clubLabelW: CGFloat = 56
        let clubValW = clubW - clubLabelW
        drawText("登録クラブ対抗", in: CGRect(x: clubX, y: 400, width: clubW, height: 13), font: minchoFont(size: 8.8), color: .black, alignment: .left)
        let clubRow1 = CGRect(x: clubX, y: 416, width: clubW, height: 30)
        let clubRow2 = CGRect(x: clubX, y: 446, width: clubW, height: 46)
        drawBorderedRect(CGRect(x: clubX, y: 416, width: clubW, height: 76), lineWidth: 0.9, in: ctx)
        drawLine(from: CGPoint(x: clubX, y: 446), to: CGPoint(x: clubX + clubW, y: 446), width: 0.6, in: ctx)
        drawLine(from: CGPoint(x: clubX + clubLabelW, y: 416), to: CGPoint(x: clubX + clubLabelW, y: 492), width: 0.6, in: ctx)
        drawTextCenteredVertically("登録クラブ\n番　号", in: CGRect(x: clubX, y: clubRow1.minY, width: clubLabelW, height: clubRow1.height), font: minchoFont(size: 7.8), alignment: .center)
        drawTextCenteredVertically("登録クラブ\n名　称", in: CGRect(x: clubX, y: clubRow2.minY, width: clubLabelW, height: clubRow2.height), font: minchoFont(size: 7.8), alignment: .center)
        drawTextCenteredVertically(info.regClubNumber, in: CGRect(x: clubX + clubLabelW + 4, y: clubRow1.minY, width: clubValW - 8, height: clubRow1.height), font: valueFont(size: 9.2, monospaced: true), alignment: .center)
        drawWrappedLines(info.regClubName, lineRects: [
            CGRect(x: clubX + clubLabelW + 5, y: clubRow2.minY + 8, width: clubValW - 10, height: 14),
            CGRect(x: clubX + clubLabelW + 5, y: clubRow2.minY + 24, width: clubValW - 10, height: 14)
        ], font: valueFont(size: 8.4), color: .black)

        // MARK: Power / OpPlace / PowerSupply Section
        // Left: 最大空中線電力 + W + checkboxes
        let pwrLabelPara = NSMutableParagraphStyle()
        pwrLabelPara.lineSpacing = 2.8
        pwrLabelPara.alignment = .left
        ("コンテスト中使用した\n最大空中線電力：" as NSString).draw(
            in: CGRect(x: x0, y: 522, width: 88, height: 32),
            withAttributes: [
                .font: minchoFont(size: 8.1),
                .foregroundColor: NSColor.black,
                .paragraphStyle: pwrLabelPara
            ]
        )
        let pwrRect = CGRect(x: x0 + 88, y: 534, width: 68, height: 15)
        drawUnderline(fromX: pwrRect.minX, toX: pwrRect.maxX, y: 550, in: ctx)
        let powerDisplay = info.isSWL ? "0" : info.maxPowerWatts.trimmingCharacters(in: .whitespacesAndNewlines)
        drawTextCenteredVertically(powerDisplay, in: pwrRect, font: valueFont(size: 10.2, monospaced: true, weight: .semibold), alignment: .center)
        drawText("W", in: CGRect(x: x0 + 160, y: 536, width: 14, height: 14), font: gothicFont(size: 9.5), color: .black, alignment: .left)

        // Checkboxes: □定格出力 / □実測出力
        drawCheckbox(label: "定格出力", checked: info.powerMeasurementKind == .rated, at: CGPoint(x: x0 + 182, y: 526), in: ctx)
        drawCheckbox(label: "実測出力", checked: info.powerMeasurementKind == .measured, at: CGPoint(x: x0 + 182, y: 541), in: ctx)

        // Right: 運用地 & 使用電源
        let opX = x0 + 252
        drawText("運用地：", in: CGRect(x: opX, y: 515, width: 40, height: 14), font: midFont, color: .black, alignment: .left)
        let opRect = CGRect(x: opX + 38, y: 514, width: xEnd - (opX + 38), height: 14)
        drawUnderline(fromX: opRect.minX, toX: opRect.maxX, y: 529, in: ctx)
        drawTextCenteredVertically(info.opPlace, in: opRect.insetBy(dx: 3, dy: 0), font: midValFont, alignment: .left)
        drawText("(連絡先と同一の場合は記入不要)", in: CGRect(x: opX, y: 530, width: xEnd - opX, height: 10), font: minchoFont(size: 6.4), color: .black, alignment: .left)

        drawText("使用電源：", in: CGRect(x: opX, y: 543, width: 48, height: 14), font: midFont, color: .black, alignment: .left)
        let psRect = CGRect(x: opX + 46, y: 542, width: xEnd - (opX + 46), height: 14)
        drawUnderline(fromX: psRect.minX, toX: psRect.maxX, y: 557, in: ctx)
        drawTextCenteredVertically(info.powerSupply, in: psRect.insetBy(dx: 3, dy: 0), font: midValFont, alignment: .left)

        // Newcomer line
        let pnLabel = "ニューカマー種目(PN)に参加・局免許年月日を記入："
        let pnLabelW = ceil((pnLabel as NSString).size(withAttributes: [.font: midFont]).width) + 2
        drawText(pnLabel, in: CGRect(x: x0, y: 568, width: pnLabelW, height: 14), font: midFont, color: .black, alignment: .left)
        let pnRect = CGRect(x: x0 + pnLabelW, y: 567, width: 170, height: 14)
        drawUnderline(fromX: pnRect.minX, toX: pnRect.maxX, y: 582, in: ctx)
        drawTextCenteredVertically(info.licenseDate, in: pnRect.insetBy(dx: 4, dy: 0), font: midValFont, alignment: .left)

        // Silver / Junior line
        let sjLabel = "シルバー種目(XS,CS,SOSV) ／ ジュニア種目(SOJR)に参加・年齢を記入："
        let sjLabelW = ceil((sjLabel as NSString).size(withAttributes: [.font: midFont]).width) + 2
        drawText(sjLabel, in: CGRect(x: x0, y: 591, width: sjLabelW, height: 14), font: midFont, color: .black, alignment: .left)
        let ageRect = CGRect(x: x0 + sjLabelW, y: 590, width: 66, height: 14)
        drawUnderline(fromX: ageRect.minX, toX: ageRect.maxX, y: 605, in: ctx)
        drawTextCenteredVertically(info.age, in: ageRect, font: valueFont(size: 9.5, monospaced: true), alignment: .center)
        drawText("歳", in: CGRect(x: ageRect.maxX + 4, y: 591, width: 18, height: 14), font: midFont, color: .black, alignment: .left)

        // Equipment (3 ruled lines)
        let eqLabel = "使用した設備（リグ名称（自作の場合は終段管名称・個数）、空中線）："
        let eqFont = minchoFont(size: 8.6)
        let eqLabelW = ceil((eqLabel as NSString).size(withAttributes: [.font: eqFont]).width) + 2
        drawText(eqLabel, in: CGRect(x: x0, y: 614, width: eqLabelW, height: 14), font: eqFont, color: .black, alignment: .left)
        let eqLine1 = CGRect(x: x0 + eqLabelW, y: 613, width: xEnd - (x0 + eqLabelW), height: 14)
        let eqLine2 = CGRect(x: x0, y: 634, width: contentW, height: 14)
        let eqLine3 = CGRect(x: x0, y: 655, width: contentW, height: 14)
        drawUnderline(fromX: eqLine1.minX, toX: eqLine1.maxX, y: 628, in: ctx)
        drawUnderline(fromX: eqLine2.minX, toX: eqLine2.maxX, y: 649, in: ctx)
        drawUnderline(fromX: eqLine3.minX, toX: eqLine3.maxX, y: 670, in: ctx)
        drawWrappedLines(info.equipment, lineRects: [eqLine1, eqLine2, eqLine3], font: midValFont, color: .black)

        // Comments / Multi-Op (header + 3 ruled lines)
        drawText(
            "意見（マルチオペ、ゲストオペの場合は、運用者のコールサインまたは、コールサインの無い場合は氏名を記入する）",
            in: CGRect(x: x0, y: 679, width: contentW, height: 13),
            font: minchoFont(size: 8.1),
            color: .black,
            alignment: .left
        )
        let cmtLine1 = CGRect(x: x0, y: 696, width: contentW, height: 14)
        let cmtLine2 = CGRect(x: x0, y: 714, width: contentW, height: 14)
        let cmtLine3 = CGRect(x: x0, y: 732, width: contentW, height: 14)
        drawUnderline(fromX: cmtLine1.minX, toX: cmtLine1.maxX, y: 711, in: ctx)
        drawUnderline(fromX: cmtLine2.minX, toX: cmtLine2.maxX, y: 729, in: ctx)
        drawUnderline(fromX: cmtLine3.minX, toX: cmtLine3.maxX, y: 747, in: ctx)

        let combinedComments: String = {
            let c = info.comments.trimmingCharacters(in: .whitespacesAndNewlines)
            let m = info.multiOpList.trimmingCharacters(in: .whitespacesAndNewlines)
            if !c.isEmpty && !m.isEmpty {
                return "\(c)\n運用者: \(m)"
            }
            return c.isEmpty ? m : c
        }()
        drawWrappedLines(combinedComments, lineRects: [cmtLine1, cmtLine2, cmtLine3], font: valueFont(size: 8.8), color: .black)

        // MARK: Oath & Signature Footer
        drawLine(from: CGPoint(x: x0, y: 756), to: CGPoint(x: xEnd, y: 756), width: 0.9, in: ctx)
        let oathText = "　私は、JARL 制定のコンテスト規約および電波法令にしたがい運用をした結果、ここに提出するサマリーシート\nおよびログシートなどが事実と相違ないものであることを、私の名誉において誓います。"
        let oathParagraph = NSMutableParagraphStyle()
        oathParagraph.lineSpacing = 3.0
        oathParagraph.alignment = .left
        (oathText as NSString).draw(
            in: CGRect(x: x0, y: 762, width: contentW, height: 32),
            withAttributes: [
                .font: minchoFont(size: 8.9),
                .foregroundColor: NSColor.black,
                .paragraphStyle: oathParagraph
            ]
        )

        // Date & Signature
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Tokyo")!
        let dc = cal.dateComponents([.year, .month, .day], from: info.submissionDate)
        let dateLine = "\(dc.year ?? 2027) 年　　\(dc.month ?? 1) 月　　\(dc.day ?? 1) 日"
        drawText(dateLine, in: CGRect(x: x0 + 36, y: 797, width: 156, height: 15), font: minchoFont(size: 9.5), color: .black, alignment: .left)

        let sigLabel = "局免許者（社団の代表者の署名）"
        drawText(sigLabel, in: CGRect(x: x0 + 206, y: 797, width: 146, height: 15), font: minchoFont(size: 9.0), color: .black, alignment: .left)
        let sigRect = CGRect(x: x0 + 354, y: 795, width: xEnd - (x0 + 354), height: 16)
        drawUnderline(fromX: sigRect.minX, toX: sigRect.maxX, y: 812, in: ctx)
    }

    // MARK: - Paper Log Sheet Page (matches official logsheet.pdf — 50 rows/page)

    private static func drawLogSheetPage(
        logPageIndex: Int,
        totalLogPages: Int,
        report: JARLContestCompiledReport,
        info: JARLContestSubmissionInfo,
        in ctx: CGContext
    ) {
        let tableX: CGFloat = 42.0
        let tableRight: CGFloat = a4PortraitSizePt.width - 28.0
        let tableW = tableRight - tableX // ~525.28 pt
        let isNYP = info.preset.isNYP

        let contestTitle = info.contestName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? info.preset.officialContestName
            : info.contestName

        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = info.useUTC ? TimeZone(secondsFromGMT: 0)! : TimeZone(identifier: "Asia/Tokyo")!
        let yearSource = report.rows.first?.qso.qsoDateTime ?? info.submissionDate
        let yearText = "\(cal.component(.year, from: yearSource))"

        // Header Row 1: LOG SHEET（ログシート） ... Year（年） ___ ， ___ Contest
        drawText(
            "LOG SHEET（ログシート）",
            in: CGRect(x: 28, y: 31, width: 220, height: 18),
            font: gothicFont(size: 12.5, weight: .bold),
            color: .black,
            alignment: .left
        )

        let yearLabelX: CGFloat = 296
        drawText("Year（年）", in: CGRect(x: yearLabelX, y: 34, width: 48, height: 14), font: gothicFont(size: 8.5), color: .black, alignment: .left)
        let yearUnderline = CGRect(x: yearLabelX + 46, y: 33, width: 44, height: 14)
        drawUnderline(fromX: yearUnderline.minX, toX: yearUnderline.maxX, y: 47, in: ctx)
        drawTextCenteredVertically(yearText, in: yearUnderline, font: valueFont(size: 9.2, monospaced: true), alignment: .center)

        drawText("，", in: CGRect(x: yearUnderline.maxX + 2, y: 34, width: 12, height: 14), font: gothicFont(size: 9), color: .black, alignment: .center)

        let contestUnderlineX = yearUnderline.maxX + 14
        let contestSuffixW: CGFloat = 40
        let contestUnderline = CGRect(x: contestUnderlineX, y: 33, width: tableRight - contestSuffixW - contestUnderlineX, height: 14)
        drawUnderline(fromX: contestUnderline.minX, toX: contestUnderline.maxX, y: 47, in: ctx)
        let cFontSize: CGFloat = contestTitle.count > 12 ? 7.6 : 9.0
        drawTextCenteredVertically(contestTitle, in: contestUnderline.insetBy(dx: 2, dy: 0), font: gothicFont(size: cFontSize), alignment: .center)

        drawText("Contest", in: CGRect(x: tableRight - contestSuffixW + 2, y: 34, width: contestSuffixW, height: 14), font: gothicFont(size: 8.5), color: .black, alignment: .left)

        // Header Row 2: Callsign（コールサイン） ____ ... Sheet No.（シートナンバー） ____
        drawText("Callsign（コールサイン）", in: CGRect(x: 28, y: 53, width: 112, height: 14), font: gothicFont(size: 8.5), color: .black, alignment: .left)
        let callUnderline = CGRect(x: 136, y: 52, width: 132, height: 14)
        drawUnderline(fromX: callUnderline.minX, toX: callUnderline.maxX, y: 66, in: ctx)
        drawTextCenteredVertically(info.callsign.uppercased(), in: callUnderline.insetBy(dx: 4, dy: 0), font: valueFont(size: 10.2, monospaced: true, weight: .bold), alignment: .center)

        let sheetLabelX: CGFloat = 366
        drawText("Sheet No.（シートナンバー）", in: CGRect(x: sheetLabelX, y: 53, width: 126, height: 14), font: gothicFont(size: 8.5), color: .black, alignment: .left)
        let sheetUnderline = CGRect(x: sheetLabelX + 124, y: 52, width: tableRight - (sheetLabelX + 124), height: 14)
        drawUnderline(fromX: sheetUnderline.minX, toX: sheetUnderline.maxX, y: 66, in: ctx)
        drawTextCenteredVertically("\(logPageIndex + 1) / \(totalLogPages)", in: sheetUnderline, font: valueFont(size: 9.2, monospaced: true), alignment: .center)

        // Column definitions (10 columns matching official logsheet.pdf)
        let colWeights: [CGFloat] = [
            0.147, // 0: Date / 年・月・日・時刻
            0.067, // 1: UTC / JST
            0.068, // 2: Band / 周波数
            0.068, // 3: Mode / モード
            0.160, // 4: Station Wkd / 交信局
            0.149, // 5: Exchange Sent（送信）
            0.149, // 6: Exchange Received（受信）
            0.068, // 7: Multi / マルチ
            0.056, // 8: Pts / 得点
            0.068  // 9: Rmks / 備考
        ]
        var colX: [CGFloat] = []
        var colW: [CGFloat] = []
        var runningX = tableX
        for (idx, weight) in colWeights.enumerated() {
            let w = (idx == colWeights.count - 1) ? (tableRight - runningX) : (tableW * weight)
            colX.append(runningX)
            colW.append(w)
            runningX += w
        }

        // 2-Row Table Header
        let headerY: CGFloat = 72
        let hdrTopH: CGFloat = 13.5
        let hdrBotH: CGFloat = 13.5
        let hdrTotalH = hdrTopH + hdrBotH // 27 pt

        let topHeaders = ["Date  Time", "UTC", "Band", "Mode", "Station Wkd", "", "", "Multi", "Pts", "Rmks"]
        let botHeaders = ["年・月・日・時刻", "JST", "周波数", "モード", "交 信 局", "Sent（送信）", "Received（受信）", "マルチ", "得点", "備考"]

        for i in 0..<10 {
            if i == 5 {
                // Merged Exchange header spanning cols 5 & 6
                let exW = colW[5] + colW[6]
                let exTopRect = CGRect(x: colX[5], y: headerY, width: exW, height: hdrTopH)
                drawBorderedRect(exTopRect, lineWidth: 0.5, in: ctx)
                drawTextCenteredVertically("Exchange（コンテストナンバー）", in: exTopRect, font: gothicFont(size: 7.4), alignment: .center)
            } else if i != 6 {
                let topRect = CGRect(x: colX[i], y: headerY, width: colW[i], height: hdrTopH)
                drawBorderedRect(topRect, lineWidth: 0.5, in: ctx)
                drawTextCenteredVertically(topHeaders[i], in: topRect, font: gothicFont(size: 7.4), alignment: .center)
            }

            let botRect = CGRect(x: colX[i], y: headerY + hdrTopH, width: colW[i], height: hdrBotH)
            drawBorderedRect(botRect, lineWidth: 0.5, in: ctx)
            drawTextCenteredVertically(botHeaders[i], in: botRect, font: gothicFont(size: i == 6 ? 6.8 : 7.1), alignment: .center)
        }

        // Circle active timezone (UTC or JST) in col 1 header
        let tzRect = info.useUTC
            ? CGRect(x: colX[1] + 4, y: headerY + 1.0, width: colW[1] - 8, height: hdrTopH - 2.0)
            : CGRect(x: colX[1] + 4, y: headerY + hdrTopH + 1.0, width: colW[1] - 8, height: hdrBotH - 2.0)
        ctx.saveGState()
        ctx.setStrokeColor(CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 1))
        ctx.setLineWidth(0.7)
        ctx.strokeEllipse(in: tzRect)
        ctx.restoreGState()

        // 50 Data Rows
        let bodyY = headerY + hdrTotalH // 99 pt
        let rowH: CGFloat = 13.6
        let startIdx = logPageIndex * rowsPerLogPage

        var pageValidQSOs = 0
        var pageMultipliers = 0
        var pagePoints = 0

        for rowOffset in 0..<rowsPerLogPage {
            let ry = bodyY + CGFloat(rowOffset) * rowH
            let dataIdx = startIdx + rowOffset
            let row = dataIdx < report.rows.count ? report.rows[dataIdx] : nil

            if let row, !row.isDuplicate {
                pageValidQSOs += 1
                if row.multiplier != "-" && !row.multiplier.isEmpty {
                    pageMultipliers += 1
                }
                pagePoints += row.points
            }

            // Row number markers every 10 rows in left gutter
            if (rowOffset + 1) % 10 == 0 {
                drawTextCenteredVertically(
                    "\(rowOffset + 1)",
                    in: CGRect(x: 8, y: ry, width: tableX - 13, height: rowH),
                    font: minchoFont(size: 8.2),
                    alignment: .right
                )
            }

            let isDup = row?.isDuplicate == true
            for cIdx in 0..<10 {
                let cellRect = CGRect(x: colX[cIdx], y: ry, width: colW[cIdx], height: rowH)
                if isDup {
                    drawFilledRect(cellRect, fill: NSColor(white: 0.94, alpha: 1), lineWidth: 0.45, in: ctx)
                } else {
                    drawBorderedRect(cellRect, lineWidth: 0.45, in: ctx)
                }

                if let row {
                    let text: String
                    let align: NSTextAlignment
                    let f: NSFont
                    switch cIdx {
                    case 0:
                        text = row.dateText
                        align = .center
                        f = valueFont(size: 7.5, monospaced: true)
                    case 1:
                        text = row.timeText
                        align = .center
                        f = valueFont(size: 7.5, monospaced: true)
                    case 2:
                        text = row.bandLabel
                        align = .center
                        f = valueFont(size: 7.6, monospaced: true)
                    case 3:
                        text = row.modeLabel
                        align = .center
                        f = valueFont(size: 7.4, monospaced: true)
                    case 4:
                        text = row.callsign
                        align = .center
                        f = valueFont(size: 7.8, monospaced: true, weight: .semibold)
                    case 5:
                        text = "\(row.sentRST) \(row.sentNumber)".trimmingCharacters(in: .whitespaces)
                        align = .left
                        f = valueFont(size: 7.4)
                    case 6:
                        text = "\(row.rcvdRST) \(row.rcvdNumber)".trimmingCharacters(in: .whitespaces)
                        align = .left
                        f = valueFont(size: 7.4)
                    case 7:
                        text = isNYP ? "" : (row.multiplier == "-" ? "" : row.multiplier)
                        align = .center
                        f = valueFont(size: 7.2, monospaced: true)
                    case 8:
                        text = isNYP ? "" : "\(row.points)"
                        align = .center
                        f = valueFont(size: 7.4, monospaced: true)
                    default:
                        text = row.remarks
                        align = .left
                        f = valueFont(size: 6.5)
                    }

                    if !text.isEmpty {
                        drawTextCenteredVertically(
                            text,
                            in: cellRect.insetBy(dx: 2.5, dy: 0),
                            font: f,
                            alignment: align,
                            color: isDup ? .darkGray : .black
                        )
                    }
                }
            }
        }

        let bodyBottomY = bodyY + CGFloat(rowsPerLogPage) * rowH // 779 pt

        // Crisp outer frame around header & 50 rows
        drawBorderedRect(CGRect(x: tableX, y: headerY, width: tableW, height: bodyBottomY - headerY), lineWidth: 1.0, in: ctx)

        // Bottom Total（合計）Row
        let totalBoxH: CGFloat = 24
        drawTextCenteredVertically(
            "Total（合計）",
            in: CGRect(x: colX[2], y: bodyBottomY, width: (colX[4] - colX[2]) - 6, height: totalBoxH),
            font: gothicFont(size: 8.5),
            alignment: .right
        )
        let qsoTotalBox = CGRect(x: colX[4], y: bodyBottomY, width: colW[4], height: totalBoxH)
        drawBorderedRect(qsoTotalBox, lineWidth: 0.9, in: ctx)
        if pageValidQSOs > 0 {
            drawTextCenteredVertically("\(pageValidQSOs)", in: qsoTotalBox, font: valueFont(size: 9.5, monospaced: true, weight: .semibold), alignment: .center)
        }

        drawTextCenteredVertically(
            "Total（合計）",
            in: CGRect(x: colX[6], y: bodyBottomY, width: colW[6] - 6, height: totalBoxH),
            font: gothicFont(size: 8.5),
            alignment: .right
        )
        let multTotalBox = CGRect(x: colX[7], y: bodyBottomY, width: colW[7], height: totalBoxH)
        let ptsTotalBox = CGRect(x: colX[8], y: bodyBottomY, width: colW[8], height: totalBoxH)
        drawBorderedRect(multTotalBox, lineWidth: 0.9, in: ctx)
        drawBorderedRect(ptsTotalBox, lineWidth: 0.9, in: ctx)
        if !isNYP {
            if pageMultipliers > 0 {
                drawTextCenteredVertically("\(pageMultipliers)", in: multTotalBox, font: valueFont(size: 9.0, monospaced: true, weight: .semibold), alignment: .center)
            }
            if pagePoints > 0 {
                drawTextCenteredVertically("\(pagePoints)", in: ptsTotalBox, font: valueFont(size: 9.0, monospaced: true, weight: .semibold), alignment: .center)
            }
        }
    }

    // MARK: - Font Helpers

    private static func minchoFont(size: CGFloat, bold: Bool = false) -> NSFont {
        let preferred = bold ? "HiraMinProN-W6" : "HiraMinProN-W3"
        if let f = NSFont(name: preferred, size: size) {
            return f
        }
        return .systemFont(ofSize: size, weight: bold ? .semibold : .regular)
    }

    private static func gothicFont(size: CGFloat, weight: NSFont.Weight = .regular) -> NSFont {
        let preferred = (weight == .bold || weight == .semibold) ? "HiraginoSans-W6" : "HiraginoSans-W3"
        if let f = NSFont(name: preferred, size: size) {
            return f
        }
        return .systemFont(ofSize: size, weight: weight)
    }

    private static func valueFont(size: CGFloat, monospaced: Bool = false, weight: NSFont.Weight = .regular) -> NSFont {
        if monospaced {
            return .monospacedSystemFont(ofSize: size, weight: weight)
        }
        return gothicFont(size: size, weight: weight)
    }

    // MARK: - Drawing Primitives

    private static func stripLeadingPostalMark(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        while s.hasPrefix("〒") {
            s = String(s.dropFirst()).trimmingCharacters(in: .whitespaces)
        }
        return s
    }

    private static func drawLine(from: CGPoint, to: CGPoint, width: CGFloat, in ctx: CGContext) {
        ctx.saveGState()
        ctx.setStrokeColor(CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 1))
        ctx.setLineWidth(width)
        ctx.move(to: from)
        ctx.addLine(to: to)
        ctx.strokePath()
        ctx.restoreGState()
    }

    private static func drawUnderline(fromX: CGFloat, toX: CGFloat, y: CGFloat, width: CGFloat = 0.65, in ctx: CGContext) {
        drawLine(from: CGPoint(x: fromX, y: y), to: CGPoint(x: toX, y: y), width: width, in: ctx)
    }

    private static func drawBorderedRect(_ rect: CGRect, lineWidth: CGFloat = 0.6, in ctx: CGContext) {
        ctx.saveGState()
        ctx.setStrokeColor(CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 1))
        ctx.setLineWidth(lineWidth)
        ctx.stroke(rect)
        ctx.restoreGState()
    }

    private static func drawDashedRect(_ rect: CGRect, lineWidth: CGFloat = 0.7, dash: [CGFloat], in ctx: CGContext) {
        ctx.saveGState()
        ctx.setStrokeColor(CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 1))
        ctx.setLineWidth(lineWidth)
        ctx.setLineDash(phase: 0, lengths: dash)
        ctx.stroke(rect)
        ctx.restoreGState()
    }

    private static func drawFilledRect(_ rect: CGRect, fill: NSColor, lineWidth: CGFloat = 0.5, in ctx: CGContext) {
        ctx.saveGState()
        ctx.setFillColor(fill.cgColor)
        ctx.fill(rect)
        ctx.setStrokeColor(CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 1))
        ctx.setLineWidth(lineWidth)
        ctx.stroke(rect)
        ctx.restoreGState()
    }

    private static func drawCheckbox(label: String, checked: Bool, at origin: CGPoint, in ctx: CGContext) {
        let boxRect = CGRect(x: origin.x, y: origin.y + 1.5, width: 8.5, height: 8.5)
        drawBorderedRect(boxRect, lineWidth: 0.7, in: ctx)
        if checked {
            ctx.saveGState()
            ctx.setStrokeColor(CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 1))
            ctx.setLineWidth(1.1)
            ctx.setLineCap(.round)
            ctx.setLineJoin(.round)
            ctx.move(to: CGPoint(x: boxRect.minX + 1.7, y: boxRect.midY + 0.3))
            ctx.addLine(to: CGPoint(x: boxRect.minX + 3.5, y: boxRect.maxY - 1.8))
            ctx.addLine(to: CGPoint(x: boxRect.maxX - 1.5, y: boxRect.minY + 1.8))
            ctx.strokePath()
            ctx.restoreGState()
        }
        drawText(
            label,
            in: CGRect(x: origin.x + 11.5, y: origin.y, width: 46, height: 12),
            font: minchoFont(size: 8.5),
            color: .black,
            alignment: .left
        )
    }

    private static func drawText(
        _ text: String,
        in rect: CGRect,
        font: NSFont,
        color: NSColor,
        alignment: NSTextAlignment
    ) {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = alignment
        paragraph.lineBreakMode = .byTruncatingTail
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: color,
            .paragraphStyle: paragraph
        ]
        (text as NSString).draw(in: rect, withAttributes: attrs)
    }

    private static func drawTextCenteredVertically(
        _ text: String,
        in rect: CGRect,
        font: NSFont,
        alignment: NSTextAlignment,
        color: NSColor = .black
    ) {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = alignment
        paragraph.lineBreakMode = .byTruncatingTail
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: color,
            .paragraphStyle: paragraph
        ]
        let ns = text as NSString
        let measured = ns.boundingRect(
            with: CGSize(width: max(1, rect.width), height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: attrs
        )
        let drawH = min(rect.height, ceil(measured.height))
        let drawY = rect.minY + (rect.height - drawH) / 2.0
        ns.draw(in: CGRect(x: rect.minX, y: drawY, width: rect.width, height: drawH), withAttributes: attrs)
    }

    private static func drawWrappedLines(
        _ text: String,
        lineRects: [CGRect],
        font: NSFont,
        color: NSColor
    ) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !lineRects.isEmpty else { return }

        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: color
        ]

        var lineIdx = 0
        let paragraphs = trimmed.components(separatedBy: .newlines)

        for (pIdx, para) in paragraphs.enumerated() {
            if lineIdx >= lineRects.count { break }
            var remaining = Array(para)
            if remaining.isEmpty {
                if pIdx < paragraphs.count - 1 { lineIdx += 1 }
                continue
            }

            while !remaining.isEmpty && lineIdx < lineRects.count {
                let rect = lineRects[lineIdx]
                let isLastLine = (lineIdx == lineRects.count - 1)
                let maxW = max(1, rect.width - 2)

                var fitCount = 0
                var current = ""
                for ch in remaining {
                    let candidate = current + String(ch)
                    let width = (candidate as NSString).size(withAttributes: attrs).width
                    if width <= maxW || fitCount == 0 {
                        current = candidate
                        fitCount += 1
                    } else {
                        break
                    }
                }

                if isLastLine && fitCount < remaining.count && current.count > 1 {
                    // Truncate cleanly with ellipsis on the final ruled line
                    var truncated = current
                    while truncated.count > 1 && ((truncated + "…") as NSString).size(withAttributes: attrs).width > maxW {
                        truncated.removeLast()
                    }
                    drawTextCenteredVertically(truncated + "…", in: rect.insetBy(dx: 1, dy: 0), font: font, alignment: .left, color: color)
                    remaining.removeAll()
                } else {
                    drawTextCenteredVertically(current, in: rect.insetBy(dx: 1, dy: 0), font: font, alignment: .left, color: color)
                    remaining.removeFirst(fitCount)
                }
                lineIdx += 1
            }
        }
    }
}
#endif
