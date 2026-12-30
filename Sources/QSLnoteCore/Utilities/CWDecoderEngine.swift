import Foundation

public enum CWMorseMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case international
    case wabun

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .international: return "欧文 (ITU)"
        case .wabun: return "和文 (カナ)"
        }
    }
}

/// Pure Swift Goertzel-based CW (Morse) decoder supporting International and Wabun Morse.
public final class CWDecoderEngine: @unchecked Sendable {
    public struct FrameSnapshot: Sendable, Equatable {
        public let signalLevel: Double
        public let isToneActive: Bool
        public let detectedPeakHz: Double
        public let estimatedWPM: Double
        public let currentSymbols: String
        public let decodedText: String
    }

    public static let internationalTable: [String: String] = [
        ".-": "A", "-...": "B", "-.-.": "C", "-..": "D", ".": "E",
        "..-.": "F", "--.": "G", "....": "H", "..": "I", ".---": "J",
        "-.-": "K", ".-..": "L", "--": "M", "-.": "N", "---": "O",
        ".--.": "P", "--.-": "Q", ".-.": "R", "...": "S", "-": "T",
        "..-": "U", "...-": "V", ".--": "W", "-..-": "X", "-.--": "Y", "--..": "Z",
        "-----": "0", ".----": "1", "..---": "2", "...--": "3", "....-": "4",
        ".....": "5", "-....": "6", "--...": "7", "---..": "8", "----.": "9",
        "-..-.": "/", "..--..": "?", ".-.-.-": ".", "--..--": ",",
        "-...-": "=", ".-.-.": "+", "-....-": "-", ".--.-.": "@",
        "...-.-": "<SK>", "-.--.": "(", "-.--.-": ")"
    ]

    public static let wabunTable: [String: String] = [
        ".-": "イ", ".-.-": "ロ", "-...": "ハ", "-.-.": "ニ", "-..": "ホ",
        ".": "ヘ", "..-..": "ト", "..-.": "チ", "--.": "リ", "....": "ヌ",
        "-.--.": "ル", ".---": "ヲ", "-.-": "ワ", ".-..": "カ", "--": "ヨ",
        "-.": "タ", "---": "レ", "---.": "ソ", ".--.": "ツ", "--.-": "ネ",
        ".-.": "ナ", "...": "ラ", "-": "ム", "..-": "ウ", ".-..-": "ヰ",
        "..--": "ノ", ".-...": "オ", "...-": "ク", ".--": "ヤ", "-..-": "マ",
        "-.--": "ケ", "--..": "フ", "----": "コ", "-.---": "エ", ".-.--": "テ",
        "--.--": "ア", "-.-.-": "サ", "-.-..": "キ", "-..--": "ユ", "-...-": "メ",
        "..-.-": "ミ", "--.-.": "シ", ".--..": "ヱ", "--..-": "ヒ", "-..-.": "モ",
        ".---.": "セ", "---.-": "ス", ".-.-.": "ン",
        "..": "゛", "..--.": "゜", ".--.-": "ー",
        "-..---": "ホレ", "...-.": "ラタ"
    ]

    public var mode: CWMorseMode = .international
    public var targetFrequencyHz: Double = 700.0
    public var sensitivity: Double = 0.55 // 0.1 ... 1.0
    public var initialWPM: Double = 15.0 {
        didSet {
            if !hasTimingLock {
                dotDurationSec = 1.2 / max(5.0, min(45.0, initialWPM))
            }
        }
    }

    private var pendingSamples: [Float] = []
    private var noiseFloor: Double = 0.005
    private var signalPeak: Double = 0.05
    private var isToneActive: Bool = false
    private var stateDurationSec: Double = 0.0
    private var dotDurationSec: Double = 1.2 / 15.0
    private var hasTimingLock: Bool = false
    private var currentSymbols: String = ""
    private var decodedText: String = ""
    private var lastPeakHz: Double = 700.0
    private var frameCounter: Int = 0
    private var lastSignalLevel: Double = 0.0
    private var charCommittedInGap: Bool = false
    private var wordSpaceCommittedInGap: Bool = false

    public init(
        mode: CWMorseMode = .international,
        targetFrequencyHz: Double = 700.0,
        sensitivity: Double = 0.55,
        initialWPM: Double = 15.0
    ) {
        self.mode = mode
        self.targetFrequencyHz = targetFrequencyHz
        self.sensitivity = sensitivity
        self.initialWPM = initialWPM
        self.dotDurationSec = 1.2 / max(5.0, min(45.0, initialWPM))
    }

    public func reset() {
        pendingSamples.removeAll(keepingCapacity: true)
        noiseFloor = 0.005
        signalPeak = 0.05
        isToneActive = false
        stateDurationSec = 0.0
        dotDurationSec = 1.2 / max(5.0, min(45.0, initialWPM))
        hasTimingLock = false
        currentSymbols = ""
        decodedText = ""
        lastPeakHz = targetFrequencyHz
        frameCounter = 0
        lastSignalLevel = 0.0
        charCommittedInGap = false
        wordSpaceCommittedInGap = false
    }

    public func process(samples: [Float], sampleRate: Double) -> FrameSnapshot {
        guard sampleRate > 0 else { return currentSnapshot() }
        pendingSamples.append(contentsOf: samples)

        let frameSize = max(64, Int((sampleRate * 0.010).rounded())) // 10ms analysis frame
        let frameSec = Double(frameSize) / sampleRate

        while pendingSamples.count >= frameSize {
            let chunk = Array(pendingSamples.prefix(frameSize))
            pendingSamples.removeFirst(frameSize)
            processFrame(chunk, sampleRate: sampleRate, frameSec: frameSec)
        }

        return currentSnapshot()
    }

    public func flush() -> FrameSnapshot {
        if isToneActive && stateDurationSec >= max(0.018, dotDurationSec * 0.35) {
            appendElement(durationSec: stateDurationSec)
        }
        isToneActive = false
        stateDurationSec = 0.0
        commitCurrentSymbol()
        return currentSnapshot()
    }

    private func processFrame(_ chunk: [Float], sampleRate: Double, frameSec: Double) {
        frameCounter += 1
        let mag = Self.goertzelMagnitude(samples: chunk, targetHz: targetFrequencyHz, sampleRate: sampleRate)

        // Periodically scan peak tone frequency between 400 and 1100 Hz (50 Hz steps)
        if frameCounter % 15 == 0 {
            var bestHz = targetFrequencyHz
            var bestMag = mag
            var hz = 400.0
            while hz <= 1100.0 {
                let m = Self.goertzelMagnitude(samples: chunk, targetHz: hz, sampleRate: sampleRate)
                if m > bestMag {
                    bestMag = m
                    bestHz = hz
                }
                hz += 50.0
            }
            if bestMag > max(0.02, noiseFloor * 2.5) {
                lastPeakHz = bestHz
            }
        }

        // Adaptive noise floor & peak envelope
        if mag < noiseFloor {
            noiseFloor = noiseFloor * 0.85 + mag * 0.15
        } else {
            noiseFloor = noiseFloor * 0.995 + mag * 0.005
        }
        if mag > signalPeak {
            signalPeak = mag
        } else {
            signalPeak = max(noiseFloor * 2.0 + 0.02, signalPeak * 0.992)
        }

        let sens = max(0.1, min(1.0, sensitivity))
        let dynamicSpan = max(0.02, signalPeak - noiseFloor)
        let floorMin = 0.015 + (1.0 - sens) * 0.045
        let onThreshold = max(floorMin, noiseFloor + dynamicSpan * (0.28 + (1.0 - sens) * 0.34))
        let offThreshold = max(floorMin * 0.72, noiseFloor + dynamicSpan * (0.20 + (1.0 - sens) * 0.28))

        lastSignalLevel = min(1.0, max(0.0, (mag - noiseFloor) / max(0.04, signalPeak - noiseFloor)))

        let nextTone = isToneActive ? (mag >= offThreshold) : (mag >= onThreshold)
        if nextTone == isToneActive {
            stateDurationSec += frameSec
            if !isToneActive && !currentSymbols.isEmpty && !charCommittedInGap && stateDurationSec >= dotDurationSec * 2.2 {
                commitCurrentSymbol()
                charCommittedInGap = true
            }
            if !isToneActive && !wordSpaceCommittedInGap && charCommittedInGap && stateDurationSec >= dotDurationSec * 5.2 {
                if !decodedText.isEmpty && !decodedText.hasSuffix(" ") {
                    decodedText.append(" ")
                }
                wordSpaceCommittedInGap = true
            }
        } else {
            let minValidSec = max(0.018, dotDurationSec * 0.35)
            if isToneActive {
                // Transition ON -> OFF
                if stateDurationSec >= minValidSec {
                    appendElement(durationSec: stateDurationSec)
                }
                isToneActive = false
                stateDurationSec = frameSec
                charCommittedInGap = false
                wordSpaceCommittedInGap = false
            } else {
                // Transition OFF -> ON
                if !currentSymbols.isEmpty && !charCommittedInGap && stateDurationSec >= dotDurationSec * 2.2 {
                    commitCurrentSymbol()
                }
                if !wordSpaceCommittedInGap && stateDurationSec >= dotDurationSec * 5.2 {
                    if !decodedText.isEmpty && !decodedText.hasSuffix(" ") {
                        decodedText.append(" ")
                    }
                }
                isToneActive = true
                stateDurationSec = frameSec
                charCommittedInGap = false
                wordSpaceCommittedInGap = false
            }
        }
    }

    private func appendElement(durationSec: Double) {
        let isDah = durationSec >= dotDurationSec * 2.1
        currentSymbols.append(isDah ? "-" : ".")

        // Smoothly track sender WPM
        let impliedDot = isDah ? (durationSec / 3.0) : durationSec
        if impliedDot >= 0.025 && impliedDot <= 0.25 {
            dotDurationSec = dotDurationSec * 0.80 + impliedDot * 0.20
            hasTimingLock = true
        }
    }

    private func commitCurrentSymbol() {
        guard !currentSymbols.isEmpty else { return }
        let table = (mode == .international) ? Self.internationalTable : Self.wabunTable
        if let decoded = table[currentSymbols] {
            decodedText.append(decoded)
        } else {
            decodedText.append("?")
        }
        currentSymbols = ""
    }

    private func currentSnapshot() -> FrameSnapshot {
        FrameSnapshot(
            signalLevel: lastSignalLevel,
            isToneActive: isToneActive,
            detectedPeakHz: lastPeakHz,
            estimatedWPM: (1.2 / max(0.025, dotDurationSec)),
            currentSymbols: currentSymbols,
            decodedText: decodedText
        )
    }

    /// Computes normalized Goertzel magnitude for `targetHz` within `samples`.
    public static func goertzelMagnitude(samples: [Float], targetHz: Double, sampleRate: Double) -> Double {
        let n = samples.count
        guard n > 0, sampleRate > 0 else { return 0 }
        let omega = (2.0 * Double.pi * targetHz) / sampleRate
        let coeff = 2.0 * cos(omega)
        var s0 = 0.0
        var s1 = 0.0
        var s2 = 0.0
        for sample in samples {
            s0 = Double(sample) + coeff * s1 - s2
            s2 = s1
            s1 = s0
        }
        let power = s1 * s1 + s2 * s2 - coeff * s1 * s2
        return (2.0 * sqrt(max(0.0, power))) / Double(n)
    }

    /// Synthesizes Morse sine-wave PCM samples (useful for self-test and unit tests).
    public static func synthesizeToneSamples(
        text: String,
        mode: CWMorseMode,
        wpm: Double = 16.0,
        toneHz: Double = 700.0,
        sampleRate: Double = 44100.0,
        noiseAmplitude: Float = 0.0
    ) -> [Float] {
        let table = (mode == .international) ? internationalTable : wabunTable
        let reverseTable = Dictionary(table.map { ($0.value, $0.key) }, uniquingKeysWith: { a, _ in a })

        let dotSec = 1.2 / max(5.0, wpm)
        let dotSamples = max(1, Int((sampleRate * dotSec).rounded()))
        let rampSamples = min(dotSamples / 6, max(1, Int((sampleRate * 0.003).rounded())))

        var output: [Float] = []
        var phase = 0.0
        let phaseInc = 2.0 * Double.pi * toneHz / sampleRate
        var rngState: UInt64 = 0x123456789ABCDEF0

        func nextNoise() -> Float {
            guard noiseAmplitude > 0 else { return 0 }
            rngState = rngState &* 6364136223846793005 &+ 1442695040888963407
            let u = Float(Double(rngState >> 33) / Double(1 << 31)) * 2.0 - 1.0
            return u * noiseAmplitude
        }

        func appendTone(units: Int) {
            let count = dotSamples * units
            for i in 0..<count {
                var env = 1.0
                if i < rampSamples {
                    env = Double(i) / Double(rampSamples)
                } else if i >= count - rampSamples {
                    env = Double(count - 1 - i) / Double(rampSamples)
                }
                let s = Float(sin(phase) * env * 0.55) + nextNoise()
                output.append(s)
                phase += phaseInc
            }
        }

        func appendSilence(units: Int) {
            let count = dotSamples * units
            for _ in 0..<count {
                output.append(nextNoise())
            }
        }

        // Leading silence
        appendSilence(units: 6)

        let upper = text.uppercased()
        var needCharGap = false
        for ch in upper {
            if ch == " " || ch == "\n" {
                appendSilence(units: 7)
                needCharGap = false
                continue
            }
            guard let morse = reverseTable[String(ch)] else { continue }
            if needCharGap {
                appendSilence(units: 3)
            }
            for (idx, sym) in morse.enumerated() {
                if idx > 0 { appendSilence(units: 1) }
                appendTone(units: sym == "-" ? 3 : 1)
            }
            needCharGap = true
        }

        // Trailing silence so decoder commits last character
        appendSilence(units: 8)
        return output
    }

    // MARK: - Cheat Sheet Reference Data

    /// Formats raw Morse string (`.` / `-`) into crisp Japanese visual symbols (`・` / `−`).
    public static func formatMorseDisplay(_ raw: String) -> String {
        raw.replacingOccurrences(of: ".", with: "・")
           .replacingOccurrences(of: "-", with: "−")
    }

    public static let internationalReferenceList: [(symbol: String, code: String)] = {
        let rev = Dictionary(internationalTable.map { ($0.value, $0.key) }, uniquingKeysWith: { a, _ in a })
        let order = [
            "A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "L", "M",
            "N", "O", "P", "Q", "R", "S", "T", "U", "V", "W", "X", "Y", "Z",
            "0", "1", "2", "3", "4", "5", "6", "7", "8", "9",
            "/", "?", ".", ",", "=", "+", "-", "<SK>"
        ]
        return order.compactMap { sym in
            guard let code = rev[sym] else { return nil }
            return (sym, code)
        }
    }()

    public static let wabunMorseGojuonRows: [(rowTitle: String, items: [(char: String, code: String)?])] = {
        let rev = Dictionary(wabunTable.map { ($0.value, $0.key) }, uniquingKeysWith: { a, _ in a })
        func entry(_ ch: String?) -> (char: String, code: String)? {
            guard let ch, let code = rev[ch] else { return nil }
            return (ch, code)
        }
        return [
            ("ア行", [entry("ア"), entry("イ"), entry("ウ"), entry("エ"), entry("オ")]),
            ("カ行", [entry("カ"), entry("キ"), entry("ク"), entry("ケ"), entry("コ")]),
            ("サ行", [entry("サ"), entry("シ"), entry("ス"), entry("セ"), entry("ソ")]),
            ("タ行", [entry("タ"), entry("チ"), entry("ツ"), entry("テ"), entry("ト")]),
            ("ナ行", [entry("ナ"), entry("ニ"), entry("ヌ"), entry("ネ"), entry("ノ")]),
            ("ハ行", [entry("ハ"), entry("ヒ"), entry("フ"), entry("ヘ"), entry("ホ")]),
            ("マ行", [entry("マ"), entry("ミ"), entry("ム"), entry("メ"), entry("モ")]),
            ("ヤ行", [entry("ヤ"), nil, entry("ユ"), nil, entry("ヨ")]),
            ("ラ行", [entry("ラ"), entry("リ"), entry("ル"), entry("レ"), entry("ロ")]),
            ("ワ行", [entry("ワ"), entry("ヰ"), entry("ヱ"), entry("ヲ"), entry("ン")]),
            ("記号", [entry("゛"), entry("゜"), entry("ー"), entry("ホレ"), entry("ラタ")])
        ]
    }()
}
