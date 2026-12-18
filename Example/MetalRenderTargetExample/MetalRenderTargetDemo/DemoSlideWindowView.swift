import SwiftUI

struct DemoSlideWindowView: View {
    @Environment(DemoModel.self) private var model
    @Environment(\.openImmersiveSpace) private var openImmersiveSpace
    @Environment(\.dismissImmersiveSpace) private var dismissImmersiveSpace

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            headerBar
            if model.currentStep != .opening {
                implementationLegend
            }
            stepSelectorBar
            Divider()
            ScrollView {
                slideContent(for: model.currentStep)
            }
            .frame(maxHeight: .infinity)
            if !model.currentStep.isIntroduction && model.currentStep != .closing {
                telemetryAndControls
            }
        }
        .padding(20)
        .frame(minWidth: 560, minHeight: 580)
        .ornament(attachmentAnchor: .scene(.top), contentAlignment: .center) {
            DemoTopOrnament(model: model) {
                Task {
                    await toggleImmersiveSpace()
                }
            }
        }
        .ornament(attachmentAnchor: .scene(.bottom), contentAlignment: .center) {
            DemoTransportOrnament(model: model)
        }
        .task {
            model.startAutoPlayLoop()
            await ensureImmersiveSpaceOpen()
        }
        .onDisappear {
            model.stopAutoPlayLoop()
        }
    }

    private var isEnglish: Bool {
        model.narrationLanguage == .english
    }

    private func localized(japanese: String, english: String) -> String {
        isEnglish ? english : japanese
    }

    private var headerBar: some View {
        HStack(spacing: 10) {
            Label(localized(japanese: "MetalRenderTarget デモ", english: "MetalRenderTarget Demo"), systemImage: "cube.transparent.fill")
                .font(.title3.bold())
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)

            Text(model.currentStep.progressLabel(for: model.narrationLanguage))
                .font(.callout.monospacedDigit().weight(.semibold))
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(.tint.opacity(0.22), in: Capsule())
                .fixedSize(horizontal: true, vertical: false)

            Spacer(minLength: 0)
        }
    }

    private var implementationLegend: some View {
        HStack(spacing: 16) {
            if model.currentStep.showsMetalContent {
                implementationKey(
                    title: localized(japanese: "Metal 描画", english: "Metal Rendering"),
                    detail: localized(japanese: "水色の枠内の立体", english: "Objects inside the cyan frame"),
                    color: .cyan,
                    isEmphasized: model.currentStep == .overview || model.currentStep == .rendering
                )
            }
            if model.currentStep.showsRealityKitContent {
                implementationKey(
                    title: "RealityKit",
                    detail: localized(japanese: "枠を横切る球と立方体", english: "Sphere and cube crossing the frame"),
                    color: .orange,
                    isEmphasized: model.currentStep == .overview || model.currentStep != .rendering
                )
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityElement(children: .combine)
        .animation(.easeInOut(duration: 0.25), value: model.currentStep)
    }

    private func implementationKey(title: String, detail: String, color: Color, isEmphasized: Bool) -> some View {
        HStack(spacing: 7) {
            Circle()
                .fill(color)
                .frame(width: 9, height: 9)
                .shadow(color: color.opacity(isEmphasized ? 0.9 : 0.25), radius: isEmphasized ? 6 : 1)
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(color)
                Text(detail)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
        .scaleEffect(isEmphasized ? 1.04 : 0.96, anchor: .leading)
    }

    private var stepSelectorBar: some View {
        HStack(spacing: 6) {
            let visibleSteps = model.currentStep.isIntroduction
                ? DemoStep.introductionSteps
                : DemoStep.explanationSteps
            ForEach(visibleSteps) { step in
                let isSelected = (step == model.currentStep)
                Button {
                    withAnimation(.snappy) {
                        model.selectStep(step)
                    }
                } label: {
                    HStack(spacing: 3) {
                        Text("\(step.stepNumber)")
                            .font(.caption.monospacedDigit().bold())
                        Text(step.shortTitle(for: model.narrationLanguage))
                            .font(.caption.weight(isSelected ? .semibold : .regular))
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                    .padding(.horizontal, 4)
                    .background(
                        isSelected ? AnyShapeStyle(.tint.opacity(0.35)) : AnyShapeStyle(.quaternary.opacity(0.5)),
                        in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func slideContent(for step: DemoStep) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Label(step.title(for: model.narrationLanguage), systemImage: step.systemImage)
                    .font(.title2.bold())
                Text(step.subtitle(for: model.narrationLanguage))
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if step == .projection || step == .motionPreview {
                    projectionMotionGuide
                }
            }

            VStack(alignment: .leading, spacing: 7) {
                ForEach(Array(step.highlights(for: model.narrationLanguage).enumerated()), id: \.offset) { index, item in
                    HStack(alignment: .top, spacing: 8) {
                        Text("\(index + 1)")
                            .font(.caption2.bold().monospacedDigit())
                            .frame(width: 19, height: 19)
                            .background(.tint.opacity(0.24), in: Circle())
                        Text(item)
                            .font(.body)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))

            if !step.isIntroduction && !step.codeSnippet.isEmpty {
                Text(step.codeSnippet)
                    .font(.system(.callout, design: .monospaced))
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.black.opacity(0.35), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        }
        .id(step.id)
        .transition(.opacity)
        .animation(.easeInOut(duration: 0.22), value: model.currentStep)
    }

    private var projectionMotionGuide: some View {
        HStack(spacing: 10) {
            Label(localized(japanese: "視点は固定", english: "Viewpoint stays still"), systemImage: "eye.fill")
                .font(.body.weight(.semibold))
                .foregroundStyle(.secondary)
            Image(systemName: "arrow.left.and.right")
                .font(.caption2.bold())
                .foregroundStyle(.secondary)
            Label(
                model.currentStep == .projection
                    ? localized(japanese: "描画板を移動・変形", english: "Move and resize the panel")
                    : localized(japanese: "描画板が移動", english: "Panel moves"),
                systemImage: "rectangle.portrait"
            )
                .font(.body.weight(.semibold))
                .foregroundStyle(.cyan)
                .offset(x: 12)
                .animation(
                    .easeInOut(duration: 1.1).repeatForever(autoreverses: true),
                    value: model.currentStep
                )
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(.cyan.opacity(0.10), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private var telemetryAndControls: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 14) {
                telemetryItem(title: localized(japanese: "頭部位置", english: "Head Pose"), value: model.headPositionText)
                telemetryItem(title: localized(japanese: "視点数", english: "Viewpoints"), value: "\(model.viewpointCount)")
                telemetryItem(title: "RateMap", value: "\(model.logicalSizeText) → \(model.physicalSizeText)")
                telemetryItem(title: localized(japanese: "Metal Entity数", english: "Metal Entities"), value: "\(model.metalEntityCount)")
            }

            HStack(spacing: 6) {
                Toggle(localized(japanese: "枠線", english: "Frame"), isOn: Bindable(model).showBillboardFrame)
                Toggle(localized(japanese: "面ハイライト", english: "Panel Tint"), isOn: Bindable(model).showBillboardTint)
                Toggle(localized(japanese: "板揺らし", english: "Move Panel"), isOn: Bindable(model).oscillateBillboard)
                Toggle(localized(japanese: "フラスタム", english: "Frustum"), isOn: Bindable(model).showFrustum)
                Toggle(localized(japanese: "VRRグリッド", english: "VRR Grid"), isOn: Bindable(model).showRateMapOverlay)
            }
            .toggleStyle(.button)
            .buttonStyle(.bordered)
            .controlSize(.regular)
            .font(.callout)
        }
    }

    private func telemetryItem(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.callout.monospacedDigit().weight(.medium))
        }
    }

    private func ensureImmersiveSpaceOpen() async {
        guard model.immersiveSpaceState == .closed else { return }
        model.immersiveSpaceState = .inTransition
        switch await openImmersiveSpace(id: model.immersiveSpaceID) {
        case .opened:
            break
        case .userCancelled, .error:
            model.immersiveSpaceState = .closed
        @unknown default:
            model.immersiveSpaceState = .closed
        }
    }

    private func toggleImmersiveSpace() async {
        switch model.immersiveSpaceState {
        case .open:
            model.immersiveSpaceState = .inTransition
            await dismissImmersiveSpace()
        case .closed:
            await ensureImmersiveSpaceOpen()
        case .inTransition:
            break
        }
    }
}

private struct DemoTopOrnament: View {
    let model: DemoModel
    let onToggleImmersiveSpace: () -> Void

    private var isEnglish: Bool {
        model.narrationLanguage == .english
    }

    private func localized(japanese: String, english: String) -> String {
        isEnglish ? english : japanese
    }

    var body: some View {
        HStack(spacing: 10) {
            Menu {
                ForEach(NarrationLanguage.allCases) { language in
                    Button {
                        model.setNarrationLanguage(language)
                    } label: {
                        if model.narrationLanguage == language {
                            Label(language.displayName, systemImage: "checkmark")
                        } else {
                            Text(language.displayName)
                        }
                    }
                }
            } label: {
                Label(model.narrationLanguage.displayName, systemImage: "globe")
            }
            .help(localized(japanese: "表示と言語を切り替え", english: "Switch display language"))

            Button {
                model.toggleVoiceGuide()
            } label: {
                Label(
                    model.isVoiceGuideEnabled
                        ? (model.isVoiceSpeaking
                            ? localized(japanese: "解説中", english: "Speaking")
                            : localized(japanese: "音声ON", english: "Voice On"))
                        : localized(japanese: "音声OFF", english: "Voice Off"),
                    systemImage: model.isVoiceGuideEnabled
                        ? (model.isVoiceSpeaking ? "speaker.wave.3.fill" : "speaker.wave.2.fill")
                        : "speaker.slash.fill"
                )
            }
            .tint(model.isVoiceGuideEnabled ? .accentColor : .secondary)

            Button {
                model.stagePlacement = model.stagePlacement == .besideWindow ? .center : .besideWindow
            } label: {
                Label(
                    localized(japanese: "配置: ", english: "Placement: ")
                        + (model.stagePlacement == .besideWindow
                            ? localized(japanese: "右横", english: "Right side")
                            : localized(japanese: "正面", english: "In front")),
                    systemImage: "arrow.left.and.right"
                )
            }

            Button(action: onToggleImmersiveSpace) {
                Label(
                    model.immersiveSpaceState == .open
                        ? localized(japanese: "空間表示中", english: "Space Open")
                        : localized(japanese: "空間を開く", english: "Open Space"),
                    systemImage: model.immersiveSpaceState == .open ? "visionpro.fill" : "visionpro"
                )
            }
            .disabled(model.immersiveSpaceState == .inTransition)
        }
        .buttonStyle(.bordered)
        .controlSize(.regular)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }
}

private struct DemoTransportOrnament: View {
    let model: DemoModel

    private var isEnglish: Bool {
        model.narrationLanguage == .english
    }

    private func localized(japanese: String, english: String) -> String {
        isEnglish ? english : japanese
    }

    var body: some View {
        HStack(spacing: 12) {
            Button {
                model.previousStep()
            } label: {
                Label(localized(japanese: "前へ", english: "Previous"), systemImage: "chevron.left")
            }
            .fixedSize()

            Button {
                model.toggleAutoPlay()
            } label: {
                Label(
                    model.isAutoPlayEnabled
                        ? localized(japanese: "オート再生中", english: "Playing")
                        : localized(japanese: "一時停止中", english: "Paused"),
                    systemImage: model.isAutoPlayEnabled ? "pause.fill" : "play.fill"
                )
            }
            .buttonStyle(.borderedProminent)
            .fixedSize()

            Button {
                model.replayVoiceGuide()
            } label: {
                Image(systemName: "arrow.clockwise")
            }
            .help(localized(japanese: "音声ガイドを最初から再生", english: "Replay narration"))

            ProgressView(value: model.stepProgress)
                .progressViewStyle(.linear)
                .frame(width: 120)
                .tint(model.isAutoPlayEnabled ? .accentColor : .secondary)

            Button {
                model.nextStep()
            } label: {
                Label(localized(japanese: "次へ", english: "Next"), systemImage: "chevron.right")
            }
            .fixedSize()
        }
        .buttonStyle(.bordered)
        .controlSize(.large)
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
}
