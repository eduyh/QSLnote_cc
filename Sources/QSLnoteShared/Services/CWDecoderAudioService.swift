import Foundation
import AVFoundation
import Observation
import QSLnoteCore

@MainActor
@Observable
public final class CWDecoderAudioService {
    public var isRunning: Bool = false
    public var mode: CWMorseMode = .international {
        didSet { engine.mode = mode }
    }
    public var targetFrequencyHz: Double = 700.0 {
        didSet { engine.targetFrequencyHz = targetFrequencyHz }
    }
    public var sensitivity: Double = 0.55 {
        didSet { engine.sensitivity = sensitivity }
    }
    public var initialWPM: Double = 15.0 {
        didSet { engine.initialWPM = initialWPM }
    }

    public private(set) var signalLevel: Double = 0.0
    public private(set) var isToneActive: Bool = false
    public private(set) var detectedPeakHz: Double = 700.0
    public private(set) var estimatedWPM: Double = 15.0
    public private(set) var currentSymbols: String = ""
    public private(set) var decodedText: String = ""
    public var errorMessage: String?

    private let engine = CWDecoderEngine()
    private var audioEngine: AVAudioEngine?

    public init() {}

    public func toggle() {
        if isRunning {
            stop()
        } else {
            Task { await start() }
        }
    }

    public func start() async {
        guard !isRunning else { return }
        errorMessage = nil

        let granted = await requestMicrophonePermission()
        guard granted else {
            #if os(iOS)
            errorMessage = "マイクの利用が許可されていません。設定 ＞ プライバシーとセキュリティ ＞ マイク で QSLnote を許可してください。"
            #else
            errorMessage = "マイクの利用が許可されていません。システム設定 ＞ プライバシーとセキュリティ ＞ マイク で QSLnote を許可してください。"
            #endif
            return
        }

        #if os(iOS)
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .measurement, options: .duckOthers)
            try session.setActive(true)
        } catch {
            errorMessage = "オーディオセッションの初期化に失敗しました: \(error.localizedDescription)"
            return
        }
        #endif

        let avEngine = AVAudioEngine()
        let inputNode = avEngine.inputNode
        let format = inputNode.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else {
            errorMessage = "有効なマイク入力デバイスが見つかりませんでした。"
            return
        }

        engine.mode = mode
        engine.targetFrequencyHz = targetFrequencyHz
        engine.sensitivity = sensitivity
        engine.initialWPM = initialWPM

        let sampleRate = format.sampleRate
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            guard let channelData = buffer.floatChannelData else { return }
            let frameCount = Int(buffer.frameLength)
            guard frameCount > 0 else { return }
            // Copy samples out of the realtime audio buffer before hopping to MainActor
            let samples = Array(UnsafeBufferPointer(start: channelData[0], count: frameCount))
            Task { @MainActor [weak self] in
                self?.ingest(samples: samples, sampleRate: sampleRate)
            }
        }

        do {
            try avEngine.start()
            audioEngine = avEngine
            isRunning = true
        } catch {
            inputNode.removeTap(onBus: 0)
            errorMessage = "マイク入力の開始に失敗しました: \(error.localizedDescription)"
        }
    }

    public func stop() {
        guard let avEngine = audioEngine else {
            isRunning = false
            return
        }
        avEngine.inputNode.removeTap(onBus: 0)
        avEngine.stop()
        audioEngine = nil
        isRunning = false
        #if os(iOS)
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        #endif
        let snap = engine.flush()
        apply(snap)
    }

    public func clearText() {
        engine.reset()
        apply(engine.flush())
        signalLevel = 0
        isToneActive = false
        currentSymbols = ""
        decodedText = ""
    }

    public func alignToPeakFrequency() {
        targetFrequencyHz = min(1100, max(400, (detectedPeakHz / 10.0).rounded() * 10.0))
    }

    public func runSelfTest() {
        let wasRunning = isRunning
        if wasRunning { stop() }

        let testPhrase = (mode == .international) ? "CQ CQ DE TEST K" : "イロハニホヘト"
        let sampleRate = 44100.0
        let samples = CWDecoderEngine.synthesizeToneSamples(
            text: testPhrase,
            mode: mode,
            wpm: initialWPM,
            toneHz: targetFrequencyHz,
            sampleRate: sampleRate,
            noiseAmplitude: 0.03
        )
        engine.mode = mode
        engine.targetFrequencyHz = targetFrequencyHz
        engine.sensitivity = sensitivity
        engine.initialWPM = initialWPM
        engine.reset()

        var idx = 0
        let step = 512
        while idx < samples.count {
            let end = min(samples.count, idx + step)
            _ = engine.process(samples: Array(samples[idx..<end]), sampleRate: sampleRate)
            idx = end
        }
        let snap = engine.flush()
        apply(snap)
    }

    private func ingest(samples: [Float], sampleRate: Double) {
        guard isRunning else { return }
        let snap = engine.process(samples: samples, sampleRate: sampleRate)
        apply(snap)
    }

    private func apply(_ snap: CWDecoderEngine.FrameSnapshot) {
        signalLevel = snap.signalLevel
        isToneActive = snap.isToneActive
        detectedPeakHz = snap.detectedPeakHz
        estimatedWPM = snap.estimatedWPM
        currentSymbols = snap.currentSymbols
        decodedText = snap.decodedText
    }

    private func requestMicrophonePermission() async -> Bool {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized:
            return true
        case .notDetermined:
            return await AVCaptureDevice.requestAccess(for: .audio)
        case .denied, .restricted:
            return false
        @unknown default:
            return false
        }
    }
}
