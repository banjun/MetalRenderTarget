import SwiftUI

@MainActor
@Observable
final class DemoModel {
    let immersiveSpaceID = "DemoImmersiveSpace"

    enum ImmersiveSpaceState {
        case closed
        case inTransition
        case open
    }

    enum StagePlacement: String, CaseIterable, Identifiable {
        case besideWindow = "右横"
        case center = "正面"

        var id: String { rawValue }

        var position: SIMD3<Float> {
            switch self {
            case .besideWindow: [0.76, 1.38, -1.65]
            case .center: [0.0, 1.38, -1.65]
            }
        }
    }

    var immersiveSpaceState: ImmersiveSpaceState = .closed
    var currentStep: DemoStep = .opening {
        didSet {
            applyStepDefaults(currentStep)
        }
    }

    var isAutoPlayEnabled: Bool = true
    var isVoiceGuideEnabled: Bool = true
    var narrationLanguage: NarrationLanguage = Locale.current.language.languageCode?.identifier == "ja" ? .japanese : .english
    var stepProgress: Double = 0.0
    var stagePlacement: StagePlacement = .besideWindow

    // Interactive scene toggles (automatically updated per step, can be overridden manually)
    var showFrustum: Bool = false
    var showBillboardFrame: Bool = true
    var showBillboardTint: Bool = false
    var oscillateBillboard: Bool = false
    var showRateMapOverlay: Bool = false

    // Live telemetry from RealityKit / MetalRenderTarget systems
    var headPositionText: String = "待機中..."
    var viewpointCount: Int = 1
    var logicalSizeText: String = "1024 × 1024"
    var physicalSizeText: String = "1024 × 1024"
    var rateMapStatusText: String = "未初期化"
    var metalEntityCount: Int = 0

    let voiceGuide = DemoVoiceGuide()

    private var autoPlayTask: Task<Void, Never>?
    private var hasCompletedCurrentVoice = false
    private var currentStepElapsed: TimeInterval = 0
    private var postVoiceHoldElapsed: TimeInterval = 0
    private let postVoiceHoldDuration: TimeInterval = 0.9
    private let maxVoiceWaitDuration: TimeInterval = 30.0

    var isVoiceSpeaking: Bool {
        voiceGuide.isSpeaking
    }

    init() {
        applyStepDefaults(.opening)
    }

    func startAutoPlayLoop() {
        guard autoPlayTask == nil else { return }

        if isVoiceGuideEnabled && isAutoPlayEnabled && !voiceGuide.isSpeaking {
            speakCurrentStep()
        }

        autoPlayTask = Task { [weak self] in
            let tickSeconds: TimeInterval = 0.05
            let tickNanoseconds: UInt64 = 50_000_000
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: tickNanoseconds)
                guard let self else { return }
                guard self.isAutoPlayEnabled else { continue }

                self.currentStepElapsed += tickSeconds

                if self.isVoiceGuideEnabled {
                    if self.hasCompletedCurrentVoice || self.currentStepElapsed >= self.maxVoiceWaitDuration {
                        self.postVoiceHoldElapsed += tickSeconds
                        self.stepProgress = min(1.0, 0.92 + 0.08 * (self.postVoiceHoldElapsed / self.postVoiceHoldDuration))
                        if self.postVoiceHoldElapsed >= self.postVoiceHoldDuration {
                            self.advanceToNextStep()
                        }
                    } else {
                        // Advance progress smoothly up to 92% while narration is playing
                        let delta = tickSeconds / max(self.currentStep.duration, 12.0)
                        self.stepProgress = min(0.92, self.stepProgress + delta)
                    }
                } else {
                    let delta = tickSeconds / self.currentStep.duration
                    self.stepProgress += delta
                    if self.stepProgress >= 1.0 {
                        self.advanceToNextStep()
                    }
                }
            }
        }
    }

    func stopAutoPlayLoop() {
        autoPlayTask?.cancel()
        autoPlayTask = nil
        voiceGuide.stop()
    }

    func selectStep(_ step: DemoStep) {
        currentStep = step
        stepProgress = 0.0
        currentStepElapsed = 0
        postVoiceHoldElapsed = 0
        hasCompletedCurrentVoice = false
        if isVoiceGuideEnabled {
            speakCurrentStep()
        } else {
            voiceGuide.stop()
        }
    }

    func nextStep() {
        let allSteps = DemoStep.allCases
        let nextIndex = (currentStep.rawValue + 1) % allSteps.count
        selectStep(allSteps[nextIndex])
    }

    func previousStep() {
        let allSteps = DemoStep.allCases
        let prevIndex = (currentStep.rawValue - 1 + allSteps.count) % allSteps.count
        selectStep(allSteps[prevIndex])
    }

    func toggleAutoPlay() {
        isAutoPlayEnabled.toggle()
        if isAutoPlayEnabled {
            if isVoiceGuideEnabled {
                if voiceGuide.isSpeaking {
                    voiceGuide.resume()
                } else if !hasCompletedCurrentVoice {
                    speakCurrentStep()
                }
            }
        } else {
            voiceGuide.pause()
        }
    }

    func toggleVoiceGuide() {
        isVoiceGuideEnabled.toggle()
        if isVoiceGuideEnabled {
            speakCurrentStep()
        } else {
            voiceGuide.stop()
            hasCompletedCurrentVoice = true
        }
    }

    func setNarrationLanguage(_ language: NarrationLanguage) {
        guard narrationLanguage != language else { return }
        narrationLanguage = language
        if isVoiceGuideEnabled {
            speakCurrentStep()
        }
    }

    func replayVoiceGuide() {
        if !isVoiceGuideEnabled {
            isVoiceGuideEnabled = true
        }
        speakCurrentStep()
    }

    private func advanceToNextStep() {
        if currentStep == .closing {
            stepProgress = 1.0
            isAutoPlayEnabled = false
            autoPlayTask?.cancel()
            autoPlayTask = nil
            voiceGuide.stop()
            return
        }

        stepProgress = 0.0
        currentStepElapsed = 0
        postVoiceHoldElapsed = 0
        hasCompletedCurrentVoice = false
        let allSteps = DemoStep.allCases
        let nextIndex = currentStep.rawValue + 1
        currentStep = allSteps[nextIndex]
        if isVoiceGuideEnabled && isAutoPlayEnabled {
            speakCurrentStep()
        }
    }

    private func speakCurrentStep() {
        hasCompletedCurrentVoice = false
        currentStepElapsed = 0
        postVoiceHoldElapsed = 0
        let spokenStep = currentStep
        voiceGuide.speak(
            spokenStep.narrationScript(for: narrationLanguage),
            language: narrationLanguage
        ) { [weak self] in
            guard let self, self.currentStep == spokenStep else { return }
            self.hasCompletedCurrentVoice = true
        }
    }

    private func applyStepDefaults(_ step: DemoStep) {
        showBillboardFrame = step.defaultShowsBillboardFrame
        showBillboardTint = step.defaultShowsBillboardTint
        showFrustum = step.defaultShowsFrustum
        oscillateBillboard = step.defaultOscillatesBillboard
        showRateMapOverlay = step.defaultShowsRateMapOverlay
    }
}
