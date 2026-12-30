import AVFAudio
import Foundation

enum NarrationLanguage: String, CaseIterable, Identifiable {
    case japanese
    case english

    var id: String { rawValue }
    var displayName: String {
        switch self {
        case .japanese: "日本語"
        case .english: "English"
        }
    }
}

@MainActor
@Observable
final class DemoVoiceGuide {
    private let synthesizer = AVSpeechSynthesizer()
    private let delegateProxy = DelegateProxy()
    private var activeUtteranceID: ObjectIdentifier?
    private var onUtteranceFinished: (() -> Void)?

    var isSpeaking: Bool = false

    // Audio-only pronunciations; on-screen terminology remains unchanged.
    private static let pronunciationReplacements: [(english: String, katakana: String)] = [
        ("CameraOrientationAlignedBillboardSystem", "カメラ・オリエンテーション・アラインド・ビルボード・システム"),
        ("RenderingSystemEncoderComponent", "レンダリング・システム・エンコーダー・コンポーネント"),
        ("CameraProjectionBillBoardSystem", "カメラ・プロジェクション・ビルボード・システム"),
        ("StereoPropertiesProvider", "ステレオ・プロパティーズ・プロバイダー"),
        ("StereoPropertiesSystem", "ステレオ・プロパティーズ・システム"),
        ("originFromDeviceTransform", "オリジン・フロム・デバイス・トランスフォーム"),
        ("RenderingSystemRenderer", "レンダリング・システム・レンダラー"),
        ("MetalRenderTarget", "メタル・レンダー・ターゲット"),
        ("ShaderGraphMaterial", "シェーダー・グラフ・マテリアル"),
        ("LowLevelTexture", "ローレベル・テクスチャ"),
        ("DeviceAnchorComponent", "デバイス・アンカー・コンポーネント"),
        ("WorldTrackingProvider", "ワールド・トラッキング・プロバイダー"),
        ("WorldTrackingSystem", "ワールド・トラッキング・システム"),
        ("BillboardComponent", "ビルボード・コンポーネント"),
        ("ARKitSession", "アーキット・セッション"),
        ("Swift Package", "スウィフト・パッケージ"),
        ("worldFromModel", "ワールド・フロム・モデル"),
        ("depth32Float", "デプス・サーティーツー・フロート"),
        ("RealityKit", "リアリティキット"),
        ("Reverse-Z", "リバース・ゼット"),
        ("Off-Axis", "オフアクシス"),
        ("RateMap", "レート・マップ"),
        ("Simulator", "シミュレーター"),
        ("Billboard", "ビルボード"),
        ("ARKit", "アーキット"),
        ("Entity", "エンティティ"),
        ("Camera", "カメラ"),
        ("Metal", "メタル"),
        ("Renderer", "レンダラー"),
        ("lt", "エル・ティー"),
        ("lb", "エル・ビー"),
        ("rb", "アール・ビー"),
        ("rt", "アール・ティー"),
        ("LUT", "エル・ユー・ティー"),
        ("GPU", "ジーピーユー"),
        ("VRR", "ブイ・アール・アール")
    ]

    init() {
        delegateProxy.owner = self
        synthesizer.delegate = delegateProxy
        configureAudioSessionIfNeeded()
    }

    func speak(_ text: String, language: NarrationLanguage, onFinish: @escaping () -> Void) {
        stop()

        let speechText = language == .japanese ? Self.textForSpeech(text) : text
        let utterance = AVSpeechUtterance(string: speechText)
        utterance.voice = language == .japanese
            ? Self.preferredJapaneseVoice()
            : Self.preferredEnglishVoice()
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate
        utterance.pitchMultiplier = 1.0
        utterance.preUtteranceDelay = 0.25
        utterance.postUtteranceDelay = 0.35

        activeUtteranceID = ObjectIdentifier(utterance)
        onUtteranceFinished = onFinish
        isSpeaking = true
        synthesizer.speak(utterance)
    }

    func pause() {
        if synthesizer.isSpeaking && !synthesizer.isPaused {
            synthesizer.pauseSpeaking(at: .word)
        }
    }

    func resume() {
        if synthesizer.isPaused {
            synthesizer.continueSpeaking()
        }
    }

    func stop() {
        activeUtteranceID = nil
        onUtteranceFinished = nil
        isSpeaking = false
        if synthesizer.isSpeaking || synthesizer.isPaused {
            synthesizer.stopSpeaking(at: .immediate)
        }
    }

    fileprivate func handleDidStart(utteranceID: ObjectIdentifier) {
        guard activeUtteranceID == utteranceID else { return }
        isSpeaking = true
    }

    fileprivate func handleDidFinish(utteranceID: ObjectIdentifier) {
        guard activeUtteranceID == utteranceID else { return }
        isSpeaking = false
        activeUtteranceID = nil
        let callback = onUtteranceFinished
        onUtteranceFinished = nil
        callback?()
    }

    fileprivate func handleDidCancel(utteranceID: ObjectIdentifier) {
        guard activeUtteranceID == utteranceID else { return }
        isSpeaking = false
        activeUtteranceID = nil
        onUtteranceFinished = nil
    }

    private func configureAudioSessionIfNeeded() {
        #if os(visionOS) || os(iOS)
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .spokenAudio, options: [.mixWithOthers])
            try session.setActive(true)
        } catch {
            NSLog("DemoVoiceGuide audio session error: %@", String(describing: error))
        }
        #endif
    }

    private static func textForSpeech(_ text: String) -> String {
        pronunciationReplacements.reduce(text) { result, replacement in
            let pattern = "(?<![A-Za-z0-9])\(NSRegularExpression.escapedPattern(for: replacement.english))(?![A-Za-z0-9])"
            return result.replacingOccurrences(
                of: pattern,
                with: replacement.katakana,
                options: [.regularExpression, .caseInsensitive]
            )
        }
    }

    private static func preferredJapaneseVoice() -> AVSpeechSynthesisVoice? {
        let japaneseVoices = AVSpeechSynthesisVoice.speechVoices()
            .filter { $0.language.hasPrefix("ja") }

        for preferredName in ["Otoya", "Kyoko"] {
            for quality in [AVSpeechSynthesisVoiceQuality.premium, .enhanced, .default] {
                if let voice = japaneseVoices.first(where: {
                    normalizedVoiceName($0.name) == preferredName && $0.quality == quality
                }) {
                    return voice
                }
            }
        }

        return AVSpeechSynthesisVoice(language: "ja-JP") ?? japaneseVoices.first
    }

    private static func preferredEnglishVoice() -> AVSpeechSynthesisVoice? {
        AVSpeechSynthesisVoice(language: "en-US")
            ?? AVSpeechSynthesisVoice(language: "en-GB")
            ?? AVSpeechSynthesisVoice.speechVoices().first(where: { $0.language.hasPrefix("en") })
    }

    private static func normalizedVoiceName(_ name: String) -> String {
        name
            .replacingOccurrences(of: " (Enhanced)", with: "", options: .caseInsensitive)
            .replacingOccurrences(of: " (Premium)", with: "", options: .caseInsensitive)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

private nonisolated final class DelegateProxy: NSObject, AVSpeechSynthesizerDelegate, @unchecked Sendable {
    weak var owner: DemoVoiceGuide?

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didStart utterance: AVSpeechUtterance) {
        let id = ObjectIdentifier(utterance)
        let owner = self.owner
        Task { @MainActor in
            owner?.handleDidStart(utteranceID: id)
        }
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        let id = ObjectIdentifier(utterance)
        let owner = self.owner
        Task { @MainActor in
            owner?.handleDidFinish(utteranceID: id)
        }
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        let id = ObjectIdentifier(utterance)
        let owner = self.owner
        Task { @MainActor in
            owner?.handleDidCancel(utteranceID: id)
        }
    }
}
