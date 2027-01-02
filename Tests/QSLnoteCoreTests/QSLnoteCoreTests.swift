import Foundation
import CoreGraphics
import PDFKit
import AppKit
import SQLite3
import Testing
@testable import QSLnoteCore

@Suite("QSLnoteCore Tests", .serialized)
struct QSLnoteCoreTests {

    @Test("Frequency to band detection and mode defaults")
    func radioHelpers() {
        #expect(RadioHelpers.band(forFrequencyMHz: 7.125) == "40m")
        #expect(RadioHelpers.band(forFrequencyMHz: 14.074) == "20m")
        #expect(RadioHelpers.band(forFrequencyMHz: 50.313) == "6m")
        #expect(RadioHelpers.band(forFrequencyMHz: 145.0) == "2m")
        #expect(RadioHelpers.band(forFrequencyMHz: 433.0) == "70cm")
        #expect(RadioHelpers.defaultRST(forMode: "SSB") == "59")
        #expect(RadioHelpers.defaultRST(forMode: "CW") == "599")
        #expect(RadioHelpers.defaultRST(forMode: "FT8") == "-10")
        #expect(RadioHelpers.baseCallsign("JA1*YZ/1") == "JA1*YZ")
        #expect(RadioHelpers.baseCallsign("J1/K6*BC/P") == "K6*BC")
    }

    @Test("ADIF export and parse round-trip with Japanese UTF-8, FT4 submode, and unknown tags")
    func adifRoundTripUTF8() {
        let qsoDate = RadioHelpers.parseADIFDateUTC("20261115", timeStr: "053015")!
        let sentDate = RadioHelpers.parseADIFDateUTC("20261116")!
        let original = QSORecord(
            callsign: "JH1*BC",
            qsoDateTime: qsoDate,
            frequencyMHz: 18.104,
            band: "17m",
            mode: "FT4",
            submode: "FT4",
            rstSent: "+03",
            rstRcvd: "-05",
            txPowerWatts: 50,
            operatorName: "太郎",
            qth: "東京都世田谷区",
            gridSquare: "PM95tq",
            jccJcg: "JCC 100112",
            remarks: "移動運用テスト FB QSO!",
            sourceApp: "iPhone PoLo",
            paperQslSent: true,
            paperQslSentDate: sentDate,
            paperQslRcvd: false,
            paperQslMethod: .bureau,
            eqslSent: true,
            eqslSentDate: sentDate,
            lotwRcvd: true,
            lotwRcvdDate: sentDate,
            extraAdifFields: ["SOTA_REF": "JA/TK-001", "MY_SOTA_REF": "JA/KN-005", "APP_CUSTOM_FOO": "BAR123"]
        )

        let adif = ADIFExporter.export(qsos: [original], profile: .standardFull)
        #expect(adif.contains("<MODE:4>MFSK"))
        #expect(adif.contains("<SUBMODE:3>FT4"))
        #expect(adif.contains("<SOTA_REF:9>JA/TK-001"))
        #expect(adif.contains("<APP_CUSTOM_FOO:6>BAR123"))

        let parsed = ADIFParser.parse(string: adif)
        #expect(parsed.records.count == 1)
        let rec = parsed.records[0]
        #expect(rec.callsign == "JH1*BC")
        #expect(rec.band == "17m")
        #expect(rec.mode == "MFSK")
        #expect(rec.submode == "FT4")
        #expect(rec.canonicalMode == "FT4")
        #expect(rec.operatorName == "太郎")
        #expect(rec.qth == "東京都世田谷区")
        #expect(rec.jccJcg == "JCC 100112")
        #expect(rec.remarks == "移動運用テスト FB QSO!")
        #expect(rec.paperQslSent == true)
        #expect(rec.paperQslRcvd == false)
        #expect(rec.eqslSent == true)
        #expect(rec.lotwRcvd == true)
        #expect(rec.sotaRef == "JA/TK-001")
        #expect(rec.mySotaRef == "JA/KN-005")
        #expect(rec.extraAdifFields["APP_CUSTOM_FOO"] == "BAR123")
    }

    @Test("ADIF parser supports Shift-JIS fallback and frequency-based band inference")
    func adifShiftJISAndBandInference() {
        let raw = "<CALL:6>JA2*YZ <QSO_DATE:8>20261201 <TIME_ON:4>1234 <FREQ:5>7.150 <MODE:3>LSB <QTH:8>名古屋市 <EOR>\n"
        // Build with exact byte count for Shift-JIS (4 kanji * 2 bytes = 8 bytes)
        let data = raw.data(using: .shiftJIS)!
        let parsed = ADIFParser.parse(data: data)
        #expect(parsed.encodingUsed == "Shift-JIS")
        #expect(parsed.records.count == 1)
        #expect(parsed.records[0].band == "40m")
        #expect(parsed.records[0].qth == "名古屋市")
        #expect(parsed.records[0].canonicalMode == "SSB")
    }

    @Test("iPhone log import merger detects duplicates within tolerance and fills blanks monotonically")
    func importMerger() {
        let baseTime = RadioHelpers.parseADIFDateUTC("20261201", timeStr: "020000")!
        let existing = [
            QSORecord(
                callsign: "JA1TEST",
                qsoDateTime: baseTime,
                frequencyMHz: 7.100,
                band: "40m",
                mode: "SSB",
                rstSent: "59",
                rstRcvd: "59",
                operatorName: "",
                qth: "",
                paperQslSent: false,
                eqslSent: true
            )
        ]

        let incoming = [
            // Duplicate shifted by +4 minutes, adds name, QTH, and promotes paperQslRcvd
            QSORecord(
                callsign: "JA1TEST",
                qsoDateTime: baseTime.addingTimeInterval(4 * 60),
                band: "40m",
                mode: "LSB",
                operatorName: "Hanako",
                qth: "横浜市",
                paperQslSent: false,
                paperQslRcvd: true,
                eqslSent: false // must NOT downgrade existing true -> false!
            ),
            // New QSO
            QSORecord(
                callsign: "JF3*EW",
                qsoDateTime: baseTime.addingTimeInterval(3600),
                band: "20m",
                mode: "FT8"
            )
        ]

        let plan = QSOImportMerger.analyze(
            existing: existing,
            incoming: incoming,
            options: MergeOptions(timeToleranceMinutes: 10, duplicatePolicy: .fillBlanks)
        )
        #expect(plan.newRecords.count == 1)
        #expect(plan.newRecords[0].callsign == "JF3*EW")
        #expect(plan.enrichedPairs.count == 1)
        let merged = plan.enrichedPairs[0].merged
        #expect(merged.id == existing[0].id)
        #expect(merged.operatorName == "Hanako")
        #expect(merged.qth == "横浜市")
        #expect(merged.paperQslRcvd == true)
        #expect(merged.eqslSent == true) // preserved!

        // Test skip policy
        let skipPlan = QSOImportMerger.analyze(
            existing: existing,
            incoming: incoming,
            options: MergeOptions(timeToleranceMinutes: 10, duplicatePolicy: .skip)
        )
        let skipApplied = QSOImportMerger.apply(plan: skipPlan, policy: .skip)
        #expect(skipApplied.count == 1)
        #expect(skipApplied[0].callsign == "JF3*EW")
    }

    @Test("Electronic QSL issuance export and incoming confirmation matching")
    func electronicQSLFlow() {
        let t1 = RadioHelpers.parseADIFDateUTC("20261120", timeStr: "090000")!
        let t2 = RadioHelpers.parseADIFDateUTC("20261121", timeStr: "100000")!
        let q1 = QSORecord(callsign: "JR1*AA", qsoDateTime: t1, band: "40m", mode: "FT8", eqslSent: false, eqslRcvd: false)
        let q2 = QSORecord(callsign: "JA8*BB", qsoDateTime: t2, band: "20m", mode: "CW", eqslSent: true, eqslRcvd: true)

        let unissued = ElectronicQSLService.unissuedQSOs(from: [q1, q2], service: .eqsl)
        #expect(unissued.count == 1)
        #expect(unissued[0].callsign == "JR1*AA")

        let bundle = ElectronicQSLService.prepareIssuanceExport(qsos: unissued, service: .eqsl, station: StationProfile(myCallsign: "JA1*YZ"))
        #expect(bundle.updatedQSOs[0].eqslSent == true)
        #expect(bundle.adifContent.contains("JR1*AA"))

        let incomingADIF = """
        <EOH>
        <CALL:6>JR1*AA <QSO_DATE:8>20261120 <TIME_ON:6>090500 <BAND:3>40m <MODE:3>FT8 <EQSL_QSL_RCVD:1>Y <EQSL_QSLRDATE:8>20261122 <EOR>
        <CALL:6>JA8*BB <QSO_DATE:8>20261121 <TIME_ON:6>100000 <BAND:3>20m <MODE:2>CW <EQSL_QSL_RCVD:1>Y <EOR>
        <CALL:6>UNKNOWN <QSO_DATE:8>20261122 <TIME_ON:6>010000 <BAND:3>15m <MODE:3>SSB <EOR>
        """
        let analysis = ElectronicQSLService.analyzeIncomingConfirmation(
            existing: bundle.updatedQSOs + [q2],
            incomingADIF: incomingADIF,
            service: .eqsl,
            timeToleranceMinutes: 15
        )
        #expect(analysis.newlyConfirmed.count == 1)
        #expect(analysis.newlyConfirmed[0].existing.callsign == "JR1*AA")
        #expect(analysis.alreadyConfirmed.count == 1)
        #expect(analysis.unmatchedIncoming.count == 1)

        let confirmed = ElectronicQSLService.applyConfirmations(matches: analysis.newlyConfirmed, service: .eqsl)
        #expect(confirmed[0].eqslRcvd == true)
    }

    @Test("SQLite CRUD, templates initialization, and station profile persistence")
    func sqlitePersistence() throws {
        let db = try SQLiteDatabase(path: ":memory:")
        let builtIns = try db.fetchTemplates()
        #expect(builtIns.count == 3)

        var profile = StationProfile(myCallsign: "JS1TEST", myQth: "渋谷区")
        try db.saveStationProfile(profile)
        let loadedProfile = try db.loadStationProfile()
        #expect(loadedProfile.myCallsign == "JS1TEST")
        #expect(loadedProfile.myQth == "渋谷区")

        var q = QSORecord(callsign: "JK1*QL", band: "40m", mode: "SSB", qth: "新宿区")
        try db.upsertQSO(q)
        #expect(try db.fetchAllQSOs().count == 1)

        q.paperQslSent = true
        q.paperQslSentDate = Date()
        try db.upsertQSO(q)
        let after = try db.fetchAllQSOs()
        #expect(after.count == 1)
        #expect(after[0].paperQslSent == true)

        try db.deleteQSOs(ids: [q.id])
        #expect(try db.fetchAllQSOs().isEmpty)
        profile.myCallsign = "UPDATED"
    }

    @Test("QSLCardRenderer generates exact physical-dimension PDFs for postcard, JARL, and A4 4-up")
    func qslCardPDFDimensions() {
        let station = StationProfile(myCallsign: "JA1*YZ", myQth: "東京都渋谷区", myJccJcg: "JCC 100113", myGridSquare: "PM95tq")
        let qsos = SampleData.sampleQSOs(station: station)
        for sample in qsos {
            let chars = Array(sample.callsign)
            #expect(chars.count >= 4 && chars[3] == "*")
        }
        let pages = QSLCardPrintPage.buildPages(from: qsos, groupByCallsign: false)
        let ptPerMm = 72.0 / 25.4

        // 1. JARL 90 x 140 mm landscape
        let jarlPDF = QSLCardRenderer.renderPDFData(pages: pages, template: .jarlStandard, station: station, layoutMode: .singleCard)
        let jarlDoc = PDFDocument(data: jarlPDF)!
        #expect(jarlDoc.pageCount == pages.count)
        let jarlBox = jarlDoc.page(at: 0)!.bounds(for: .mediaBox)
        #expect(abs(jarlBox.width - 140.0 * ptPerMm) < 0.5)
        #expect(abs(jarlBox.height - 90.0 * ptPerMm) < 0.5)

        // 2. Postcard 100 x 148 mm landscape
        let postPDF = QSLCardRenderer.renderPDFData(pages: pages, template: .postcardPhoto, station: station, layoutMode: .singleCard)
        let postDoc = PDFDocument(data: postPDF)!
        #expect(postDoc.pageCount == pages.count)
        let postBox = postDoc.page(at: 0)!.bounds(for: .mediaBox)
        #expect(abs(postBox.width - 148.0 * ptPerMm) < 0.5)
        #expect(abs(postBox.height - 100.0 * ptPerMm) < 0.5)

        // 3. A4 4-up (4 QSOs fit on 1 A4 sheet)
        let a4PDF = QSLCardRenderer.renderPDFData(pages: pages, template: .jarlStandard, station: station, layoutMode: .a4FourUp)
        let a4Doc = PDFDocument(data: a4PDF)!
        #expect(a4Doc.pageCount == 1)
        let a4Box = a4Doc.page(at: 0)!.bounds(for: .mediaBox)
        #expect(abs(a4Box.width - 210.0 * ptPerMm) < 0.5)
        #expect(abs(a4Box.height - 297.0 * ptPerMm) < 0.5)
    }

    @Test("QSLCardRenderer preview image exports properly and background image is not vertically inverted")
    func qslCardImageOrientation() throws {
        // Create a synthetic asymmetric background image: top half solid RED, bottom half solid BLUE
        let w = 200, h = 100
        let cs = CGColorSpace(name: CGColorSpace.sRGB)!
        let bgCtx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        // Standard unflipped CGContext: y=0 is bottom, y=h is top
        bgCtx.setFillColor(CGColor(srgbRed: 0, green: 0, blue: 1, alpha: 1)) // BLUE at bottom
        bgCtx.fill(CGRect(x: 0, y: 0, width: w, height: h / 2))
        bgCtx.setFillColor(CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1)) // RED at top
        bgCtx.fill(CGRect(x: 0, y: h / 2, width: w, height: h / 2))
        let bgImage = bgCtx.makeImage()!

        let blankTpl = QSLCardTemplate(name: "OrientTest", cardSize: .jarl, orientation: .landscape, elements: [])
        let rendered = QSLCardRenderer.renderPreviewImage(template: blankTpl, qsos: [], station: StationProfile(), dpi: 72, backgroundImage: bgImage)!

        // Sample top pixel & bottom pixel via bitmap rep
        let rep = NSBitmapImageRep(cgImage: rendered)
        let topColor = rep.colorAt(x: rep.pixelsWide / 2, y: 5)!.usingColorSpace(.sRGB)!
        let botColor = rep.colorAt(x: rep.pixelsWide / 2, y: rep.pixelsHigh - 5)!.usingColorSpace(.sRGB)!

        // Top must be RED, bottom must be BLUE
        #expect(topColor.redComponent > 0.8 && topColor.blueComponent < 0.2)
        #expect(botColor.blueComponent > 0.8 && botColor.redComponent < 0.2)
    }

    @Test("Render built-in templates to PNGs for visual verification")
    func renderSampleTemplatePNGs() throws {
        let station = StationProfile(
            myCallsign: "JA1*YZ",
            operatorName: "Taro",
            myQth: "東京都渋谷区",
            myJccJcg: "JCC 100113",
            myGridSquare: "PM95tq",
            defaultRig: "IC-7300",
            defaultAntenna: "7MHz DP",
            defaultPowerWatts: 50,
            defaultQslMessage: "TNX FB QSO! VY 73 DE JA1*YZ"
        )
        let qsos = SampleData.sampleQSOs(station: station)
        let outDir: URL
        if let envDir = ProcessInfo.processInfo.environment["QSLNOTE_TEST_PNG_DIR"], !envDir.isEmpty {
            outDir = URL(fileURLWithPath: envDir, isDirectory: true)
        } else {
            outDir = FileManager.default.temporaryDirectory.appendingPathComponent("QSLnoteTestPNGs", isDirectory: true)
        }
        try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

        // Synthetic landscape gradient background for postcard photo card
        let bw = 600, bh = 400
        let cs = CGColorSpace(name: CGColorSpace.sRGB)!
        let bgCtx = CGContext(data: nil, width: bw, height: bh, bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        let grad = CGGradient(
            colorsSpace: cs,
            colors: [
                CGColor(srgbRed: 0.96, green: 0.62, blue: 0.22, alpha: 1),
                CGColor(srgbRed: 0.12, green: 0.38, blue: 0.72, alpha: 1)
            ] as CFArray,
            locations: [0, 1]
        )!
        bgCtx.drawLinearGradient(grad, start: CGPoint(x: 0, y: 0), end: CGPoint(x: 0, y: CGFloat(bh)), options: [])
        let photoImg = bgCtx.makeImage()!

        var jarlPortrait = QSLCardTemplate.jarlStandard
        jarlPortrait.applyOrientation(.portrait)
        var photoPortrait = QSLCardTemplate.postcardPhoto
        photoPortrait.applyOrientation(.portrait)
        var dataPortrait = QSLCardTemplate.postcardDataOnly
        dataPortrait.applyOrientation(.portrait)

        // High-contrast multi-tone synthetic photo (bright sky + dark mountain + bright horizon) for readability preset verification
        let pCtx = CGContext(data: nil, width: bw, height: bh, bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        let skyGrad = CGGradient(
            colorsSpace: cs,
            colors: [
                CGColor(srgbRed: 0.98, green: 0.92, blue: 0.78, alpha: 1),
                CGColor(srgbRed: 0.14, green: 0.42, blue: 0.82, alpha: 1)
            ] as CFArray,
            locations: [0, 1]
        )!
        pCtx.drawLinearGradient(skyGrad, start: CGPoint(x: 0, y: 0), end: CGPoint(x: 0, y: CGFloat(bh)), options: [])
        pCtx.setFillColor(CGColor(srgbRed: 0.12, green: 0.18, blue: 0.24, alpha: 1))
        pCtx.beginPath()
        pCtx.move(to: CGPoint(x: 0, y: 0))
        pCtx.addLine(to: CGPoint(x: 0, y: 210))
        pCtx.addLine(to: CGPoint(x: 180, y: 310))
        pCtx.addLine(to: CGPoint(x: 340, y: 170))
        pCtx.addLine(to: CGPoint(x: 490, y: 290))
        pCtx.addLine(to: CGPoint(x: bw, y: 190))
        pCtx.addLine(to: CGPoint(x: bw, y: 0))
        pCtx.closePath()
        pCtx.fillPath()
        pCtx.setFillColor(CGColor(srgbRed: 0.95, green: 0.97, blue: 1.0, alpha: 0.9))
        pCtx.fill(CGRect(x: 0, y: 110, width: bw, height: 32))
        let contrastPhoto = pCtx.makeImage()!

        var presetDataWhite = QSLCardTemplate.postcardPhoto
        presetDataWhite.applyPhotoReadabilityPreset(.dataBoxesWhite)
        var presetWhiteOutline = QSLCardTemplate.postcardPhoto
        presetWhiteOutline.applyPhotoReadabilityPreset(.whiteOutlineText)
        var presetWhiteFrame = QSLCardTemplate.postcardPhoto
        presetWhiteFrame.applyPhotoReadabilityPreset(.whiteFrameCard)

        let targets: [(String, QSLCardTemplate, [QSORecord], CGImage?)] = [
            ("jarl_standard.png", .jarlStandard, Array(qsos.prefix(2)), nil),
            ("postcard_photo.png", .postcardPhoto, Array(qsos.prefix(1)), photoImg),
            ("postcard_data_only.png", .postcardDataOnly, Array(qsos.prefix(3)), nil),
            ("jarl_standard_portrait.png", jarlPortrait, Array(qsos.prefix(2)), nil),
            ("postcard_photo_portrait.png", photoPortrait, Array(qsos.prefix(1)), photoImg),
            ("postcard_data_only_portrait.png", dataPortrait, Array(qsos.prefix(3)), nil),
            ("photo_preset_data_white.png", presetDataWhite, Array(qsos.prefix(1)), contrastPhoto),
            ("photo_preset_white_outline.png", presetWhiteOutline, Array(qsos.prefix(1)), contrastPhoto),
            ("photo_preset_white_frame.png", presetWhiteFrame, Array(qsos.prefix(1)), contrastPhoto)
        ]

        for (filename, tpl, sample, bg) in targets {
            let img = QSLCardRenderer.renderPreviewImage(template: tpl, qsos: sample, station: station, dpi: 200, backgroundImage: bg)
            #expect(img != nil)
            if let img {
                let rep = NSBitmapImageRep(cgImage: img)
                let png = rep.representation(using: .png, properties: [:])
                #expect(png != nil)
                try png?.write(to: outDir.appendingPathComponent(filename))
            }
        }
    }

    @Test("POTA, SOTA, QSLMSG, MY_CNTY, RIG separation, and contest ID round-trip via ADIF")
    func extendedFieldsADIFRoundTrip() {
        let qsoDate = RadioHelpers.parseADIFDateUTC("20261230", timeStr: "001500")!
        let original = QSORecord(
            callsign: "JJ1POTA",
            qsoDateTime: qsoDate,
            frequencyMHz: 7.032,
            band: "40m",
            mode: "CW",
            rstSent: "599",
            rstRcvd: "579",
            myRig: "IC-705",
            myAntenna: "EFHW",
            myQth: "山梨県富士吉田市",
            myJccJcg: "JCC 1702",
            myGridSquare: "PM95jl",
            myCallsign: "JA1*YZ/1",
            myPotaRef: "JP-0012",
            theirPotaRef: "JP-1234",
            theirRig: "KX2",
            sotaRef: "JA/YN-001",
            mySotaRef: "JA/YN-002",
            contestId: "ALL JA",
            qslMessage: "TNX P2P QSO! 73"
        )

        let adif = ADIFExporter.export(qsos: [original], profile: .standardFull)
        #expect(adif.contains("<POTA_REF:7>JP-1234"))
        #expect(adif.contains("<MY_POTA_REF:7>JP-0012"))
        #expect(adif.contains("<QSLMSG:15>TNX P2P QSO! 73"))
        #expect(adif.contains("<RIG:3>KX2"))
        #expect(adif.contains("<MY_RIG:6>IC-705"))
        #expect(adif.contains("<CONTEST_ID:6>ALL JA"))

        let parsed = ADIFParser.parse(string: adif)
        #expect(parsed.records.count == 1)
        let r = parsed.records[0]
        #expect(r.theirPotaRef == "JP-1234")
        #expect(r.myPotaRef == "JP-0012")
        #expect(r.theirRig == "KX2")
        #expect(r.myRig == "IC-705")
        #expect(r.myJccJcg == "JCC 1702")
        #expect(r.sotaRef == "JA/YN-001")
        #expect(r.mySotaRef == "JA/YN-002")
        #expect(r.contestId == "ALL JA")
        #expect(r.qslMessage == "TNX P2P QSO! 73")
    }

    @Test("Backward-compatible decoding for legacy QSORecord and StationProfile JSON")
    func backwardCompatibleDecoding() throws {
        let legacyQSOJSON = """
        {
          "id": "22222222-2222-4222-8222-222222222222",
          "callsign": "JA1*LD",
          "qsoDateTime": "2026-12-01T00:00:00Z",
          "band": "40m",
          "mode": "SSB"
        }
        """.data(using: .utf8)!
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decodedQSO = try decoder.decode(QSORecord.self, from: legacyQSOJSON)
        #expect(decodedQSO.callsign == "JA1*LD")
        #expect(decodedQSO.myPotaRef == "")
        #expect(decodedQSO.theirPotaRef == "")
        #expect(decodedQSO.qslMessage == "")
        #expect(decodedQSO.myJccJcg == "")

        let legacyProfileJSON = """
        { "myCallsign": "JA1*LD" }
        """.data(using: .utf8)!
        let decodedProfile = try decoder.decode(StationProfile.self, from: legacyProfileJSON)
        #expect(decodedProfile.myCallsign == "JA1*LD")
        #expect(decodedProfile.defaultPotaRef == "")
    }

    @Test("QSLCardRenderer prioritizes per-QSO qslMessage over station defaultQslMessage")
    func qslMessagePriorityInCard() {
        let tpl = QSLCardTemplate(
            name: "MsgTest",
            cardSize: .jarl,
            orientation: .landscape,
            elements: [
                QSLCardElement(kind: .singleField(.qslMessage), xMm: 10, yMm: 40, widthMm: 120, heightMm: 15, fontSizePt: 14, textColorHex: "#FF0000")
            ]
        )
        let station = StationProfile(defaultQslMessage: "")
        let qso = QSORecord(callsign: "JA1*SG", qslMessage: "PER QSO MESSAGE 73")
        let imgWithMsg = QSLCardRenderer.renderPreviewImage(template: tpl, qsos: [qso], station: station, dpi: 72)!
        let imgEmpty = QSLCardRenderer.renderPreviewImage(template: tpl, qsos: [QSORecord(callsign: "JA1*SG")], station: station, dpi: 72)!

        func redPixelCount(_ img: CGImage) -> Int {
            let rep = NSBitmapImageRep(cgImage: img)
            var count = 0
            for y in 0..<rep.pixelsHigh {
                for x in 0..<rep.pixelsWide {
                    if let c = rep.colorAt(x: x, y: y)?.usingColorSpace(.sRGB),
                       c.redComponent > 0.7 && c.greenComponent < 0.4 {
                        count += 1
                    }
                }
            }
            return count
        }

        #expect(redPixelCount(imgEmpty) == 0)
        #expect(redPixelCount(imgWithMsg) > 100)
    }

    @Test("JCC/JCG auto-detection and normalization from digits, prefixes, and free text")
    func jccJcgNormalization() {
        #expect(RadioHelpers.normalizeJCCJCG("1101") == "JCC 1101")
        #expect(RadioHelpers.normalizeJCCJCG("100113") == "JCC 100113")
        #expect(RadioHelpers.normalizeJCCJCG("10002") == "JCG 10002")
        #expect(RadioHelpers.normalizeJCCJCG("10002a") == "JCG 10002A")
        #expect(RadioHelpers.normalizeJCCJCG("jcc1101") == "JCC 1101")
        #expect(RadioHelpers.normalizeJCCJCG("JCG  10002B") == "JCG 10002B")
        #expect(RadioHelpers.normalizeJCCJCG("c1101") == "JCC 1101")
        #expect(RadioHelpers.normalizeJCCJCG("g10002") == "JCG 10002")
        #expect(RadioHelpers.normalizeJCCJCG("Los Angeles") == "Los Angeles")
        #expect(RadioHelpers.normalizeJCCJCG("") == "")

        #expect(RadioHelpers.detectJCCJCGKind("1101") == "JCC")
        #expect(RadioHelpers.detectJCCJCGKind("100113") == "JCC")
        #expect(RadioHelpers.detectJCCJCGKind("10002") == "JCG")
        #expect(RadioHelpers.detectJCCJCGKind("10002A") == "JCG")
        #expect(RadioHelpers.detectJCCJCGKind("Los Angeles") == nil)
    }

    @Test("FT8/digital RST normalization, band+mode default frequencies, and tuning steps")
    func ft8RstAndFrequencySteps() {
        #expect(RadioHelpers.isDigitalSNRMode("FT8") == true)
        #expect(RadioHelpers.isDigitalSNRMode("ft4") == true)
        #expect(RadioHelpers.isDigitalSNRMode("SSB") == false)

        #expect(RadioHelpers.normalizeRST("-1", forMode: "FT8") == "-01")
        #expect(RadioHelpers.normalizeRST("-01", forMode: "FT8") == "-01")
        #expect(RadioHelpers.normalizeRST("-12", forMode: "FT8") == "-12")
        #expect(RadioHelpers.normalizeRST("+5", forMode: "FT8") == "+05")
        #expect(RadioHelpers.normalizeRST("+15", forMode: "FT8") == "+15")
        #expect(RadioHelpers.normalizeRST("5", forMode: "FT8") == "+05")
        #expect(RadioHelpers.normalizeRST("15", forMode: "FT8") == "+15")
        #expect(RadioHelpers.normalizeRST("0", forMode: "FT8") == "+00")
        #expect(RadioHelpers.normalizeRST("+0", forMode: "FT8") == "+00")
        #expect(RadioHelpers.normalizeRST("59", forMode: "SSB") == "59")

        #expect(RadioHelpers.frequencyStepMHz(forBand: "40m", mode: "SSB") == 0.001)
        #expect(RadioHelpers.frequencyStepMHz(forBand: "20m", mode: "FT8") == 0.001)
        #expect(Array(RadioHelpers.commonModes.prefix(6)) == ["FM", "AM", "DV", "C4FM", "SSB", "CW"])
        #expect(RadioHelpers.frequencyStepMHz(forBand: "2m", mode: "SSB") == 0.001)
        #expect(RadioHelpers.frequencyStepMHz(forBand: "2m", mode: "FM") == 0.020)
        #expect(RadioHelpers.frequencyStepMHz(forBand: "2m", mode: "DV") == 0.020)
        #expect(RadioHelpers.frequencyStepMHz(forBand: "70cm", mode: "FM") == 0.020)
        #expect(RadioHelpers.frequencyStepMHz(forBand: "70cm", mode: "SSB") == 0.020)
        #expect(RadioHelpers.frequencyStepMHz(forBand: "70cm", mode: "CW") == 0.001)
        #expect(RadioHelpers.frequencyStepMHz(forBand: "70cm", mode: "FT8") == 0.001)
        #expect(RadioHelpers.frequencyStepMHz(forBand: "6m", mode: "FM") == 0.020)

        #expect(RadioHelpers.bands.first(where: { $0.name == "40m" })?.menuLabel == "40m (7MHz)")
        #expect(RadioHelpers.bands.first(where: { $0.name == "2m" })?.menuLabel == "2m (144MHz)")
        #expect(RadioHelpers.bands.first(where: { $0.name == "70cm" })?.menuLabel == "70cm (430MHz)")

        #expect(RadioHelpers.formattedStepLabel(forBand: "40m", mode: "SSB") == "±1kHz")
        #expect(RadioHelpers.formattedStepLabel(forBand: "2m", mode: "FM") == "±20kHz")

        let ssbUp = RadioHelpers.steppedFrequency(from: 7.100, band: "40m", mode: "SSB", deltaSteps: 1)
        #expect(abs(ssbUp - 7.101) < 0.0001)
        let fmUp = RadioHelpers.steppedFrequency(from: 145.000, band: "2m", mode: "FM", deltaSteps: 1)
        #expect(abs(fmUp - 145.020) < 0.0001)
        let fmDown = RadioHelpers.steppedFrequency(from: 433.000, band: "70cm", mode: "FM", deltaSteps: -1)
        #expect(abs(fmDown - 432.980) < 0.0001)

        #expect(RadioHelpers.defaultFrequency(forBand: "40m", mode: "FT8") == 7.074)
        #expect(RadioHelpers.defaultFrequency(forBand: "20m", mode: "FT8") == 14.074)
        #expect(RadioHelpers.defaultFrequency(forBand: "2m", mode: "FM") == 145.000)
        #expect(RadioHelpers.defaultFrequency(forBand: "70cm", mode: "FM") == 433.000)
    }

    @Test("Japan band edge frequencies and operator license restriction notes")
    func japanBandEdgeInfo() {
        let b40 = RadioHelpers.japanBandInfo(forBand: "40m")
        #expect(b40?.edgeLabel == "7.000 - 7.200 MHz")
        #expect(b40?.licenseNote == nil)

        let b20 = RadioHelpers.japanBandInfo(forBand: "20m")
        #expect(b20?.edgeLabel == "14.000 - 14.350 MHz")
        #expect(b20?.licenseNote == "3・4アマ不可")

        let b17 = RadioHelpers.japanBandInfo(forBand: "17m")
        #expect(b17?.licenseNote == "4アマ不可")

        let b30 = RadioHelpers.japanBandInfo(forBand: "30m")
        #expect(b30?.licenseNote == "4アマ不可・電話不可")

        let b2190 = RadioHelpers.japanBandInfo(forBand: "2190m")
        #expect(b2190?.licenseNote == "1アマのみ")

        let b80Low = RadioHelpers.japanBandInfo(forBand: "80m", frequencyMHz: 3.550)
        #expect(b80Low?.edgeLabel == "3.500 - 3.687 MHz")
        #expect(b80Low?.licenseNote == nil)

        let b80High = RadioHelpers.japanBandInfo(forBand: "80m", frequencyMHz: 3.795)
        #expect(b80High?.edgeLabel == "3.702 - 3.805 MHz")
        #expect(b80High?.licenseNote == "3・4アマ不可")

        let b2m = RadioHelpers.japanBandInfo(forBand: "2m")
        #expect(b2m?.edgeLabel == "144.000 - 146.000 MHz")
        #expect(b2m?.licenseNote == nil)
    }

    @Test("DX, zones, IOTA, STATE, contest serials, and satellite round-trip via ADIF and backward-compatible JSON")
    func dxContestFieldsRoundTrip() throws {
        let qsoDate = RadioHelpers.parseADIFDateUTC("20261230", timeStr: "004000")!
        let original = QSORecord(
            callsign: "W6TEST",
            qsoDateTime: qsoDate,
            frequencyMHz: 14.200,
            band: "20m",
            mode: "SSB",
            contestId: "CQ-WW-SSB",
            stxString: "25",
            srxString: "03",
            dxcc: "291",
            country: "UNITED STATES",
            continent: "na",
            ituZone: "6",
            cqZone: "3",
            iota: "na-066",
            state: "ca",
            satName: "rs-44"
        )

        let adif = ADIFExporter.export(qsos: [original], profile: .standardFull)
        #expect(adif.contains("<CONTEST_ID:9>CQ-WW-SSB"))
        #expect(adif.contains("<DXCC:3>291"))
        #expect(adif.contains("<CONT:2>NA"))
        #expect(adif.contains("<ITUZ:1>6"))
        #expect(adif.contains("<CQZ:1>3"))
        #expect(adif.contains("<IOTA:6>NA-066"))
        #expect(adif.contains("<STATE:2>CA"))
        #expect(adif.contains("<STX_STRING:2>25"))
        #expect(adif.contains("<SRX_STRING:2>03"))
        #expect(adif.contains("<SAT_NAME:5>RS-44"))

        let parsed = ADIFParser.parse(string: adif)
        #expect(parsed.records.count == 1)
        let r = parsed.records[0]
        #expect(r.contestId == "CQ-WW-SSB")
        #expect(r.stxString == "25")
        #expect(r.srxString == "03")
        #expect(r.dxcc == "291")
        #expect(r.country == "UNITED STATES")
        #expect(r.continent == "NA")
        #expect(r.ituZone == "6")
        #expect(r.cqZone == "3")
        #expect(r.iota == "NA-066")
        #expect(r.state == "CA")
        #expect(r.satName == "RS-44")

        // Backward-compatible decoding without any new DX/contest fields
        let legacyJSON = """
        {
          "id": "33333333-3333-4333-8333-333333333333",
          "callsign": "JA1*EG",
          "qsoDateTime": "2026-12-01T00:00:00Z",
          "band": "40m",
          "mode": "SSB"
        }
        """.data(using: .utf8)!
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode(QSORecord.self, from: legacyJSON)
        #expect(decoded.dxcc == "")
        #expect(decoded.continent == "")
        #expect(decoded.iota == "")
        #expect(decoded.satName == "")
    }

    @Test("QSL 3-state status (none/queued/sent) round-trips via ADIF Q/Y/N, merges monotonically, and decodes legacy JSON")
    func qslThreeStateStatus() throws {
        let t = RadioHelpers.parseADIFDateUTC("20261230", timeStr: "005000")!
        var rec = QSORecord(
            callsign: "JK1*SL",
            qsoDateTime: t,
            band: "40m",
            mode: "FT8",
            paperQslQueued: true,
            paperQslMethod: .bureau,
            eqslQueued: true,
            lotwSent: true,
            lotwSentDate: t,
            customEqslQueued: false
        )
        #expect(rec.paperQslStatus == .queued)
        #expect(rec.eqslStatus == .queued)
        #expect(rec.lotwStatus == .sent)
        #expect(rec.customEqslStatus == .none)
        #expect(PaperQSLMethod.none.displayName == "ノーカード")

        let adif = ADIFExporter.export(qsos: [rec], profile: .standardFull)
        #expect(adif.contains("<QSL_SENT:1>Q"))
        #expect(adif.contains("<EQSL_QSL_SENT:1>Q"))
        #expect(adif.contains("<LOTW_QSL_SENT:1>Y"))
        #expect(adif.contains("<APP_QSLNOTE_ELQSL_SENT:1>N"))

        let parsed = ADIFParser.parse(string: adif)
        #expect(parsed.records.count == 1)
        let p = parsed.records[0]
        #expect(p.paperQslStatus == .queued)
        #expect(p.eqslStatus == .queued)
        #expect(p.lotwStatus == .sent)
        #expect(p.customEqslStatus == .none)

        // Monotonic merge: none < queued < sent
        let existing = QSORecord(callsign: "JM1*RG", qsoDateTime: t, band: "40m", mode: "SSB", paperQslQueued: false, eqslQueued: true, lotwSent: true)
        let incoming = QSORecord(callsign: "JM1*RG", qsoDateTime: t, band: "40m", mode: "SSB", paperQslQueued: true, eqslSent: true, lotwQueued: true)
        let plan = QSOImportMerger.analyze(existing: [existing], incoming: [incoming], options: MergeOptions(duplicatePolicy: .fillBlanks))
        #expect(plan.enrichedPairs.count == 1)
        let merged = plan.enrichedPairs[0].merged
        #expect(merged.paperQslStatus == .queued)
        #expect(merged.eqslStatus == .sent)
        #expect(merged.lotwStatus == .sent) // must NOT downgrade sent -> queued!

        // ElectronicQSLService queued extraction -> sent transition
        let queuedList = ElectronicQSLService.queuedQSOs(from: [rec], service: .eqsl)
        #expect(queuedList.count == 1)
        let bundle = ElectronicQSLService.prepareIssuanceExport(qsos: queuedList, service: .eqsl, station: StationProfile())
        #expect(bundle.updatedQSOs[0].eqslStatus == .sent)
        #expect(bundle.updatedQSOs[0].eqslQueued == false)

        // Mutual exclusivity on setter
        rec.paperQslStatus = .sent
        #expect(rec.paperQslSent == true && rec.paperQslQueued == false)
        rec.paperQslStatus = .queued
        #expect(rec.paperQslSent == false && rec.paperQslQueued == true)
        rec.paperQslStatus = .none
        #expect(rec.paperQslSent == false && rec.paperQslQueued == false)

        // Legacy StationProfile JSON defaults
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let oldProfile = try decoder.decode(StationProfile.self, from: #"{"myCallsign":"JA1*LD"}"#.data(using: .utf8)!)
        #expect(oldProfile.defaultPaperQslStatus == .queued)
        #expect(oldProfile.defaultPaperQslRcvdStatus == .pending)
        #expect(oldProfile.defaultEqslStatus == .queued)
        #expect(oldProfile.defaultEqslRcvdStatus == .pending)
        #expect(oldProfile.defaultLotwStatus == .queued)
        #expect(oldProfile.defaultLotwRcvdStatus == .pending)
        #expect(oldProfile.defaultCustomEqslStatus == .none)
        #expect(oldProfile.defaultCustomEqslRcvdStatus == .none)
    }

    @Test("QSL receive 3-state status (none/pending/received) round-trips via ADIF N/R/Y and merges monotonically")
    func qslReceiveThreeStateStatus() {
        let t = RadioHelpers.parseADIFDateUTC("20261230", timeStr: "005500")!
        var rec = QSORecord(
            callsign: "JL1*CV",
            qsoDateTime: t,
            band: "40m",
            mode: "FT8",
            paperQslRcvdPending: true,
            eqslRcvd: true,
            eqslRcvdDate: t,
            lotwRcvdPending: true
        )
        #expect(rec.paperQslRcvdStatus == .pending)
        #expect(rec.eqslRcvdStatus == .received)
        #expect(rec.lotwRcvdStatus == .pending)
        #expect(rec.customEqslRcvdStatus == .none)

        let adif = ADIFExporter.export(qsos: [rec], profile: .standardFull)
        #expect(adif.contains("<QSL_RCVD:1>R"))
        #expect(adif.contains("<EQSL_QSL_RCVD:1>Y"))
        #expect(adif.contains("<LOTW_QSL_RCVD:1>R"))
        #expect(adif.contains("<APP_QSLNOTE_ELQSL_RCVD:1>N"))

        let parsed = ADIFParser.parse(string: adif)
        #expect(parsed.records.count == 1)
        let p = parsed.records[0]
        #expect(p.paperQslRcvdStatus == .pending)
        #expect(p.eqslRcvdStatus == .received)
        #expect(p.lotwRcvdStatus == .pending)
        #expect(p.customEqslRcvdStatus == .none)

        // Monotonic merge: none < pending < received
        let existing = QSORecord(callsign: "JM1*CV", qsoDateTime: t, band: "40m", mode: "SSB", paperQslRcvdPending: false, eqslRcvdPending: true, lotwRcvd: true)
        let incoming = QSORecord(callsign: "JM1*CV", qsoDateTime: t, band: "40m", mode: "SSB", paperQslRcvdPending: true, eqslRcvd: true, lotwRcvdPending: true)
        let plan = QSOImportMerger.analyze(existing: [existing], incoming: [incoming], options: MergeOptions(duplicatePolicy: .fillBlanks))
        let merged = plan.enrichedPairs[0].merged
        #expect(merged.paperQslRcvdStatus == .pending)
        #expect(merged.eqslRcvdStatus == .received)
        #expect(merged.lotwRcvdStatus == .received) // must NOT downgrade received -> pending!

        // Mutual exclusivity
        rec.paperQslRcvdStatus = .received
        #expect(rec.paperQslRcvd == true && rec.paperQslRcvdPending == false)
        rec.paperQslRcvdStatus = .pending
        #expect(rec.paperQslRcvd == false && rec.paperQslRcvdPending == true)
        rec.paperQslRcvdStatus = .none
        #expect(rec.paperQslRcvd == false && rec.paperQslRcvdPending == false)
    }

    @Test("otherAward round-trips via SIG/SIG_INFO when POTA is empty and via APP_QSLNOTE_AWARD alongside POTA")
    func otherAwardADIFRoundTrip() {
        let t = RadioHelpers.parseADIFDateUTC("20261230", timeStr: "010000")!

        // 1. Without POTA: writes SIG + SIG_INFO and APP_QSLNOTE_AWARD
        let q1 = QSORecord(callsign: "JP1*WD", qsoDateTime: t, band: "40m", mode: "SSB", otherAward: "WCA JA-0123")
        let adif1 = ADIFExporter.export(qsos: [q1], profile: .standardFull)
        #expect(adif1.contains("<SIG:3>WCA"))
        #expect(adif1.contains("<SIG_INFO:7>JA-0123"))
        #expect(adif1.contains("<APP_QSLNOTE_AWARD:11>WCA JA-0123"))
        let p1 = ADIFParser.parse(string: adif1).records[0]
        #expect(p1.otherAward == "WCA JA-0123")

        // 2. With POTA: preserves POTA in SIG/SIG_INFO and otherAward in APP_QSLNOTE_AWARD
        let q2 = QSORecord(callsign: "JP1*OT", qsoDateTime: t, band: "40m", mode: "FT8", theirPotaRef: "JP-1234", otherAward: "加賀藩")
        let adif2 = ADIFExporter.export(qsos: [q2], profile: .standardFull)
        #expect(adif2.contains("<SIG:4>POTA"))
        #expect(adif2.contains("<SIG_INFO:7>JP-1234"))
        #expect(adif2.contains("<APP_QSLNOTE_AWARD:3>加賀藩"))
        let p2 = ADIFParser.parse(string: adif2).records[0]
        #expect(p2.theirPotaRef == "JP-1234")
        #expect(p2.otherAward == "加賀藩")

        // 3. External ADIF with SIG/SIG_INFO only
        let external = "<CALL:6>JA9*XT <QSO_DATE:8>20261230 <TIME_ON:4>0105 <BAND:3>40m <MODE:2>CW <SIG:4>WWFF <SIG_INFO:9>JAFF-0001 <EOR>\n"
        let p3 = ADIFParser.parse(string: external).records[0]
        #expect(p3.otherAward == "WWFF JAFF-0001")
    }

    @Test("QSO history index tracks ordinal count and deduplicated prior bands sorted in band order")
    func qsoHistoryIndex() {
        let t0 = RadioHelpers.parseADIFDateUTC("20261201", timeStr: "000000")!
        let q1 = QSORecord(callsign: "JH1*IS", qsoDateTime: t0, band: "40m", mode: "SSB")
        let q2 = QSORecord(callsign: "JH1*IS/1", qsoDateTime: t0.addingTimeInterval(3600), band: "20m", mode: "FT8")
        let q3 = QSORecord(callsign: "JH1*IS", qsoDateTime: t0.addingTimeInterval(7200), band: "40m", mode: "CW")
        let q4 = QSORecord(callsign: "JH1*IS", qsoDateTime: t0.addingTimeInterval(10800), band: "2m", mode: "FM")
        let other = QSORecord(callsign: "JA9*TH", qsoDateTime: t0.addingTimeInterval(1800), band: "15m", mode: "SSB")

        // Input deliberately unsorted
        let index = RadioHelpers.buildHistoryIndex(for: [q4, other, q2, q3, q1])

        #expect(index[q1.id] == RadioHelpers.QSOHistoryInfo(ordinal: 1, pastBands: []))
        #expect(index[q2.id] == RadioHelpers.QSOHistoryInfo(ordinal: 2, pastBands: ["40m"]))
        #expect(index[q3.id] == RadioHelpers.QSOHistoryInfo(ordinal: 3, pastBands: ["40m", "20m"]))
        #expect(index[q4.id] == RadioHelpers.QSOHistoryInfo(ordinal: 4, pastBands: ["40m", "20m"]))
        #expect(index[other.id] == RadioHelpers.QSOHistoryInfo(ordinal: 1, pastBands: []))
    }

    @Test("Maidenhead 6-character grid locator calculation")
    func maidenheadGridSquare() {
        #expect(RadioHelpers.gridSquare(latitude: 35.681236, longitude: 139.767125) == "PM95vq")
        #expect(RadioHelpers.gridSquare(latitude: 35.360626, longitude: 138.727363) == "PM95ii")
        #expect(RadioHelpers.gridSquare(latitude: 43.068661, longitude: 141.350755) == "QN03qb")
    }

    @Test("JCC/JCG resolver handles Tokyo wards, duplicate city names, designated city wards, Hamamatsu 2024, and Hokkaido split guns")
    func jccJcgResolverTests() {
        #expect(JCCJCGResolver.resolve(prefecture: "東京都", locality: "渋谷区", subAdministrativeArea: nil, subLocality: "神宮前") == "JCC 100113")
        #expect(JCCJCGResolver.resolve(prefecture: "東京都", locality: "府中市", subAdministrativeArea: nil) == "JCC 1007")
        #expect(JCCJCGResolver.resolve(prefecture: "広島県", locality: "府中市", subAdministrativeArea: nil) == "JCC 3509")
        #expect(JCCJCGResolver.resolve(prefecture: "神奈川県", locality: "横浜市", subAdministrativeArea: nil, subLocality: "港北区") == "JCC 110109")
        #expect(JCCJCGResolver.resolve(prefecture: "神奈川県", locality: "横浜市港北区", subAdministrativeArea: nil, subLocality: "日吉") == "JCC 110109")
        #expect(JCCJCGResolver.resolve(prefecture: "北海道", locality: "札幌市", subAdministrativeArea: "石狩振興局", subLocality: "中央区") == "JCC 010101")
        #expect(JCCJCGResolver.resolve(prefecture: "静岡県", locality: "浜松市", subAdministrativeArea: nil, subLocality: "中央区") == "JCC 180208")
        #expect(JCCJCGResolver.resolve(prefecture: "福岡県", locality: "福岡市", subAdministrativeArea: nil, subLocality: "中央区") == "JCC 400103")
        #expect(JCCJCGResolver.resolve(prefecture: "熊本県", locality: "熊本市", subAdministrativeArea: nil, subLocality: "中央区") == "JCC 430101")
        #expect(JCCJCGResolver.resolve(prefecture: "東京都", locality: "奥多摩町", subAdministrativeArea: "西多摩郡") == "JCG 10002")
        #expect(JCCJCGResolver.resolve(prefecture: "北海道", locality: "ニセコ町", subAdministrativeArea: "虻田郡") == "JCG 01006")
        #expect(JCCJCGResolver.resolve(prefecture: "北海道", locality: "洞爺湖町", subAdministrativeArea: "虻田郡") == "JCG 01007")
    }

    @Test("JCCJCGResolver.formatQTH produces natural Japanese QTH strings")
    func formatQTHTests() {
        #expect(JCCJCGResolver.formatQTH(prefecture: "東京都", locality: "渋谷区", subAdministrativeArea: nil, subLocality: "神宮前") == "東京都渋谷区")
        #expect(JCCJCGResolver.formatQTH(prefecture: "神奈川県", locality: "横浜市", subAdministrativeArea: nil, subLocality: "港北区日吉") == "神奈川県横浜市港北区")
        #expect(JCCJCGResolver.formatQTH(prefecture: "東京都", locality: "奥多摩町", subAdministrativeArea: "西多摩郡") == "東京都西多摩郡奥多摩町")
    }

    @Test("QSL templates reflow cleanly on portrait/landscape toggle, card resize, and fitElementsToCanvas")
    func qslTemplateOrientationAndResize() {
        for base in QSLCardTemplate.builtInTemplates {
            var tpl = base
            #expect(tpl.hasOverflowingElements == false)

            tpl.applyOrientation(.portrait)
            #expect(tpl.heightMm > tpl.widthMm)
            #expect(tpl.hasOverflowingElements == false)

            tpl.applyOrientation(.landscape)
            #expect(tpl.widthMm > tpl.heightMm)
            #expect(tpl.hasOverflowingElements == false)
        }

        // Custom template with overflowing element
        var custom = QSLCardTemplate(
            name: "CustomOverflow",
            cardSize: .jarl,
            orientation: .landscape,
            elements: [
                QSLCardElement(kind: .staticText("HEADER"), xMm: 10, yMm: 10, widthMm: 120, heightMm: 15, fontSizePt: 14),
                QSLCardElement(kind: .myCallsign, xMm: 10, yMm: 40, widthMm: 120, heightMm: 20, fontSizePt: 24)
            ]
        )
        custom.orientation = .portrait // simulate legacy broken template saved before fix
        #expect(custom.hasOverflowingElements == true)
        custom.fitElementsToCanvas()
        #expect(custom.hasOverflowingElements == false)

        // Custom template applyOrientation and applyCardSize
        custom.applyOrientation(.landscape)
        #expect(custom.hasOverflowingElements == false)
        custom.applyCardSize(.custom(widthMm: 100, heightMm: 60))
        #expect(custom.hasOverflowingElements == false)
        #expect(custom.widthMm == 100 && custom.heightMm == 60)
    }

    @Test("A4 2-up places portrait postcard and JARL cards strictly inside A4 bounds at 1:1 scale")
    func a4TwoUpPortraitSlots() {
        let a4W = QSLCardRenderer.a4WidthMm * QSLCardRenderer.mmToPt
        let a4H = QSLCardRenderer.a4HeightMm * QSLCardRenderer.mmToPt

        for (size, expectedWmm, expectedHmm) in [(QSLCardSize.postcard, 100.0, 148.0), (QSLCardSize.jarl, 90.0, 140.0)] {
            let tpl = QSLCardTemplate(name: "Portrait", cardSize: size, orientation: .portrait)
            let slots = QSLCardRenderer.cardSlots(template: tpl, layoutMode: .a4TwoUp)
            #expect(slots.count == 2)

            for r in slots {
                #expect(r.minX >= -0.01)
                #expect(r.minY >= -0.01)
                #expect(r.maxX <= a4W + 0.01)
                #expect(r.maxY <= a4H + 0.01)
                #expect(abs(r.width - expectedWmm * QSLCardRenderer.mmToPt) < 0.5)
                #expect(abs(r.height - expectedHmm * QSLCardRenderer.mmToPt) < 0.5)
            }
            #expect(!slots[0].intersects(slots[1]))
        }
    }

    @Test("Photo readability styling fields decode backward-compatibly, round-trip JSON, and presets keep bounds valid")
    func photoReadabilityStylingAndPresets() throws {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601

        // Legacy JSON without any photo styling keys
        let legacyElemJSON = #"{"kind":{"myCallsign":{}},"xMm":5,"yMm":5,"widthMm":50,"heightMm":12}"#.data(using: .utf8)!
        let decodedElem = try decoder.decode(QSLCardElement.self, from: legacyElemJSON)
        #expect(decodedElem.textStrokeWidthPt == 0.0)
        #expect(decodedElem.shadowEnabled == false)
        #expect(decodedElem.textStrokeColorHex == "#FFFFFF")

        let legacyTplJSON = #"{"name":"Legacy"}"#.data(using: .utf8)!
        let decodedTpl = try decoder.decode(QSLCardTemplate.self, from: legacyTplJSON)
        #expect(decodedTpl.backgroundScrimOpacity == 0.0)
        #expect(decodedTpl.photoFrameMode == .none)
        #expect(decodedTpl.photoFrameWidthMm == 4.0)

        // Full round-trip of all new styling properties
        var tpl = QSLCardTemplate.postcardPhoto
        tpl.backgroundScrimColorHex = "#112233"
        tpl.backgroundScrimOpacity = 0.35
        tpl.photoFrameMode = .whiteBorder
        tpl.photoFrameWidthMm = 5.5
        tpl.elements[1].textStrokeColorHex = "#FFFFFF"
        tpl.elements[1].textStrokeWidthPt = 2.4
        tpl.elements[1].shadowEnabled = true
        tpl.elements[1].shadowOpacity = 0.75
        tpl.elements[1].shadowRadiusPt = 4.0

        let encoded = try encoder.encode(tpl)
        let roundTripped = try decoder.decode(QSLCardTemplate.self, from: encoded)
        #expect(roundTripped.backgroundScrimColorHex == "#112233")
        #expect(roundTripped.backgroundScrimOpacity == 0.35)
        #expect(roundTripped.photoFrameMode == .whiteBorder)
        #expect(roundTripped.photoFrameWidthMm == 5.5)
        #expect(roundTripped.elements[1].textStrokeWidthPt == 2.4)
        #expect(roundTripped.elements[1].shadowEnabled == true)
        #expect(roundTripped.elements[1].shadowOpacity == 0.75)
        #expect(roundTripped.elements[1].shadowRadiusPt == 4.0)

        // All 4 presets keep template inside bounds
        for preset in QSLPhotoReadabilityPreset.allCases {
            var p = QSLCardTemplate.postcardPhoto
            p.applyPhotoReadabilityPreset(preset)
            #expect(p.hasOverflowingElements == false)
        }
    }

    @Test("User-editable JCC/JCG overrides take precedence, support additions/disables, and persist in SQLite")
    func jccJcgOverridesAndPersistence() throws {
        let overrides: [JCCJCGOverride] = [
            // Override existing city code
            JCCJCGOverride(prefecture: "東京都", areaName: "府中市", kind: .jcc, code: "1099", note: "テスト上書き"),
            // Add brand new municipality not in built-in list
            JCCJCGOverride(prefecture: "長野県", areaName: "新設市", kind: .jcc, code: "0999", note: "新設"),
            // Disable an abolished entry
            JCCJCGOverride(prefecture: "東京都", areaName: "奥多摩町", kind: .jcg, code: "10002", isDisabled: true, note: "廃止テスト")
        ]

        // Override wins over built-in 1007
        #expect(JCCJCGResolver.resolve(prefecture: "東京都", locality: "府中市", subAdministrativeArea: nil, overrides: overrides) == "JCC 1099")
        // Other prefecture same city unaffected
        #expect(JCCJCGResolver.resolve(prefecture: "広島県", locality: "府中市", subAdministrativeArea: nil, overrides: overrides) == "JCC 3509")
        // Newly added municipality resolves
        #expect(JCCJCGResolver.resolve(prefecture: "長野県", locality: "新設市", subAdministrativeArea: nil, overrides: overrides) == "JCC 0999")
        // Disabled entry returns nil instead of built-in JCG 10002
        #expect(JCCJCGResolver.resolve(prefecture: "東京都", locality: "奥多摩町", subAdministrativeArea: "西多摩郡", overrides: overrides) == nil)

        // SQLite round-trip
        let db = try SQLiteDatabase(path: ":memory:")
        try db.saveJCCJCGOverrides(overrides)
        let loaded = try db.loadJCCJCGOverrides()
        #expect(loaded == overrides)
        #expect(JCCJCGResolver.builtInEntries().count > 1300)
    }

    @Test("SQLite integrity check detects corrupted JSON rows and online backup creates a valid copy")
    func sqliteIntegrityCheckAndBackup() throws {
        let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("QSLnoteIntegrityTest_\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let dbURL = tmpDir.appendingPathComponent("source.sqlite")
        let backupURL = tmpDir.appendingPathComponent("backup.sqlite")

        let db = try SQLiteDatabase(path: dbURL.path)
        let validQSO = QSORecord(callsign: "JK1*K", band: "70cm", mode: "FM")
        try db.upsertQSO(validQSO)

        // Clean check passes
        let cleanReport = db.runIntegrityCheck(full: true)
        #expect(cleanReport.hasIssues == false)
        #expect(cleanReport.sqliteIntegrityOK == true)
        #expect(cleanReport.totalQSORows == 1)

        // Online backup creates a readable standalone DB
        try db.createBackupCopy(to: backupURL)
        let backupDB = try SQLiteDatabase(path: backupURL.path)
        #expect(try backupDB.fetchAllQSOs().count == 1)
        #expect(backupDB.runIntegrityCheck(full: true).hasIssues == false)

        // Inject corrupted JSON rows directly via sqlite3
        var rawDB: OpaquePointer?
        #expect(sqlite3_open_v2(dbURL.path, &rawDB, SQLITE_OPEN_READWRITE, nil) == SQLITE_OK)
        defer { if let rawDB { sqlite3_close(rawDB) } }

        let injectSQL = """
            INSERT INTO qsos (id, callsign, qso_timestamp, band, mode, updated_at, payload_json)
            VALUES ('bad-qso-1', 'BAD1', 0, '70cm', 'FM', 0, '{broken json');
            INSERT INTO card_templates (id, name, updated_at, payload_json)
            VALUES ('bad-tpl-1', 'BadTpl', 0, '{broken json');
            INSERT OR REPLACE INTO app_settings (key, value_json)
            VALUES ('station_profile', '{broken json');
        """
        #expect(sqlite3_exec(rawDB, injectSQL, nil, nil, nil) == SQLITE_OK)

        let badReport = db.runIntegrityCheck(full: true)
        #expect(badReport.hasIssues == true)
        #expect(badReport.corruptedQSOIDs == ["bad-qso-1"])
        #expect(badReport.corruptedTemplateIDs == ["bad-tpl-1"])
        #expect(badReport.stationProfileCorrupted == true)
        #expect(badReport.jccOverridesCorrupted == false)
    }

    @Test("Default band/mode is 70cm (430MHz) FM and legacy StationProfile JSON decodes safely")
    func defaultBandIs70cmFM() throws {
        let profile = StationProfile()
        #expect(profile.defaultBand == "70cm")
        #expect(profile.defaultMode == "FM")

        let qso = QSORecord(callsign: "JA1*HF")
        #expect(qso.band == "70cm")
        #expect(qso.mode == "FM")

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let legacy = try decoder.decode(StationProfile.self, from: #"{"myCallsign":"JA1*LD"}"#.data(using: .utf8)!)
        #expect(legacy.defaultBand == "70cm")
        #expect(legacy.defaultMode == "FM")
    }

    @Test("StationProfile defaults are blank for personal fields and StationPreset persists in SQLite")
    func stationDefaultsAndPresets() throws {
        let blank = StationProfile()
        #expect(blank.myCallsign == "")
        #expect(blank.myQth == "")
        #expect(blank.myJccJcg == "")
        #expect(blank.myGridSquare == "")
        #expect(blank.defaultRig == "")
        #expect(blank.defaultAntenna == "")
        #expect(blank.defaultPowerWatts == nil)
        #expect(blank.defaultQslMessage == "")

        let db = try SQLiteDatabase(path: ":memory:")
        let presets = [
            StationPreset(name: "自宅固定", myCallsign: "JS1HOME", myGridSquare: "PM95tq", myQth: "東京都渋谷区", myJccJcg: "JCC 100113", rig: "IC-7300", antenna: "GP", powerWatts: 50, defaultBand: "70cm", defaultMode: "FM"),
            StationPreset(name: "POTA移動", myCallsign: "JS1HOME/1", myGridSquare: "PM95tl", myQth: "神奈川県横浜市", myJccJcg: "JCC 1101", rig: "IC-705", antenna: "RH770", powerWatts: 5, potaRef: "JP-0001", defaultBand: "40m", defaultMode: "CW")
        ]
        try db.saveStationPresets(presets)
        let loaded = try db.loadStationPresets()
        #expect(loaded == presets)
        #expect(db.runIntegrityCheck(full: true).stationPresetsCorrupted == false)
    }

    @Test("JARL bureau sort orders domestic areas 1..9,0, 7K1 in 1-area, 8J special stations, manager routing, and DX last")
    func jarlBureauSortOrder() {
        let qsos = [
            QSORecord(callsign: "W6*BC", band: "20m", mode: "FT8"),
            QSORecord(callsign: "JA0*ZZ", band: "70cm", mode: "FM"),
            QSORecord(callsign: "JA2*AA", band: "40m", mode: "SSB"),
            QSORecord(callsign: "7K1*AA", band: "70cm", mode: "FM"),
            QSORecord(callsign: "8J1TEST", band: "40m", mode: "CW"),
            QSORecord(callsign: "JR1*BB/P", band: "2m", mode: "FM"),
            QSORecord(callsign: "DX9*GR", band: "15m", mode: "SSB", qslVia: "JA1TEST"),
            QSORecord(callsign: "JA1*AA", band: "70cm", mode: "FM")
        ]

        let sorted = QSLCardPrintPage.buildPages(from: qsos, groupByCallsign: false, sortOrder: .jarlBureau)
        let calls = sorted.map(\.targetCallsign)
        #expect(calls == [
            "JA1*AA",
            "DX9*GR",    // routed via JA1TEST -> 1-area JA1TEST
            "JR1*BB/P",  // base JR1*BB -> 1-area prefix group 0
            "7K1*AA",    // 1-area prefix group 1
            "8J1TEST",   // 1-area prefix group 2
            "JA2*AA",    // 2-area
            "JA0*ZZ",    // 0-area (rank 10)
            "W6*BC"      // DX overseas last
        ])
    }

    @Test("AppStoragePaths.cleanupUnusedCardAssets removes only unreferenced bg-* files")
    func unusedCardAssetsCleanup() throws {
        let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("QSLnoteAssetCleanup_\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let keep = tmpDir.appendingPathComponent("bg-keep.png")
        let orphan = tmpDir.appendingPathComponent("bg-orphan.png")
        let unrelated = tmpDir.appendingPathComponent("notes.txt")
        try Data("keep".utf8).write(to: keep)
        try Data("orphan".utf8).write(to: orphan)
        try Data("notes".utf8).write(to: unrelated)

        let removed = AppStoragePaths.cleanupUnusedCardAssets(referencedFilenames: ["bg-keep.png"], in: tmpDir)
        #expect(removed == 1)
        #expect(FileManager.default.fileExists(atPath: keep.path) == true)
        #expect(FileManager.default.fileExists(atPath: orphan.path) == false)
        #expect(FileManager.default.fileExists(atPath: unrelated.path) == true)
    }

    @Test("Grid square reverse lookup, Haversine distance/azimuth, wavelength, call area, and ITU phonetics")
    func utilityGeoAntennaAndCallsignHelpers() throws {
        // 6-char round-trip
        for gl in ["PM95vq", "QN03qb", "PM74rq"] {
            let b = try #require(RadioHelpers.coordinates(forGridSquare: gl))
            #expect(RadioHelpers.gridSquare(latitude: b.centerLat, longitude: b.centerLon).lowercased() == gl.lowercased())
        }
        // 4-char locator
        let b4 = try #require(RadioHelpers.coordinates(forGridSquare: "PM95"))
        #expect(b4.maxLon - b4.minLon == 2.0)
        #expect(b4.maxLat - b4.minLat == 1.0)
        #expect(RadioHelpers.coordinates(forGridSquare: "ZZ99") == nil)

        // Tokyo PM95vq -> Osaka PM74rq (~409km WSW)
        let tokyo = try #require(RadioHelpers.coordinates(forGridSquare: "PM95vq"))
        let osaka = try #require(RadioHelpers.coordinates(forGridSquare: "PM74rq"))
        let path = RadioHelpers.geoPath(fromLat: tokyo.centerLat, fromLon: tokyo.centerLon, toLat: osaka.centerLat, toLon: osaka.centerLon)
        #expect(path.distanceKm > 395 && path.distanceKm < 420)
        #expect(path.shortPathAzimuthDeg > 245 && path.shortPathAzimuthDeg < 270)
        #expect(path.compassLabel.contains("WSW") || path.compassLabel.contains("W"))

        // Wavelength / antenna lengths at 433 MHz
        let lambda = try #require(RadioHelpers.wavelengthMeters(frequencyMHz: 433.0))
        let quarter = try #require(RadioHelpers.quarterWaveElementMeters(frequencyMHz: 433.0))
        let dipole = try #require(RadioHelpers.halfWaveDipoleMeters(frequencyMHz: 433.0))
        #expect(abs(lambda - 0.69236) < 0.001)
        #expect(abs(quarter - 0.1644) < 0.001)
        #expect(abs(dipole - 0.3288) < 0.001)

        // Call area & phonetics
        #expect(RadioHelpers.japanCallAreaInfo(forCallsign: "JH1*BC")?.contains("1エリア") == true)
        #expect(RadioHelpers.japanCallAreaInfo(forCallsign: "7K1*YZ")?.contains("1エリア") == true)
        #expect(RadioHelpers.japanCallAreaInfo(forCallsign: "JA0*ZZ")?.contains("0エリア") == true)
        #expect(RadioHelpers.japanCallAreaInfo(forCallsign: "JA3*EF/1")?.contains("移動先: 1エリア") == true)
        #expect(RadioHelpers.japanCallAreaInfo(forCallsign: "W6*BC") == nil)

        let phon = RadioHelpers.phoneticSpelling(forCallsign: "JA1")
        #expect(phon.map(\.word) == ["Juliett", "Alfa", "One"])
    }

    @Test("JCC/JCG reverse lookup and search handle Tokyo wards, designated wards, split guns, and overrides")
    func jccJcgReverseLookupAndSearch() throws {
        let shibuya = try #require(JCCJCGResolver.lookupByCode("100113"))
        #expect(shibuya.fullDisplayName == "東京都渋谷区")

        let kohoku = try #require(JCCJCGResolver.lookupByCode("JCC 110109"))
        #expect(kohoku.fullDisplayName == "神奈川県横浜市港北区")

        let nishitama = try #require(JCCJCGResolver.lookupByCode("10002"))
        #expect(nishitama.fullDisplayName == "東京都西多摩郡")

        let abuta = try #require(JCCJCGResolver.lookupByCode("01006"))
        #expect(abuta.subAreas.contains("ニセコ町"))

        // Override priority
        let ov = [JCCJCGOverride(prefecture: "東京都", areaName: "テスト新市", kind: .jcc, code: "100113")]
        let overridden = try #require(JCCJCGResolver.lookupByCode("100113", overrides: ov))
        #expect(overridden.areaName == "テスト新市")
        #expect(overridden.isOverride == true)

        // Forward search finds both Fuchu cities
        let fuchu = JCCJCGResolver.search("府中")
        #expect(fuchu.contains(where: { $0.code == "1007" && $0.prefecture == "東京都" }))
        #expect(fuchu.contains(where: { $0.code == "3509" && $0.prefecture == "広島県" }))
    }

    @Test("Wabun phonetic table and kana decomposition handle dakuten/handakuten and digits")
    func wabunPhoneticTests() {
        #expect(RadioHelpers.ituPhoneticTable.count == 36)
        #expect(RadioHelpers.wabunPhoneticTable.count >= 60)

        let shibuya = RadioHelpers.wabunPhoneticSpelling(for: "しぶやく")
        #expect(shibuya.map(\.char) == ["シ", "フ", "゛", "ヤ", "ク"])
        #expect(shibuya.first?.phrase == "新聞のシ")
        #expect(shibuya[2].phrase == "濁点")

        let gagigu = RadioHelpers.wabunPhoneticSpelling(for: "がぱ1")
        #expect(gagigu.map(\.char) == ["カ", "゛", "ハ", "゜", "1"])
        #expect(gagigu[3].phrase == "半濁点")
        #expect(gagigu[4].phrase == "数字のひと")

        let tokyo = RadioHelpers.wabunPhoneticSpelling(for: "とうきょう")
        #expect(tokyo.map(\.char) == ["ト", "ウ", "キ", "ヨ", "ウ"])

        let hokkaido = RadioHelpers.wabunPhoneticSpelling(for: "ほっかいどう２")
        #expect(hokkaido.map(\.char) == ["ホ", "ツ", "カ", "イ", "ト", "゛", "ウ", "2"])
    }

    @Test("Custom band plan persists in SQLite and overrides japanBandInfo and integrity check")
    func customBandPlanPersistence() throws {
        let db = try SQLiteDatabase(path: ":memory:")
        let custom = [
            RadioHelpers.BandDefinition(
                name: "70cm",
                lowerMHz: 430.0,
                upperMHz: 440.0,
                defaultFrequencyMHz: 433.020,
                frequencyLabel: "430MHz",
                japanEdgeLabel: "430.000 - 440.000 MHz (改訂)",
                japanLicenseNote: "カスタム注釈"
            )
        ]
        try db.saveCustomBandPlan(custom)
        let loaded = try db.loadCustomBandPlan()
        #expect(loaded == custom)
        #expect(db.runIntegrityCheck(full: true).bandPlanCorrupted == false)

        let info = RadioHelpers.japanBandInfo(forBand: "70cm", bands: loaded)
        #expect(info?.edgeLabel == "430.000 - 440.000 MHz (改訂)")
        #expect(info?.licenseNote == "カスタム注釈")
    }

    @Test("CWDecoderEngine accurately decodes synthesized 18 WPM International and Wabun Morse with noise")
    func cwDecoderEngineTests() {
        // 1. International Morse
        let intlInput = "CQ CQ DE TEST K"
        let intlSamples = CWDecoderEngine.synthesizeToneSamples(
            text: intlInput,
            mode: .international,
            wpm: 18,
            toneHz: 700,
            sampleRate: 44100,
            noiseAmplitude: 0.03
        )
        let intlDecoder = CWDecoderEngine(mode: .international, targetFrequencyHz: 700, sensitivity: 0.55, initialWPM: 18)
        var idx = 0
        while idx < intlSamples.count {
            let end = min(intlSamples.count, idx + 512)
            _ = intlDecoder.process(samples: Array(intlSamples[idx..<end]), sampleRate: 44100)
            idx = end
        }
        let intlOut = intlDecoder.flush().decodedText.trimmingCharacters(in: .whitespacesAndNewlines)
        #expect(intlOut == intlInput)

        // 2. Wabun Morse
        let wabunInput = "イロハ"
        let wabunSamples = CWDecoderEngine.synthesizeToneSamples(
            text: wabunInput,
            mode: .wabun,
            wpm: 18,
            toneHz: 700,
            sampleRate: 44100,
            noiseAmplitude: 0.03
        )
        let wabunDecoder = CWDecoderEngine(mode: .wabun, targetFrequencyHz: 700, sensitivity: 0.55, initialWPM: 18)
        idx = 0
        while idx < wabunSamples.count {
            let end = min(wabunSamples.count, idx + 512)
            _ = wabunDecoder.process(samples: Array(wabunSamples[idx..<end]), sampleRate: 44100)
            idx = end
        }
        let wabunOut = wabunDecoder.flush().decodedText.trimmingCharacters(in: .whitespacesAndNewlines)
        #expect(wabunOut == wabunInput)
    }

    @Test("Cheat sheet tables cover all call areas, Gojūon Wabun phonetics, and Morse rows accurately")
    func cheatSheetReferenceDataTests() {
        #expect(RadioHelpers.japanCallAreas.count == 10)
        #expect(RadioHelpers.japanCallAreas.map(\.areaDigit) == ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"])
        #expect(RadioHelpers.portableSuffixNotes.count >= 5)

        let gojuonChars = RadioHelpers.wabunPhoneticGojuonRows.flatMap { $0.items.compactMap { $0?.char } }
        #expect(gojuonChars.count == RadioHelpers.wabunPhoneticTable.count)

        let wabunMorsePairs = CWDecoderEngine.wabunMorseGojuonRows.flatMap { $0.items.compactMap { $0 } }
        #expect(wabunMorsePairs.count == CWDecoderEngine.wabunTable.count)
        for pair in wabunMorsePairs {
            #expect(CWDecoderEngine.wabunTable[pair.code] == pair.char)
        }
        #expect(CWDecoderEngine.internationalReferenceList.count >= 40)
        #expect(CWDecoderEngine.formatMorseDisplay(".-") == "・−")
    }

    @Test("LocationAutoFillState supports bidirectional JCC <-> GL -> QTH auto-fill without ping-pong loops")
    func locationAutoFillStateTests() {
        // 1. JCC entered first -> QTH immediate + GL lookup request -> GL applied (key stays .jcc)
        var s1 = LocationAutoFillState()
        let u1 = s1.userEditedJCC("1101", currentGL: "", currentQTH: "")
        #expect(s1.key == .jcc)
        #expect(s1.qthAutoFilled == true)
        #expect(u1.qth == "神奈川県横浜市")
        guard case let .gridSquareFromJCC(gen1, code1, addr1, _) = u1.lookupRequest else {
            Issue.record("Expected .gridSquareFromJCC request")
            return
        }
        #expect(code1 == "1101")
        #expect(addr1 == "神奈川県横浜市")
        let appliedGL1 = s1.applyGridSquareLookupResult(generation: gen1, resolvedGL: "pm95tk", currentGL: "")
        #expect(appliedGL1 == "PM95TK")
        #expect(s1.glAutoFilled == true)
        #expect(s1.key == .jcc)

        // 2. GL entered first -> reverse lookup request -> JCC + QTH applied (key stays .gridSquare)
        var s2 = LocationAutoFillState()
        let u2 = s2.userEditedGridSquare("PM95tq", currentJCC: "", currentQTH: "")
        #expect(s2.key == .gridSquare)
        guard case let .jccAndQTHFromGridSquare(gen2, gl2, _) = u2.lookupRequest else {
            Issue.record("Expected .jccAndQTHFromGridSquare request")
            return
        }
        #expect(gl2 == "PM95TQ")
        let applied2 = s2.applyReverseGLLookupResult(
            generation: gen2,
            resolvedJCC: "JCC 100113",
            resolvedQTH: "東京都渋谷区",
            currentJCC: "",
            currentQTH: ""
        )
        #expect(applied2.didChange == true)
        #expect(applied2.jcc == "JCC 100113")
        #expect(applied2.qth == "東京都渋谷区")
        #expect(s2.jccAutoFilled == true)
        #expect(s2.qthAutoFilled == true)
        #expect(s2.key == .gridSquare)

        // 3. JCC first, then manual GL edit -> does NOT clobber JCC or QTH, emits .none
        var s3 = LocationAutoFillState()
        _ = s3.userEditedJCC("1101", currentGL: "", currentQTH: "")
        let u3GL = s3.userEditedGridSquare("PM95vr", currentJCC: "1101", currentQTH: "神奈川県横浜市")
        #expect(s3.glAutoFilled == false)
        #expect(u3GL.lookupRequest == .none)
        #expect(u3GL.jccJcg == "1101")
        #expect(u3GL.qth == "神奈川県横浜市")
        // Subsequent JCC change updates tentative QTH while preserving manual GL
        let u3JCC = s3.userEditedJCC("110109", currentGL: "PM95vr", currentQTH: "神奈川県横浜市")
        #expect(u3JCC.lookupRequest == .none)
        #expect(u3JCC.gridSquare == "PM95vr")
        #expect(u3JCC.qth == "神奈川県横浜市港北区")
        #expect(s3.qthAutoFilled == true)

        // 4. GL first, then manual JCC edit -> updates tentative QTH while preserving manual GL
        var s4 = LocationAutoFillState()
        _ = s4.userEditedGridSquare("PM95tq", currentJCC: "", currentQTH: "")
        let u4 = s4.userEditedJCC("1101", currentGL: "PM95tq", currentQTH: "")
        #expect(s4.jccAutoFilled == false)
        #expect(s4.qthAutoFilled == true)
        #expect(u4.qth == "神奈川県横浜市")
        #expect(u4.gridSquare == "PM95tq")
        #expect(u4.lookupRequest == .none)

        // 5. Stale generation tokens are rejected
        var s5 = LocationAutoFillState()
        let u5a = s5.userEditedJCC("1101", currentGL: "", currentQTH: "")
        let u5b = s5.userEditedJCC("110109", currentGL: "", currentQTH: u5a.qth)
        guard case let .gridSquareFromJCC(oldGen, _, _, _) = u5a.lookupRequest,
              case let .gridSquareFromJCC(newGen, _, _, _) = u5b.lookupRequest else {
            Issue.record("Expected two gridSquareFromJCC requests")
            return
        }
        #expect(oldGen != newGen)
        #expect(s5.applyGridSquareLookupResult(generation: oldGen, resolvedGL: "PM95AA", currentGL: "") == nil)
        #expect(s5.applyGridSquareLookupResult(generation: newGen, resolvedGL: "PM95BB", currentGL: "") == "PM95BB")

        // 6. Clearing primary key clears only tentative auto-filled fields, keeping manual edits
        s5.userEditedQTH()
        let u5Clear = s5.userEditedJCC("", currentGL: "PM95BB", currentQTH: "神奈川県横浜市港北区（移動）")
        #expect(u5Clear.gridSquare == "")
        #expect(u5Clear.qth == "神奈川県横浜市港北区（移動）")
        #expect(s5.key == nil)

        // 7. formatPlacemarkQTH handles both JP and DX addresses
        let jpQTH = LocationAutoFillState.formatPlacemarkQTH(
            prefecture: "東京都",
            locality: "渋谷区",
            subAdministrativeArea: nil,
            subLocality: nil,
            country: "日本",
            isoCountryCode: "JP"
        )
        #expect(jpQTH == "東京都渋谷区")
        let dxQTH = LocationAutoFillState.formatPlacemarkQTH(
            prefecture: "CA",
            locality: "San Francisco",
            subAdministrativeArea: nil,
            subLocality: nil,
            country: "United States",
            isoCountryCode: "US"
        )
        #expect(dxQTH == "San Francisco, CA, United States")
    }

    @Test("Legacy HAMLogMac storage migration and APP_HAMLOGMAC_* ADIF tags remain compatible")
    func legacyMigrationAndADIFCompatibilityTests() throws {
        // 1. Legacy ADIF tags parse cleanly
        let legacyADIF = """
        <PROGRAMID:9>HAMLogMac <EOH>
        <CALL:6>JA1*YZ <QSO_DATE:8>20261201 <TIME_ON:4>1200 <BAND:4>70cm <MODE:2>FM <APP_HAMLOGMAC_AWARD:4>テスト藩 <APP_HAMLOGMAC_ELQSL_SENT:1>Y <APP_HAMLOGMAC_ELQSL_RCVD:1>R <EOR>
        """
        let parsed = ADIFParser.parse(string: legacyADIF).records
        #expect(parsed.count == 1)
        #expect(parsed[0].otherAward == "テスト藩")
        #expect(parsed[0].customEqslStatus == .sent)
        #expect(parsed[0].customEqslRcvdStatus == .pending)
        #expect(parsed[0].sourceApp == "HAMLogMac")

        // 2. Legacy storage migration copies DB + CardAssets and preserves legacy folder
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("QSLnoteMigration_\(UUID().uuidString)", isDirectory: true)
        let legacyDir = root.appendingPathComponent("HAMLogMac", isDirectory: true)
        let targetDir = root.appendingPathComponent("QSLnote", isDirectory: true)
        let legacyAssets = legacyDir.appendingPathComponent("CardAssets", isDirectory: true)
        defer { try? fm.removeItem(at: root) }

        try fm.createDirectory(at: legacyAssets, withIntermediateDirectories: true)
        try Data("legacy-db".utf8).write(to: legacyDir.appendingPathComponent("hamlog.sqlite"))
        try Data("asset-bytes".utf8).write(to: legacyAssets.appendingPathComponent("bg-test.png"))

        AppStoragePaths.migrateLegacyDataIfNeeded(from: legacyDir, to: targetDir)

        let migratedDB = targetDir.appendingPathComponent("qslnote.sqlite")
        let migratedAsset = targetDir.appendingPathComponent("CardAssets/bg-test.png")
        #expect(fm.fileExists(atPath: migratedDB.path))
        #expect((try Data(contentsOf: migratedDB)) == Data("legacy-db".utf8))
        #expect((try Data(contentsOf: migratedAsset)) == Data("asset-bytes".utf8))
        #expect(fm.fileExists(atPath: legacyDir.appendingPathComponent("hamlog.sqlite").path))

        // 3. Subsequent call is a no-op and does not overwrite existing target DB
        try Data("new-db".utf8).write(to: migratedDB)
        AppStoragePaths.migrateLegacyDataIfNeeded(from: legacyDir, to: targetDir)
        #expect((try Data(contentsOf: migratedDB)) == Data("new-db".utf8))
    }

    @Test("AwardReferenceCatalog parses CSV lines with quotes, commas, and CRLF")
    func awardCSVLineParsing() {
        let line = "\"JP-0001\",\"Park, \"\"Test\"\" Name\",\"1\",\"339\",\"JP-TK\",\"35.68\",\"139.76\",\"PM95vq\"\r"[...]
        let cols = AwardReferenceCatalog.parseCSVLine(line)
        #expect(cols.count == 8)
        #expect(cols[0] == "JP-0001")
        #expect(cols[1] == "Park, \"Test\" Name")
        #expect(cols[7] == "PM95vq")
    }

    @Test("AwardReferenceCatalog parses POTA all_parks_ext.csv with active filtering and grid fallback")
    func parsePOTACSVTest() {
        let csv = """
        "reference","name","active","entityId","locationDesc","latitude","longitude","grid"\r
        "JP-0001","Active Park, East","1","339","JP-13","35.6812","139.7671",""\r
        "JP-0002","Inactive Park","0","339","JP-13","35.6800","139.7600","PM95vq"\r
        "JP-0003","Zero Coord","1","339","JP-13","0","0",""\r
        "JP-0004","Kansai Park","1","339","JP-27","34.6937","135.5023","PM74sq"\r
        """
        let activeOnly = AwardReferenceCatalog.parsePOTACSV(csv, activeOnly: true)
        #expect(activeOnly.count == 2)
        #expect(activeOnly[0].reference == "JP-0001")
        #expect(activeOnly[0].name == "Active Park, East")
        #expect(activeOnly[0].gridSquare.count == 6)
        #expect(activeOnly[0].primaryWebURL?.absoluteString == "https://pota.app/#/park/JP-0001")
        #expect(activeOnly[0].secondaryWebURL == nil)

        let includeInactive = AwardReferenceCatalog.parsePOTACSV(csv, activeOnly: false)
        #expect(includeInactive.count == 3)
        #expect(includeInactive.contains(where: { $0.reference == "JP-0002" && !$0.isActive }))
    }

    @Test("AwardReferenceCatalog parses SOTA summitslist.csv skipping banner and handling Longitude before Latitude")
    func parseSOTACSVTest() {
        let csv = """
        SOTA Summits List (Date=30/12/2026)
        SummitCode,AssociationName,RegionName,SummitName,AltM,AltFt,GridRef1,GridRef2,Longitude,Latitude,Points,BonusPoints,ValidFrom,ValidTo,ActivationCount,ActivationDate,ActivationCall
        JA/TK-001,Japan,Tokyo,"Mt. Takao",599,1965,139.2437,35.6251,139.2437,35.6251,2,3,01/01/2015,31/12/2099,120,01/12/2026,JA1TEST
        JA/TK-099,Japan,Japan,"Expired Peak",500,1640,139.2000,35.6000,139.2000,35.6000,1,0,01/01/2015,31/12/2020,1,01/01/2016,JA1TEST
        """
        let refDate = RadioHelpers.parseADIFDateUTC("20261230")!
        let activeOnly = AwardReferenceCatalog.parseSOTACSV(csv, activeOnly: true, referenceDate: refDate)
        #expect(activeOnly.count == 1)
        let takao = activeOnly[0]
        #expect(takao.reference == "JA/TK-001")
        #expect(takao.region == "Japan / Tokyo")
        #expect(abs(takao.latitude - 35.6251) < 0.0001)
        #expect(abs(takao.longitude - 139.2437) < 0.0001)
        #expect(takao.altitudeMeters == 599)
        #expect(takao.points == 2)
        #expect(takao.bonusPoints == 3)
        #expect(takao.primaryWebURL?.absoluteString == "https://sotl.as/summits/JA/TK-001")
        #expect(takao.secondaryWebURL?.absoluteString == "https://www.sotadata.org.uk/en/summit/JA/TK-001")

        let all = AwardReferenceCatalog.parseSOTACSV(csv, activeOnly: false, referenceDate: refDate)
        #expect(all.count == 2)
        #expect(all[1].region == "Japan")
        #expect(all[1].isActive == false)
    }

    @Test("AwardReferenceCatalog.findNearby filters by radius, program, and keyword and sorts by distance")
    func findNearbyAwardsTest() {
        let items = [
            AwardReferenceItem(program: .pota, reference: "JP-0001", name: "Tokyo Central Park", region: "JP-13", latitude: 35.6812, longitude: 139.7671),
            AwardReferenceItem(program: .sota, reference: "JA/TK-001", name: "Mt. Takao", region: "Japan / Tokyo", latitude: 35.6251, longitude: 139.2437, altitudeMeters: 599, points: 2),
            AwardReferenceItem(program: .pota, reference: "JP-0004", name: "Osaka Castle Park", region: "JP-27", latitude: 34.6873, longitude: 135.5262)
        ]

        let nearTokyo = AwardReferenceCatalog.findNearby(
            items: items,
            latitude: 35.6812,
            longitude: 139.7671,
            radiusKm: 60
        )
        #expect(nearTokyo.map(\.item.reference) == ["JP-0001", "JA/TK-001"])
        #expect(nearTokyo[0].distanceKm < 0.1)
        #expect(nearTokyo[1].distanceKm > 40 && nearTokyo[1].distanceKm < 60)

        let sotaOnly = AwardReferenceCatalog.findNearby(
            items: items,
            latitude: 35.6812,
            longitude: 139.7671,
            radiusKm: 100,
            programFilter: .sota
        )
        #expect(sotaOnly.map(\.item.reference) == ["JA/TK-001"])

        let keywordUnlimited = AwardReferenceCatalog.findNearby(
            items: items,
            latitude: 35.6812,
            longitude: 139.7671,
            radiusKm: nil,
            searchQuery: "osaka"
        )
        #expect(keywordUnlimited.map(\.item.reference) == ["JP-0004"])
    }

    @Test("JCCJCGResolver parses official JARL JCC/KU/JCG lists and supports runtime install/reset")
    func parseAndInstallJARLListsTest() {
        let jccSample = """
        ＪＣＣリスト 2019.5.1現在
        北海道 01
          0101    Sapporo             札幌
        * 0199    OldCity             旧市      "Jan.1,2000"
        東 京  10
          100113  Shibuya             渋谷
        静岡 18
          1802    Hamamatsu           浜松
        """
        let kuSample = """
        浜松市(1802)
        180201※Naka            中        2023年12月31日以前
        180208  Chuo　　　　　　中央
        180209  Hamana　　　　　浜名
        """
        let jcgSample = """
        北海道  01
          01006   Abuta(Shiribeshi)   虻田(後志)
                  Nisekocho           ニセコ町
        * 01004   Atsuta              厚田       "Sep.30,2005"
                  IgnoredTown         無視町
        東  京  10
          10002   Nishitama           西多摩
                  Okutamamachi        奥多摩町
        """
        let parsed = JCCJCGResolver.parseJARLLists(jccText: jccSample, kuText: kuSample, jcgText: jcgSample)
        #expect(parsed.jccByPrefAndCity["北海道|札幌"] == "0101")
        #expect(parsed.jccByPrefAndCity["東京|渋谷"] == "100113")
        #expect(parsed.jccByPrefAndCity["北海道|旧市"] == nil)
        #expect(parsed.kuByCityAndWard["浜松|中央"] == "180208")
        #expect(parsed.kuByCityAndWard["浜松|中"] == nil)
        #expect(parsed.jcgByPrefAndGun["北海道|虻田"] == nil)
        #expect(parsed.jcgByPrefAndTown["北海道|ニセコ町"] == "01006")
        #expect(parsed.jcgByPrefAndTown["北海道|無視町"] == nil)
        #expect(parsed.jcgByPrefAndGun["東京|西多摩"] == "10002")
        #expect(parsed.jcgByPrefAndTown["東京|奥多摩町"] == "10002")

        // Runtime install & restore
        let originalCount = JCCJCGResolver.builtInCounts.cities
        JCCJCGResolver.installDownloadedDataset(parsed)
        defer { JCCJCGResolver.installDownloadedDataset(nil) }
        #expect(JCCJCGResolver.isUsingDownloadedDataset == true)
        #expect(JCCJCGResolver.builtInCounts.cities == 3)
        #expect(JCCJCGResolver.resolve(prefecture: "静岡県", locality: "浜松市中央区", subAdministrativeArea: nil) == "JCC 180208")
        JCCJCGResolver.installDownloadedDataset(nil)
        #expect(JCCJCGResolver.isUsingDownloadedDataset == false)
        #expect(JCCJCGResolver.builtInCounts.cities == originalCount)
    }

    @Test("LogbookAnalytics computes period KPIs, rankings, POTA/SOTA validity, awards, and contests")
    func logbookAnalyticsComprehensiveTest() {
        let refDate = RadioHelpers.parseADIFDateUTC("20261230", timeStr: "060000")! // Wed 2026-12-30 15:00 JST
        let sameDayEarlier = refDate.addingTimeInterval(-3600)
        let lastMonth = RadioHelpers.parseADIFDateUTC("20261115", timeStr: "020000")!
        let lastYear = RadioHelpers.parseADIFDateUTC("20251220", timeStr: "020000")!

        var qsos: [QSORecord] = []
        // 10 QSOs on same UTC day from JP-0001 (valid POTA activation) & 4 from JA/TK-001 (valid SOTA)
        for i in 0..<10 {
            qsos.append(QSORecord(
                callsign: i < 3 ? "JA1*AA/P" : "JA\(i % 9)*BB",
                qsoDateTime: sameDayEarlier.addingTimeInterval(Double(i * 60)),
                band: i < 5 ? "70cm" : "40m",
                mode: i < 5 ? "FM" : "CW",
                qth: i == 0 ? "東京都渋谷区" : "京都府京都市",
                gridSquare: i == 0 ? "PM95vq" : "PM75ta",
                jccJcg: i == 0 ? "JCC 100113" : "JCC 2201",
                myPotaRef: "JP-0001",
                theirPotaRef: i == 0 ? "JP-0004" : "",
                sotaRef: i == 1 ? "JA/YN-001" : "",
                mySotaRef: i < 4 ? "JA/TK-001" : "",
                contestId: i < 3 ? "TEST-2026" : "",
                srxString: i == 0 ? "10" : (i == 1 ? "22" : "10"),
                dxcc: i == 9 ? "291" : "339",
                country: i == 9 ? "USA" : "Japan",
                continent: i == 9 ? "NA" : "AS",
                ituZone: i == 9 ? "06" : "45",
                cqZone: i == 9 ? "03" : "25",
                iota: i == 0 ? "AS-007" : "",
                satName: i == 2 ? "SO-50" : "",
                otherAward: i == 0 ? "WCA JA-0100" : "",
                paperQslRcvd: i == 0,
                eqslRcvd: i == 1,
                lotwRcvd: i == 2
            ))
        }
        // Extra QSOs for month/year/all checks
        qsos.append(QSORecord(callsign: "W6*BC", qsoDateTime: lastMonth, band: "20m", mode: "FT8", dxcc: "291", country: "USA", continent: "NA"))
        qsos.append(QSORecord(callsign: "VK2*DE", qsoDateTime: lastYear, band: "15m", mode: "FT8", dxcc: "150", country: "Australia", continent: "OC"))

        let catalog: [String: AwardReferenceItem] = [
            "sota:JA/TK-001": AwardReferenceItem(program: .sota, reference: "JA/TK-001", name: "Mt. Takao", region: "Japan / Tokyo", latitude: 35.6251, longitude: 139.2437, altitudeMeters: 599, points: 2),
            "sota:JA/YN-001": AwardReferenceItem(program: .sota, reference: "JA/YN-001", name: "Mt. Fuji", region: "Japan / Yamanashi", latitude: 35.3606, longitude: 138.7274, altitudeMeters: 3776, points: 10)
        ]

        let report = LogbookAnalytics.compute(
            qsos: qsos,
            filter: AnalyticsFilter(period: .all, cfmCriteria: .any, timezone: .jst, referenceDate: refDate),
            awardCatalogByKey: catalog
        )

        #expect(report.overview.thisWeekQSOs == 10)
        #expect(report.overview.thisMonthQSOs == 10)
        #expect(report.overview.thisYearQSOs == 11)
        #expect(report.overview.filteredTotalQSOs == 12)
        #expect(report.overview.topCallsigns.first?.callsign == "JA1*AA")
        #expect(report.overview.topCallsigns.first?.qsoCount == 3)
        #expect(LogbookAnalytics.extractPrefix(forCallsign: "7K1*AA/P") == "7K1")
        #expect(LogbookAnalytics.extractPrefix(forCallsign: "W6*BC") == "W6")

        // Prefecture collision check: 東京都 must not count as 京都府
        let tokyoOnly = QSORecord(callsign: "JA1*ZZ", qth: "東京都八王子市", jccJcg: "")
        #expect(LogbookAnalytics.extractPrefectureCode(from: tokyoOnly) == "10")

        // POTA / SOTA validity & points enrichment
        #expect(report.potaSota.potaValidActivationCount == 1)
        #expect(report.potaSota.potaP2PCount == 1)
        #expect(report.potaSota.sotaValidActivationCount == 1)
        #expect(report.potaSota.sotaActivatorPointsTotal == 2)
        #expect(report.potaSota.sotaChaserPointsTotal == 10)
        #expect(report.potaSota.sotaS2SCount == 1)
        #expect(report.potaSota.otherAwardRows.count == 1)

        // Domestic / DX
        #expect(report.domestic.wajaWorkedCount == 2)
        #expect(report.domestic.jccWorkedCount == 2)
        #expect(report.domestic.jccConfirmedCount == 2)
        #expect(report.overview.grid4UniqueCount == 2)
        #expect(report.overview.grid6UniqueCount == 2)
        #expect(report.overview.grid4Counts.first?.label == "PM75")
        #expect(report.overview.grid4Counts.first?.count == 9)
        #expect(report.domestic.grid4Rows.count == 2)
        #expect(report.domestic.grid6Rows.count == 2)
        let pm95 = report.domestic.grid4Rows.first(where: { $0.grid == "PM95" })
        #expect(pm95?.qsoCount == 1)
        #expect(pm95?.confirmedCount == 1)
        #expect(pm95?.uniqueCallsigns == 1)
        #expect(pm95?.sampleQTH == "東京都渋谷区")
        #expect(pm95?.bands == ["70cm"])
        #expect(report.dx.wacWorkedCount == 3)
        #expect(report.dx.iotaWorkedCount == 1)
        #expect(report.dx.satelliteQSOs == 1)

        // Contest summary & CSV export
        #expect(report.contests.count == 1)
        let contest = report.contests[0]
        #expect(contest.contestId == "TEST-2026")
        #expect(contest.totalQSOs == 3)
        #expect(contest.duplicateCount == 2) // 3x JA1*AA on 70cm FM
        #expect(contest.multiplierCount == 2) // "10" and "22"

        let csv = LogbookAnalytics.exportContestCSV(qsos: Array(qsos.prefix(3)), timezone: .jst)
        #expect(csv.contains("ContestID"))
        #expect(csv.contains("TEST-2026"))
    }

    @Test("StationProfile backward-compatibly decodes missing lookupSettings and round-trips custom settings")
    func callsignLookupSettingsCompatibilityTest() throws {
        let legacyJSON = #"{"myCallsign":"JA1*LD"}"#.data(using: .utf8)!
        let decodedLegacy = try JSONDecoder().decode(StationProfile.self, from: legacyJSON)
        #expect(decodedLegacy.lookupSettings.enableQRZLookup == false)
        #expect(decodedLegacy.lookupSettings.enableHamQTHLookup == false)
        #expect(decodedLegacy.lookupSettings.enableMICJapanLookup == true)
        #expect(decodedLegacy.lookupSettings.showQRZWebButton == true)
        #expect(decodedLegacy.lookupSettings.lookupPriority == [.qrz, .hamQTH, .micJapan])

        var custom = StationProfile()
        custom.lookupSettings.enableQRZLookup = true
        custom.lookupSettings.qrzUsername = "JA1TEST"
        custom.lookupSettings.autoLookupOnCallsignCommit = true
        custom.lookupSettings.lookupPriority = [.hamQTH, .qrz, .micJapan]
        let encoded = try JSONEncoder().encode(custom)
        let decodedCustom = try JSONDecoder().decode(StationProfile.self, from: encoded)
        #expect(decodedCustom.lookupSettings == custom.lookupSettings)
    }

    @Test("CallsignLookupParsers handles QRZ XML, HamQTH XML, session invalidation, and entity unescaping")
    func qrzAndHamQTHParsersTest() {
        let qrzSessionXML = "<QRZDatabase><Session><Key>abc123key</Key></Session></QRZDatabase>"
        #expect(CallsignLookupParsers.parseQRZSessionResponse(qrzSessionXML).key == "abc123key")

        let qrzCallXML = """
        <QRZDatabase>
          <Callsign>
            <call>W6*BC</call>
            <fname>John &amp; Co.</fname>
            <name>Doe</name>
            <addr2>Los Angeles</addr2>
            <state>CA</state>
            <country>United States</country>
            <grid>DM04</grid>
            <dxcc>291</dxcc>
            <cqzone>3</cqzone>
            <ituzone>6</ituzone>
            <qslmgr>W6TEST</qslmgr>
            <lotw>1</lotw>
            <eqsl>0</eqsl>
          </Callsign>
          <Session><Key>abc123key</Key></Session>
        </QRZDatabase>
        """
        let qrzParsed = CallsignLookupParsers.parseQRZCallsignXML(qrzCallXML)
        #expect(qrzParsed.sessionInvalid == false)
        let qr = qrzParsed.result!
        #expect(qr.name == "John & Co. Doe")
        #expect(qr.qth == "Los Angeles, CA, United States")
        #expect(qr.gridSquare == "DM04")
        #expect(qr.dxcc == "291")
        #expect(qr.state == "CA")
        #expect(qr.qslVia == "W6TEST")
        #expect(qr.usesLoTW == true)
        #expect(qr.usesEQSL == false)

        let expiredXML = "<QRZDatabase><Session><Error>Session Timeout</Error></Session></QRZDatabase>"
        #expect(CallsignLookupParsers.parseQRZCallsignXML(expiredXML).sessionInvalid == true)

        let hqSessionXML = "<HamQTH><session><session_id>sid999</session_id></session></HamQTH>"
        #expect(CallsignLookupParsers.parseHamQTHSessionResponse(hqSessionXML).sessionID == "sid999")

        let hqCallXML = """
        <HamQTH>
          <search>
            <callsign>DL1TEST</callsign>
            <nick>Hans</nick>
            <qth>Munich</qth>
            <country>Germany</country>
            <grid>JN58td</grid>
            <adif>230</adif>
            <continent>EU</continent>
            <cq>14</cq>
            <itu>28</itu>
            <lotw>Y</lotw>
            <eqsl>Y</eqsl>
          </search>
        </HamQTH>
        """
        let hqRes = CallsignLookupParsers.parseHamQTHCallsignXML(hqCallXML).result!
        #expect(hqRes.name == "Hans")
        #expect(hqRes.dxcc == "230")
        #expect(hqRes.continent == "EU")
        #expect(hqRes.gridSquare == "JN58TD")
        #expect(hqRes.usesLoTW == true)
        #expect(hqRes.usesEQSL == true)

        let merged = CallsignLookupResult(sources: ["QRZ.com"], name: "Primary").merged(with: hqRes)
        #expect(merged.sources == ["QRZ.com", "HamQTH"])
        #expect(merged.name == "Primary")
        #expect(merged.dxcc == "230")
    }

    @Test("CallsignLookupParsers parses MIC Japan JSON (including radioEuipmentLocation typo) and resolves JCC")
    func micJapanParserTest() {
        let json = """
        {
          "musenInformation": { "totalCount": "1" },
          "musen": [
            {
              "listInfo": { "name": "テスト社団局", "tdfkCd": "東京都渋谷区", "licenseDate": "2025-04-01" },
              "detailInfo": { "radioEuipmentLocation": "東京都渋谷区1-2-3" }
            }
          ]
        }
        """.data(using: .utf8)!
        let res = CallsignLookupParsers.parseMICJapanJSON(json, requestedCallsign: "JA1*YZ")!
        #expect(res.qth == "東京都渋谷区")
        #expect(res.jccJcg == "JCC 100113")
        #expect(res.dxcc == "339")
        #expect(res.continent == "AS")
        #expect(res.name == "テスト社団局")
        #expect(CallsignLookupParsers.isPortableCallsign("JA1*YZ/1") == true)
        #expect(CallsignLookupParsers.isPortableCallsign("JA1*YZ") == false)
    }

    @Test("CallsignLookupParsers parses LoTW CSV, eQSL AG list, and cty.dat with exact & prefix overrides")
    func lotwEqslAndCTYParsersTest() {
        let lotwCSV = "CALLSIGN,LAST_UPLOAD\r\nJA1*YZ,2026-12-20 12:00:00\r\nW6*BC,2026-11-01 05:30:00\r\n"
        let lotw = CallsignLookupParsers.parseLoTWUserActivityCSV(lotwCSV)
        #expect(lotw["JA1*YZ"] == "2026-12-20")
        #expect(lotw["W6*BC"] == "2026-11-01")

        let eqslText = "JA1TEST\r\n# comment\r\nDL1TEST,2026-12-01\r\nBAD LINE WITH SPACES\r\n"
        let eqsl = CallsignLookupParsers.parseEQSLAGMemberList(eqslText)
        #expect(eqsl.contains("JA1TEST"))
        #expect(eqsl.contains("DL1TEST"))
        #expect(eqsl.count == 2)

        let ctySample = """
        Japan:                    25:  45:  AS:   35.69:  -139.69:    -9.0:  JA:
            JA,JH,=JD1TEST(27)[45]{AS};
        United States:            05:  08:  NA:   37.53:    77.45:     5.0:  K:
            K,W(3)[6];
        """
        let db = CallsignLookupParsers.parseCTYDat(ctySample)
        #expect(db.entityCount == 2)
        let ja = CallsignLookupParsers.lookupCTY(callsign: "JA1TEST/1", database: db)!
        #expect(ja.dxcc == "339")
        #expect(ja.cqZone == "25")
        let exact = CallsignLookupParsers.lookupCTY(callsign: "JD1TEST", database: db)!
        #expect(exact.cqZone == "27")
        let w6 = CallsignLookupParsers.lookupCTY(callsign: "W6TEST", database: db)!
        #expect(w6.dxcc == "291")
        #expect(w6.cqZone == "3")
        #expect(w6.ituZone == "6")
        #expect(CallsignLookupParsers.lookupCTY(callsign: "VK2TEST", database: .builtInFallback)?.dxcc == "150")
    }

    @Test("UITextSize enforces 3-step standard/large/extraLarge bounds and minimum readable point floor")
    func uiTextSizeScalingTest() {
        #expect(UITextSize.allCases == [.standard, .large, .extraLarge])
        #expect(UITextSize.standard.canDecrease == false)
        #expect(UITextSize.standard.decreased == .standard)
        #expect(UITextSize.standard.increased == .large)
        #expect(UITextSize.large.increased == .extraLarge)
        #expect(UITextSize.extraLarge.canIncrease == false)
        #expect(UITextSize.extraLarge.increased == .extraLarge)

        #expect(UITextSize.standard.scaledSize(9) == 9)
        #expect(UITextSize.large.scaledSize(9) >= 12.5)
        #expect(UITextSize.extraLarge.scaledSize(9) >= 14.5)
        #expect(UITextSize.large.scaledSize(40) > 40)
        #expect(UITextSize.extraLarge.scaledSize(40) > UITextSize.large.scaledSize(40))
    }

    @Test("WSJTXUDPParser decodes Heartbeat, Status, QSO Logged (Type 5), Logged ADIF (Type 12), and deduplicates")
    func wsjtxUDPParserTest() throws {
        // Backward-compatible StationProfile decoding for wsjtxSettings
        let legacyJSON = #"{"myCallsign":"JA1TEST"}"#.data(using: .utf8)!
        let decodedLegacy = try JSONDecoder().decode(StationProfile.self, from: legacyJSON)
        #expect(decodedLegacy.wsjtxSettings.enabled == false)
        #expect(decodedLegacy.wsjtxSettings.udpPort == 2237)

        func appendUInt32(_ d: inout Data, _ v: UInt32) {
            var be = v.bigEndian
            withUnsafeBytes(of: &be) { d.append(contentsOf: $0) }
        }
        func appendInt32(_ d: inout Data, _ v: Int32) {
            var be = v.bigEndian
            withUnsafeBytes(of: &be) { d.append(contentsOf: $0) }
        }
        func appendUInt64(_ d: inout Data, _ v: UInt64) {
            var be = v.bigEndian
            withUnsafeBytes(of: &be) { d.append(contentsOf: $0) }
        }
        func appendInt64(_ d: inout Data, _ v: Int64) {
            var be = v.bigEndian
            withUnsafeBytes(of: &be) { d.append(contentsOf: $0) }
        }
        func appendBool(_ d: inout Data, _ v: Bool) {
            d.append(v ? 1 : 0)
        }
        func appendUTF8(_ d: inout Data, _ s: String) {
            let bytes = Array(s.utf8)
            appendUInt32(&d, UInt32(bytes.count))
            d.append(contentsOf: bytes)
        }
        func appendQDateTimeUTC(_ d: inout Data, jd: Int64, ms: UInt32) {
            appendInt64(&d, jd)
            appendUInt32(&d, ms)
            d.append(1) // UTC
        }
        func makeHeader(type: UInt32, id: String) -> Data {
            var d = Data()
            appendUInt32(&d, WSJTXUDPParser.magicNumber)
            appendUInt32(&d, 2) // schema
            appendUInt32(&d, type)
            appendUTF8(&d, id)
            return d
        }

        // Type 0: Heartbeat
        var hb = makeHeader(type: 0, id: "WSJT-X")
        appendUInt32(&hb, 3)
        appendUTF8(&hb, "2.7.0")
        appendUTF8(&hb, "rc1")
        if case let .heartbeat(cid, ver) = WSJTXUDPParser.parse(datagram: hb) {
            #expect(cid == "WSJT-X")
            #expect(ver == "2.7.0")
        } else {
            Issue.record("Expected heartbeat")
        }

        // Type 1: Status
        var st = makeHeader(type: 1, id: "WSJT-X")
        appendUInt64(&st, 7_074_000)
        appendUTF8(&st, "FT8")
        appendUTF8(&st, "W6TEST")
        appendUTF8(&st, "-10")
        appendUTF8(&st, "FT8")
        appendBool(&st, true)
        appendBool(&st, false)
        appendBool(&st, true)
        appendUInt32(&st, 1500)
        appendUInt32(&st, 1500)
        appendUTF8(&st, "JA1TEST")
        appendUTF8(&st, "PM95")
        appendUTF8(&st, "CM87")
        if case let .status(info) = WSJTXUDPParser.parse(datagram: st) {
            #expect(abs(info.frequencyMHz - 7.074) < 0.0001)
            #expect(info.mode == "FT8")
            #expect(info.dxCall == "W6TEST")
            #expect(info.decoding == true)
        } else {
            Issue.record("Expected status")
        }

        // Type 5: QSO Logged (FT4 -> MFSK/FT4)
        let jd20261231: Int64 = 2_461_406 // 2026-12-31 UTC
        var ql = makeHeader(type: 5, id: "WSJT-X")
        appendQDateTimeUTC(&ql, jd: jd20261231, ms: 3_660_000) // off 01:01:00
        appendUTF8(&ql, "W6TEST")
        appendUTF8(&ql, "CM87")
        appendUInt64(&ql, 14_081_500)
        appendUTF8(&ql, "FT4")
        appendUTF8(&ql, "-5")
        appendUTF8(&ql, "3")
        appendUTF8(&ql, "50W")
        appendUTF8(&ql, "Nice signal")
        appendUTF8(&ql, "Alex")
        appendQDateTimeUTC(&ql, jd: jd20261231, ms: 3_600_000) // on 01:00:00
        appendUTF8(&ql, "JA1TEST")
        appendUTF8(&ql, "JA1TEST")
        appendUTF8(&ql, "PM95VQ")
        appendUTF8(&ql, "")
        appendUTF8(&ql, "")

        guard case let .qsoLogged(_, rec5) = WSJTXUDPParser.parse(datagram: ql) else {
            Issue.record("Expected qsoLogged")
            return
        }
        #expect(rec5.callsign == "W6TEST")
        #expect(rec5.band == "20m")
        #expect(rec5.mode == "MFSK")
        #expect(rec5.submode == "FT4")
        #expect(rec5.rstSent == "-05")
        #expect(rec5.rstRcvd == "+03")
        #expect(rec5.txPowerWatts == 50)
        #expect(rec5.operatorName == "Alex")
        #expect(rec5.myGridSquare == "PM95VQ")

        // Type 12: Logged ADIF (matching record)
        let adifStr = "<call:6>W6TEST <gridsquare:4>CM87 <mode:4>MFSK <submode:3>FT4 <band:3>20m <qso_date:8>20261231 <time_on:6>010000 <rst_sent:3>-05 <rst_rcvd:3>+03 <comment:11>Nice signal <eor>"
        var adifPkt = makeHeader(type: 12, id: "WSJT-X")
        appendUTF8(&adifPkt, adifStr)
        guard case let .loggedADIF(_, recs12) = WSJTXUDPParser.parse(datagram: adifPkt) else {
            Issue.record("Expected loggedADIF")
            return
        }
        #expect(recs12.count == 1)
        #expect(recs12[0].callsign == "W6TEST")

        // Back-to-back dedup check via QSOImportMerger
        let plan = QSOImportMerger.analyze(existing: [rec5], incoming: recs12)
        #expect(plan.newRecords.isEmpty)

        // Plain-text ADIF fallback
        let rawADIF = adifStr.data(using: .utf8)!
        if case let .loggedADIF(cid, recs) = WSJTXUDPParser.parse(datagram: rawADIF) {
            #expect(cid == "UDP-ADIF")
            #expect(recs.count == 1)
        } else {
            Issue.record("Expected plain-text ADIF fallback")
        }
    }

    @Test("QSLCardRenderer exports valid PNG data at 150/300 DPI and sanitizes callsign filenames")
    func qslCardPNGExportTest() {
        #if os(macOS)
        let station = StationProfile(myCallsign: "JA1TEST", myGridSquare: "PM95VQ", displayTimezone: .utc)
        let qsoDate = RadioHelpers.parseADIFDateUTC("20270102", timeStr: "080000")!
        let qso = QSORecord(callsign: "JA1*AA/1", qsoDateTime: qsoDate, band: "70cm", mode: "FM", rstSent: "59", rstRcvd: "59")
        let page = QSLCardPrintPage(targetCallsign: "JA1*AA/1", qsos: [qso])

        let png300 = QSLCardRenderer.renderPNGData(
            template: .jarlStandard,
            qsos: [qso],
            station: station,
            dpi: 300,
            includeCropMarks: false
        )
        let png150 = QSLCardRenderer.renderPNGData(
            template: .jarlStandard,
            qsos: [qso],
            station: station,
            dpi: 150,
            includeCropMarks: false
        )
        #expect(png300 != nil)
        #expect(png150 != nil)

        if let data = png300 {
            let signature: [UInt8] = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]
            #expect(Array(data.prefix(8)) == signature)
            let rep = NSBitmapImageRep(data: data)
            #expect(rep != nil)
            if let rep {
                // JARL standard landscape: 140 x 90 mm at 300 DPI ~= 1654 x 1063 px
                #expect(abs(rep.pixelsWide - 1654) <= 2)
                #expect(abs(rep.pixelsHigh - 1063) <= 2)
            }
        }
        if let data = png150, let rep = NSBitmapImageRep(data: data) {
            // 140 x 90 mm at 150 DPI ~= 827 x 531 px
            #expect(abs(rep.pixelsWide - 827) <= 2)
            #expect(abs(rep.pixelsHigh - 531) <= 2)
        }

        let singleName = QSLCardRenderer.pngFilename(for: page, index: nil, timezone: .utc)
        #expect(singleName == "QSL_JA1_AA-1_20270102.png")
        #expect(!singleName.contains("/"))
        #expect(!singleName.contains("*"))

        let batchName = QSLCardRenderer.pngFilename(for: page, index: 3, timezone: .utc)
        #expect(batchName == "003_QSL_JA1_AA-1_20270102.png")
        #endif
    }

    @Test("JARLContestExporter generates R2.1 electronic log, NYP 20-station stats, and valid A4 PDFs")
    func jarlContestExporterTest() {
        let interval = JARLContestExporter.nypDateInterval(year: 2027)
        let cal = { () -> Calendar in
            var c = Calendar(identifier: .gregorian)
            c.timeZone = TimeZone(identifier: "Asia/Tokyo")!
            return c
        }()
        #expect(cal.component(.month, from: interval.start) == 1)
        #expect(cal.component(.day, from: interval.start) == 2)
        #expect(cal.component(.hour, from: interval.start) == 9)
        #expect(cal.component(.day, from: interval.end) == 7)
        #expect(cal.component(.hour, from: interval.end) == 21)

        // 20 unique NYP stations + 1 duplicate
        var nypQSOs: [QSORecord] = []
        for i in 0..<20 {
            nypQSOs.append(QSORecord(
                callsign: "JA1T\(String(format: "%02d", i))",
                qsoDateTime: interval.start.addingTimeInterval(Double(i * 60)),
                band: "40m",
                mode: "SSB",
                rstSent: "59",
                rstRcvd: "59",
                operatorName: "太郎\(i)"
            ))
        }
        nypQSOs.append(QSORecord(
            callsign: "JA1T00",
            qsoDateTime: interval.start.addingTimeInterval(3600),
            band: "70cm",
            mode: "FM",
            rstSent: "59",
            rstRcvd: "59",
            operatorName: "太郎0"
        ))

        let nypInfo = JARLContestSubmissionInfo(
            preset: .nyp,
            contestName: "QSOパーティ",
            categoryCode: "30",
            callsign: "JA1TEST",
            name: "テスト太郎",
            sentOperatorNameOrNumber: "テスト",
            address: "〒100-0001 東京都千代田区1-1",
            tel: "03-0000-0000",
            email: "test@example.com",
            maxPowerWatts: "50",
            submissionDate: interval.end
        )

        let nypReport = JARLContestExporter.compile(qsos: nypQSOs, info: nypInfo)
        #expect(nypReport.totalQSOs == 21)
        #expect(nypReport.validQSOs == 20)
        #expect(nypReport.duplicateCount == 1)
        #expect(nypReport.totalScore == 20)
        #expect(nypReport.warnings.isEmpty)

        let elog = JARLContestExporter.generateElectronicLog(report: nypReport, info: nypInfo)
        #expect(elog.contains("<SUMMARYSHEET VERSION=R2.1>"))
        #expect(elog.contains("<CONTESTNAME>QSOパーティ</CONTESTNAME>"))
        #expect(elog.contains("<CATEGORYCODE>30</CATEGORYCODE>"))
        #expect(elog.contains("<TOTALSCORE>20</TOTALSCORE>"))
        #expect(elog.contains("<OATH>"))
        #expect(elog.contains("</SUMMARYSHEET>"))
        #expect(elog.contains("<LOGSHEET TYPE=\"QSLnote\">"))
        #expect(elog.contains("</LOGSHEET>"))
        #expect(elog.contains("2027-01-02"))

        // General contest scoring & band mapping (ALL JA)
        let jaQSOs = [
            QSORecord(callsign: "JA1AAA", qsoDateTime: interval.start, band: "40m", mode: "CW", rstSent: "599", rstRcvd: "599", stxString: "10M", srxString: "10L"),
            QSORecord(callsign: "JA2BBB", qsoDateTime: interval.start.addingTimeInterval(60), band: "70cm", mode: "FM", rstSent: "59", rstRcvd: "59", stxString: "10M", srxString: "20M")
        ]
        var jaInfo = nypInfo
        jaInfo.preset = .allJA
        jaInfo.contestName = "ALL JAコンテスト"
        jaInfo.categoryCode = "XMA"
        #expect(nypInfo.resolvedCategoryName == "アマチュア局")
        #expect(JARLContestPreset.allJA.resolvedCategoryName(for: "XMA") == "電信電話オールバンド")

        let jaReport = JARLContestExporter.compile(qsos: jaQSOs, info: jaInfo)
        #expect(jaReport.rows[0].bandLabel == "7")
        #expect(jaReport.rows[0].multiplier == "10")
        #expect(jaReport.rows[1].bandLabel == "430")
        #expect(jaReport.totalPoints == 2)
        #expect(jaReport.totalMultipliers == 2)
        #expect(jaReport.totalScore == 4)

        #if os(macOS)
        #expect(JARLContestDocumentRenderer.rowsPerLogPage == 50)
        // 21 rows -> 1 log page (combined = 2 pages)
        #expect(JARLContestDocumentRenderer.pageCount(report: nypReport, kind: .summaryOnly) == 1)
        #expect(JARLContestDocumentRenderer.pageCount(report: nypReport, kind: .logSheetOnly) == 1)
        #expect(JARLContestDocumentRenderer.pageCount(report: nypReport, kind: .combined) == 2)

        // 55 rows -> 2 log pages; combined -> 1 + 2 = 3 pages
        var manyQSOs = nypQSOs
        for i in 0..<34 {
            manyQSOs.append(QSORecord(
                callsign: "JA2M\(String(format: "%02d", i))",
                qsoDateTime: interval.start.addingTimeInterval(Double(7200 + i * 60)),
                band: "2m",
                mode: "FM",
                operatorName: "花子\(i)"
            ))
        }
        let manyReport = JARLContestExporter.compile(qsos: manyQSOs, info: nypInfo)
        #expect(JARLContestDocumentRenderer.pageCount(report: manyReport, kind: .summaryOnly) == 1)
        #expect(JARLContestDocumentRenderer.pageCount(report: manyReport, kind: .logSheetOnly) == 2)
        #expect(JARLContestDocumentRenderer.pageCount(report: manyReport, kind: .combined) == 3)

        let pdfData = JARLContestDocumentRenderer.renderPDFData(report: manyReport, info: nypInfo, kind: .combined)
        #expect(pdfData.count > 1000)
        #expect(String(data: pdfData.prefix(5), encoding: .ascii) == "%PDF-")

        // Field Day / ALL JA summary & log sheet render cleanly with extended official fields
        var fdInfo = jaInfo
        fdInfo.preset = .fieldDay
        fdInfo.contestName = "第69回 フィールドデーコンテスト"
        fdInfo.categoryCode = "XMA"
        fdInfo.licenseClass = "第3級アマチュア無線技士"
        fdInfo.powerMeasurementKind = .measured
        fdInfo.fdCoefficient = "2"
        fdInfo.powerSupply = "ポータブル電源 (LiFePO4 1024Wh)"
        fdInfo.opPlace = "神奈川県足柄上郡山北町 (JCG 11002)"
        fdInfo.regClubNumber = "10-1-123"
        fdInfo.regClubName = "テスト無線クラブ"
        fdInfo.equipment = "IC-705 (10W) / 7MHz V型ダイポール, 430MHz 5エレ八木"
        fdInfo.comments = "コンディション良好で楽しく運用できました。マルチオペ試験運用。"
        fdInfo.multiOpList = "JA1OP1, JA1OP2"
        fdInfo.useUTC = true
        let fdReport = JARLContestExporter.compile(qsos: jaQSOs, info: fdInfo)
        let fdPDF = JARLContestDocumentRenderer.renderPDFData(report: fdReport, info: fdInfo, kind: .combined)
        #expect(fdPDF.count > 1000)
        #expect(String(data: fdPDF.prefix(5), encoding: .ascii) == "%PDF-")
        #endif
    }

    @Test("JARLContestNumberCatalog parses shicho-list.txt, computes power letters H/M/L/P, infers area codes, and builds portable/contest numbers")
    func jarlContestNumberCatalogTest() {
        defer { JARLContestNumberCatalog.installDownloadedDataset(nil) }

        let builtIn = JARLContestNumberCatalog.builtInDataset
        // 14 Hokkaido + 46 prefectures (02..47) + Ogasawara (48) = 61 entries
        #expect(builtIn.entries.count == 61)
        #expect(builtIn.notes.count == 3)
        #expect(builtIn.entries.contains { $0.code == "01" } == false)
        #expect(builtIn.entries.contains { $0.code == "10" && $0.nameKanji == "東京都" })
        #expect(builtIn.entries.contains { $0.code == "48" && $0.nameKanji == "小笠原" })
        #expect(builtIn.entries.contains { $0.code == "106" && $0.nameKanji == "石狩" })

        // Power code rules (ALL JA / ACAG max100W vs 6m&Down vs Field Day max50W)
        #expect(JARLContestNumberCatalog.powerCode(watts: 5, band: "40m") == .p)
        #expect(JARLContestNumberCatalog.powerCode(watts: 5.1, band: "40m") == .l)
        #expect(JARLContestNumberCatalog.powerCode(watts: 10, band: "40m") == .l)
        #expect(JARLContestNumberCatalog.powerCode(watts: 10.1, band: "40m") == .m)
        #expect(JARLContestNumberCatalog.powerCode(watts: 20, band: "40m") == .m)
        #expect(JARLContestNumberCatalog.powerCode(watts: 100, band: "40m") == .m)
        #expect(JARLContestNumberCatalog.powerCode(watts: 101, band: "40m") == .h)
        #expect(JARLContestNumberCatalog.powerCode(watts: 20, band: "2m") == .l)
        #expect(JARLContestNumberCatalog.powerCode(watts: 20, band: "70cm") == .l)
        #expect(JARLContestNumberCatalog.powerCode(watts: 20.1, band: "2m") == .m)
        #expect(JARLContestNumberCatalog.powerCode(watts: 50, band: "70cm") == .m)
        #expect(JARLContestNumberCatalog.powerCode(watts: 100, band: "70cm") == .m)
        #expect(JARLContestNumberCatalog.powerCode(watts: 100.1, band: "70cm") == .h)
        // 6m AND DOWN scheme (20W boundary across all bands)
        #expect(JARLContestNumberCatalog.powerCode(watts: 20, band: "23cm", scheme: .max100W_vhf20W) == .l)
        #expect(JARLContestNumberCatalog.powerCode(watts: 100, band: "23cm", scheme: .max100W_vhf20W) == .m)
        #expect(JARLContestNumberCatalog.powerCode(watts: 101, band: "23cm", scheme: .max100W_vhf20W) == .h)
        // Field Day scheme (max 50W, no H)
        #expect(JARLContestNumberCatalog.powerCode(watts: 50, band: "40m", scheme: .fieldDayMax50W) == .m)
        #expect(JARLContestNumberCatalog.powerCode(watts: 10, band: "40m", scheme: .fieldDayMax50W) == .l)
        #expect(JARLContestNumberCatalog.powerCode(watts: 20, band: "2m", scheme: .fieldDayMax50W) == .l)
        #expect(JARLContestNumberCatalog.extractJCCJCGDigits("JCC 100116") == "100116")

        // Official example: 59 + Tokyo 10 + 10W phone -> 5910L
        #expect(JARLContestNumberCatalog.buildContestNumber(rst: "59", areaCode: "10", watts: 10, band: "40m") == "5910L")
        #expect(JARLContestNumberCatalog.buildContestNumber(rst: "59", areaCode: "10", watts: 20, band: "2m") == "5910L")
        #expect(JARLContestNumberCatalog.buildContestNumber(rst: "59", areaCode: "10", watts: 20, band: "40m") == "5910M")

        // Area inference
        #expect(JARLContestNumberCatalog.inferAreaCode(fromJCCJCG: "JCC 1001", qth: "東京都千代田区") == "10")
        #expect(JARLContestNumberCatalog.inferAreaCode(fromJCCJCG: "JCC 0101", qth: "北海道札幌市中央区") == "106")
        #expect(JARLContestNumberCatalog.inferAreaCode(fromJCCJCG: "JCG 10003", qth: "東京都小笠原村") == "48")
        #expect(JARLContestNumberCatalog.inferAreaCode(fromJCCJCG: "JCC 1101", qth: "神奈川県横浜市") == "11")

        // Portable example (Note 2)
        let ex0 = JARLContestNumberCatalog.portableExample(baseCallsign: "JA1RL/1", areaCode: "08")
        #expect(ex0.callArea == 0)
        #expect(ex0.cwDisplay == "JA1RL/φ")
        #expect(ex0.phoneDisplay == "JA1RLポータブルφ")

        // Search aliases
        #expect(JARLContestNumberCatalog.search(query: "札幌").contains { $0.code == "106" })
        #expect(JARLContestNumberCatalog.search(query: "Ogasawara").contains { $0.code == "48" })

        // Parse custom CRLF text & runtime override
        let customText = "北海道(01)\r\n  106 Ishikari 石狩\r\n東京都（10）\r\n※テスト注記\r\n"
        let parsed = JARLContestNumberCatalog.parseShichoList(customText, updatedAt: Date())
        #expect(parsed.entries.count == 2)
        #expect(parsed.notes == ["※テスト注記"])
        JARLContestNumberCatalog.installDownloadedDataset(parsed)
        #expect(JARLContestNumberCatalog.isUsingDownloadedDataset == true)
        #expect(JARLContestNumberCatalog.currentEntries.count == 2)
        JARLContestNumberCatalog.installDownloadedDataset(nil)
        #expect(JARLContestNumberCatalog.isUsingDownloadedDataset == false)
        #expect(JARLContestNumberCatalog.currentEntries.count == 61)
    }

    @Test("JARLContestExporter computes official 2026/2027 JARL and IARU contest schedules and decodes legacy allAsianDX")
    func jarlContestSchedulesAndLegacyDecodeTest() throws {
        var jstCal = Calendar(identifier: .gregorian)
        jstCal.timeZone = TimeZone(identifier: "Asia/Tokyo")!
        var utcCal = Calendar(identifier: .gregorian)
        utcCal.timeZone = TimeZone(secondsFromGMT: 0)!

        func check(_ preset: JARLContestPreset, year: Int, cal: Calendar, sm: Int, sd: Int, sh: Int, em: Int, ed: Int, eh: Int) {
            let interval = JARLContestExporter.contestDateInterval(for: preset, year: year)
            #expect(interval != nil)
            guard let interval else { return }
            #expect(cal.component(.month, from: interval.start) == sm)
            #expect(cal.component(.day, from: interval.start) == sd)
            #expect(cal.component(.hour, from: interval.start) == sh)
            #expect(cal.component(.month, from: interval.end) == em)
            #expect(cal.component(.day, from: interval.end) == ed)
            #expect(cal.component(.hour, from: interval.end) == eh)
        }

        // Exact dates from https://www.jarl.org/Japanese/1_Tanoshimo/1-1_Contest/index.html
        check(.allJA, year: 2026, cal: jstCal, sm: 4, sd: 25, sh: 21, em: 4, ed: 26, eh: 21)
        check(.allAsianDXCW, year: 2026, cal: utcCal, sm: 6, sd: 20, sh: 0, em: 6, ed: 21, eh: 23)
        check(.sixMeterAndDown, year: 2026, cal: jstCal, sm: 7, sd: 4, sh: 21, em: 7, ed: 5, eh: 15)
        check(.fieldDay, year: 2026, cal: jstCal, sm: 8, sd: 1, sh: 21, em: 8, ed: 2, eh: 15)
        check(.allAsianDXPhone, year: 2026, cal: utcCal, sm: 9, sd: 5, sh: 0, em: 9, ed: 6, eh: 23)
        check(.acag, year: 2026, cal: jstCal, sm: 10, sd: 10, sh: 21, em: 10, ed: 11, eh: 21)
        check(.worldWideRTTY, year: 2026, cal: utcCal, sm: 10, sd: 17, sh: 0, em: 10, ed: 18, eh: 23)
        check(.nyp, year: 2027, cal: jstCal, sm: 1, sd: 2, sh: 9, em: 1, ed: 7, eh: 21)
        check(.iaruHF, year: 2027, cal: utcCal, sm: 7, sd: 10, sh: 12, em: 7, ed: 11, eh: 12)
        #expect(JARLContestExporter.contestDateInterval(for: .custom, year: 2027) == nil)

        // Legacy preset rawValue decoding
        let legacyDecoded = try JSONDecoder().decode(JARLContestPreset.self, from: Data(#""allAsianDX""#.utf8))
        #expect(legacyDecoded == .allAsianDXCW)

        // Timeless seasonal labels present on every preset
        for preset in JARLContestPreset.allCases {
            #expect(!preset.seasonalSummary.isEmpty)
        }

        // Dynamic future-year calculation (2028) still works cleanly
        #expect(JARLContestExporter.contestDateInterval(for: .allJA, year: 2028) != nil)
        #expect(JARLContestExporter.contestDateInterval(for: .acag, year: 2028) != nil)

        // annualContestSummaries groups QSOs into the 9 registered contests
        let nyp2027 = JARLContestExporter.contestDateInterval(for: .nyp, year: 2027)!
        let allJA2027 = JARLContestExporter.contestDateInterval(for: .allJA, year: 2027)!
        var sampleQSOs: [QSORecord] = []
        for i in 0..<20 {
            sampleQSOs.append(QSORecord(
                callsign: "JA1S\(String(format: "%02d", i))",
                qsoDateTime: nyp2027.start.addingTimeInterval(Double(i * 60)),
                band: "40m",
                mode: "SSB"
            ))
        }
        sampleQSOs.append(QSORecord(
            callsign: "JA2TEST",
            qsoDateTime: allJA2027.start.addingTimeInterval(120),
            band: "15m",
            mode: "CW"
        ))
        let summaries = JARLContestExporter.annualContestSummaries(qsos: sampleQSOs, year: 2027)
        #expect(summaries.count == 9)
        let nypStat = try #require(summaries.first { $0.preset == .nyp })
        #expect(nypStat.validQSOs == 20)
        #expect(nypStat.nypAchieved == true)
        #expect(nypStat.bandSummaryText == "7:20")
        let allJAStat = try #require(summaries.first { $0.preset == .allJA })
        #expect(allJAStat.validQSOs == 1)
        #expect(allJAStat.bandSummaryText == "21:1")
    }
}
