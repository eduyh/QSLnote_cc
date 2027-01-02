import Foundation
import AppKit
import UniformTypeIdentifiers
import QSLnoteCore

public final class JARLPrintableDocumentView: NSView {
    private let report: JARLContestCompiledReport
    private let info: JARLContestSubmissionInfo
    private let kind: JARLDocumentKind
    private let pageSize: CGSize
    private let totalPages: Int

    public override var isFlipped: Bool { true }

    public init(report: JARLContestCompiledReport, info: JARLContestSubmissionInfo, kind: JARLDocumentKind) {
        self.report = report
        self.info = info
        self.kind = kind
        self.pageSize = JARLContestDocumentRenderer.a4PortraitSizePt
        self.totalPages = max(1, JARLContestDocumentRenderer.pageCount(report: report, kind: kind))
        super.init(frame: CGRect(x: 0, y: 0, width: pageSize.width, height: pageSize.height * CGFloat(totalPages)))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override func knowsPageRange(_ range: NSRangePointer) -> Bool {
        range.pointee = NSRange(location: 1, length: totalPages)
        return true
    }

    public override func rectForPage(_ page: Int) -> NSRect {
        let idx = max(0, page - 1)
        return NSRect(x: 0, y: CGFloat(idx) * pageSize.height, width: pageSize.width, height: pageSize.height)
    }

    public override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        for idx in 0..<totalPages {
            let pageRect = rectForPage(idx + 1)
            guard dirtyRect.intersects(pageRect) else { continue }
            ctx.saveGState()
            ctx.translateBy(x: pageRect.origin.x, y: pageRect.origin.y)
            JARLContestDocumentRenderer.renderPage(pageIndex: idx, report: report, info: info, kind: kind, in: ctx)
            ctx.restoreGState()
        }
    }
}

@MainActor
public enum JARLContestPrintService {
    public static func exportElectronicLog(text: String, defaultFilename: String) -> URL? {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = defaultFilename
        panel.allowedContentTypes = [.plainText]
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let url = panel.url else { return nil }
        do {
            try text.write(to: url, atomically: true, encoding: .utf8)
            return url
        } catch {
            return nil
        }
    }

    public static func exportPDF(
        report: JARLContestCompiledReport,
        info: JARLContestSubmissionInfo,
        kind: JARLDocumentKind,
        defaultFilename: String
    ) -> URL? {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = defaultFilename
        panel.allowedContentTypes = [.pdf]
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let url = panel.url else { return nil }
        let pdfData = JARLContestDocumentRenderer.renderPDFData(report: report, info: info, kind: kind)
        do {
            try pdfData.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }

    @discardableResult
    public static func printDocument(
        report: JARLContestCompiledReport,
        info: JARLContestSubmissionInfo,
        kind: JARLDocumentKind,
        jobTitle: String
    ) -> Bool {
        let paperSize = JARLContestDocumentRenderer.a4PortraitSizePt
        let printInfo = NSPrintInfo.shared.copy() as! NSPrintInfo
        printInfo.paperSize = paperSize
        printInfo.orientation = .portrait
        printInfo.topMargin = 0
        printInfo.bottomMargin = 0
        printInfo.leftMargin = 0
        printInfo.rightMargin = 0
        printInfo.horizontalPagination = .fit
        printInfo.verticalPagination = .clip
        printInfo.isHorizontallyCentered = true
        printInfo.isVerticallyCentered = true

        let printableView = JARLPrintableDocumentView(report: report, info: info, kind: kind)
        let op = NSPrintOperation(view: printableView, printInfo: printInfo)
        op.showsPrintPanel = true
        op.showsProgressPanel = true
        op.jobTitle = jobTitle
        return op.run()
    }
}
