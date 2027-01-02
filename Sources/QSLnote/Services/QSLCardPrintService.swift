import Foundation
import AppKit
import UniformTypeIdentifiers
import QSLnoteCore

public final class QSLPrintableView: NSView {
    private let pages: [QSLCardPrintPage]
    private let template: QSLCardTemplate
    private let station: StationProfile
    private let layoutMode: QSLPrintLayoutMode
    private let sheetSize: CGSize
    private let totalSheets: Int
    private let backgroundImage: CGImage?

    public override var isFlipped: Bool { true }

    public init(
        pages: [QSLCardPrintPage],
        template: QSLCardTemplate,
        station: StationProfile,
        layoutMode: QSLPrintLayoutMode
    ) {
        self.pages = pages
        self.template = template
        self.station = station
        self.layoutMode = layoutMode
        self.sheetSize = QSLCardRenderer.paperSizePt(template: template, layoutMode: layoutMode)
        self.totalSheets = max(1, QSLCardRenderer.sheetCount(cardCount: pages.count, layoutMode: layoutMode))
        self.backgroundImage = QSLCardRenderer.loadBackgroundImage(filename: template.backgroundImageFilename)

        super.init(frame: CGRect(x: 0, y: 0, width: sheetSize.width, height: sheetSize.height * CGFloat(totalSheets)))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override func knowsPageRange(_ range: NSRangePointer) -> Bool {
        range.pointee = NSRange(location: 1, length: totalSheets)
        return true
    }

    public override func rectForPage(_ page: Int) -> NSRect {
        let index = max(0, page - 1)
        return NSRect(x: 0, y: CGFloat(index) * sheetSize.height, width: sheetSize.width, height: sheetSize.height)
    }

    public override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        for sheetIdx in 0..<totalSheets {
            let pageRect = rectForPage(sheetIdx + 1)
            guard dirtyRect.intersects(pageRect) else { continue }
            ctx.saveGState()
            ctx.translateBy(x: pageRect.origin.x, y: pageRect.origin.y)
            QSLCardRenderer.renderSheet(
                sheetIndex: sheetIdx,
                pages: pages,
                template: template,
                station: station,
                layoutMode: layoutMode,
                in: ctx,
                backgroundImage: backgroundImage
            )
            ctx.restoreGState()
        }
    }
}

@MainActor
public enum QSLCardPrintService {
    @discardableResult
    public static func printCards(
        pages: [QSLCardPrintPage],
        template: QSLCardTemplate,
        station: StationProfile,
        layoutMode: QSLPrintLayoutMode
    ) -> Bool {
        guard !pages.isEmpty else { return false }

        let paperSize = QSLCardRenderer.paperSizePt(template: template, layoutMode: layoutMode)
        let printInfo = NSPrintInfo.shared.copy() as! NSPrintInfo
        printInfo.paperSize = paperSize
        printInfo.orientation = paperSize.width > paperSize.height ? .landscape : .portrait
        printInfo.topMargin = 0
        printInfo.bottomMargin = 0
        printInfo.leftMargin = 0
        printInfo.rightMargin = 0
        printInfo.horizontalPagination = .fit
        printInfo.verticalPagination = .clip
        printInfo.isHorizontallyCentered = true
        printInfo.isVerticallyCentered = true

        let printableView = QSLPrintableView(
            pages: pages,
            template: template,
            station: station,
            layoutMode: layoutMode
        )

        let operation = NSPrintOperation(view: printableView, printInfo: printInfo)
        operation.showsPrintPanel = true
        operation.showsProgressPanel = true
        operation.printPanel.options.insert([.showsPaperSize, .showsOrientation, .showsScaling, .showsPreview])
        operation.jobTitle = "QSL Cards (\(pages.count)枚)"
        return operation.run()
    }

    public static func exportPDF(
        pages: [QSLCardPrintPage],
        template: QSLCardTemplate,
        station: StationProfile,
        layoutMode: QSLPrintLayoutMode
    ) -> URL? {
        guard !pages.isEmpty else { return nil }
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "QSL_Cards_\(pages.count).pdf"
        panel.allowedContentTypes = [.pdf]
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let url = panel.url else {
            return nil
        }

        let pdfData = QSLCardRenderer.renderPDFData(
            pages: pages,
            template: template,
            station: station,
            layoutMode: layoutMode
        )
        do {
            try pdfData.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }

    public static func exportSinglePNG(
        page: QSLCardPrintPage,
        template: QSLCardTemplate,
        station: StationProfile,
        dpi: CGFloat = 300
    ) -> URL? {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = QSLCardRenderer.pngFilename(
            for: page,
            index: nil,
            timezone: station.displayTimezone
        )
        panel.allowedContentTypes = [.png]
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let url = panel.url else {
            return nil
        }

        let bgImg = QSLCardRenderer.loadBackgroundImage(filename: template.backgroundImageFilename)
        guard let pngData = QSLCardRenderer.renderPNGData(
            template: template,
            qsos: page.qsos,
            station: station,
            dpi: dpi,
            backgroundImage: bgImg,
            includeCropMarks: false
        ) else {
            return nil
        }

        do {
            try pngData.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }

    public static func exportBatchPNGs(
        pages: [QSLCardPrintPage],
        template: QSLCardTemplate,
        station: StationProfile,
        dpi: CGFloat = 300
    ) -> (directory: URL, count: Int)? {
        guard !pages.isEmpty else { return nil }
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.prompt = "PNGを書き出す"
        panel.message = "キュー内のQSLカード (\(pages.count)枚) をPNG画像として保存するフォルダを選択してください"
        guard panel.runModal() == .OK, let dirURL = panel.url else {
            return nil
        }

        let bgImg = QSLCardRenderer.loadBackgroundImage(filename: template.backgroundImageFilename)
        var writtenCount = 0
        for (idx, page) in pages.enumerated() {
            guard let pngData = QSLCardRenderer.renderPNGData(
                template: template,
                qsos: page.qsos,
                station: station,
                dpi: dpi,
                backgroundImage: bgImg,
                includeCropMarks: false
            ) else {
                continue
            }
            let filename = QSLCardRenderer.pngFilename(
                for: page,
                index: idx + 1,
                timezone: station.displayTimezone
            )
            let fileURL = dirURL.appendingPathComponent(filename)
            do {
                try pngData.write(to: fileURL, options: .atomic)
                writtenCount += 1
            } catch {
                continue
            }
        }
        return writtenCount > 0 ? (dirURL, writtenCount) : nil
    }
}
