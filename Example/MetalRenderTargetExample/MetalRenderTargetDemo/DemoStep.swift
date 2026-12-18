import Foundation

enum DemoStep: Int, CaseIterable, Identifiable {
    case opening = 0
    case realityKitIntroduction
    case metalIntroduction
    case combinedIntroduction
    case motionPreview
    case overview
    case tracking
    case billboard
    case projection
    case rendering
    case optimization
    case closing

    static let introductionSteps: [DemoStep] = [
        .opening,
        .realityKitIntroduction,
        .metalIntroduction,
        .combinedIntroduction,
        .motionPreview
    ]

    static let explanationSteps: [DemoStep] = [
        .overview,
        .tracking,
        .billboard,
        .projection,
        .rendering,
        .optimization,
        .closing
    ]

    var id: Int { rawValue }

    var isIntroduction: Bool {
        Self.introductionSteps.contains(self)
    }

    var stepNumber: Int {
        isIntroduction ? rawValue + 1 : rawValue - Self.introductionSteps.count + 1
    }

    var progressLabel: String {
        let total = isIntroduction ? Self.introductionSteps.count : Self.explanationSteps.count
        return "\(isIntroduction ? "導入" : "解説") \(stepNumber) / \(total)"
    }

    var shortTitle: String {
        switch self {
        case .opening: "はじめに"
        case .realityKitIntroduction: "RealityKit"
        case .metalIntroduction: "Metal"
        case .combinedIntroduction: "両方を表示"
        case .motionPreview: "板を動かす"
        case .overview: "概要"
        case .tracking: "視点追跡"
        case .billboard: "姿勢追従"
        case .projection: "Off-Axis投影"
        case .rendering: "Metal描画"
        case .optimization: "RateMap"
        case .closing: "おわりに"
        }
    }

    var systemImage: String {
        switch self {
        case .opening: "sparkles"
        case .realityKitIntroduction: "cube.fill"
        case .metalIntroduction: "cpu"
        case .combinedIntroduction: "square.3.layers.3d"
        case .motionPreview: "move.3d"
        case .overview: "cube.transparent"
        case .tracking: "eye.trianglebadge.exclamationmark"
        case .billboard: "rectangle.portrait.on.rectangle.portrait.angled"
        case .projection: "camera.metering.matrix"
        case .rendering: "cpu"
        case .optimization: "gauge.with.dots.needle.67percent"
        case .closing: "checkmark.seal"
        }
    }

    var title: String {
        switch self {
        case .opening: "まずは何もない空間から"
        case .realityKitIntroduction: "RealityKit の Entity を表示"
        case .metalIntroduction: "Metal のガラスとシェーダー効果を表示"
        case .combinedIntroduction: "両方を表示して見比べる"
        case .motionPreview: "視点に対して描画板を動かす"
        case .overview: "Metal × RealityKit を同じ空間に共存"
        case .tracking: "頭・視点トラッキング (World & Stereo)"
        case .billboard: "安定したビルボード姿勢追従"
        case .projection: "視点に対して板を動かす Off-Axis 投影"
        case .rendering: "カスタム Metal パイプライン & 深度"
        case .optimization: "RateMap による可変レート描画"
        case .closing: "ご視聴ありがとうございました"
        }
    }

    var subtitle: String {
        switch self {
        case .opening: "最初に何もない状態を見てから、表示を一つずつ足していきます"
        case .realityKitIntroduction: "まずは RealityKit だけ。球と立方体が空間に直接表示されます"
        case .metalIntroduction: "RealityKitに続いてMetalへ。シェーダーで変わる多彩な表現を見てみましょう"
        case .combinedIntroduction: "RealityKitの球と立方体に、同じ位置・姿勢の光るMetal版を重ねます"
        case .motionPreview: "視点はそのまま、板を左右・上下・前後へ動かしてみます"
        case .overview: "水色の枠内は Metal、枠をまたぐ球と立方体は RealityKit の描画"
        case .tracking: "WorldTrackingSystem と StereoPropertiesSystem が毎フレーム視点行列を供給"
        case .billboard: "シーン全体を動かし、板面がカメラ向きに保たれる様子を確認"
        case .projection: "描画板を移動し、小さく・縦長・横長に変形。サイズに合わせて投影が追従します"
        case .rendering: "RenderingSystemEncoderComponent を付けた Entity を Metal で立体描画"
        case .optimization: "RateMap で描画解像度を場所に応じて調整"
        case .closing: "以上でデモは終了です"
        }
    }

    func progressLabel(for language: NarrationLanguage) -> String {
        let total = isIntroduction ? Self.introductionSteps.count : Self.explanationSteps.count
        let section = isIntroduction
            ? (language == .japanese ? "導入" : "Introduction")
            : (language == .japanese ? "解説" : "Guide")
        return "\(section) \(stepNumber) / \(total)"
    }

    func shortTitle(for language: NarrationLanguage) -> String {
        guard language == .english else { return shortTitle }
        return switch self {
        case .opening: "Start"
        case .realityKitIntroduction: "RealityKit"
        case .metalIntroduction: "Metal"
        case .combinedIntroduction: "Together"
        case .motionPreview: "Move Panel"
        case .overview: "Overview"
        case .tracking: "Tracking"
        case .billboard: "Billboard"
        case .projection: "Off-Axis"
        case .rendering: "Rendering"
        case .optimization: "RateMap"
        case .closing: "Closing"
        }
    }

    func title(for language: NarrationLanguage) -> String {
        guard language == .english else { return title }
        return switch self {
        case .opening: "Start with an empty space"
        case .realityKitIntroduction: "Show a RealityKit entity"
        case .metalIntroduction: "Metal shaders and visual effects"
        case .combinedIntroduction: "Compare both together"
        case .motionPreview: "Move the panel relative to the viewpoint"
        case .overview: "Metal and RealityKit in one space"
        case .tracking: "Head and viewpoint tracking"
        case .billboard: "Stable camera-aligned billboard"
        case .projection: "Off-Axis projection as the panel moves"
        case .rendering: "Custom Metal pipeline and depth"
        case .optimization: "Variable-rate rendering with RateMap"
        case .closing: "Thank you for watching"
        }
    }

    func subtitle(for language: NarrationLanguage) -> String {
        guard language == .english else { return subtitle }
        return switch self {
        case .opening: "Begin with nothing, then add the visuals one at a time."
        case .realityKitIntroduction: "First, RealityKit objects appear directly in the shared space."
        case .metalIntroduction: "From RealityKit to Metal: see how shaders can reshape an image."
        case .combinedIntroduction: "Glowing Metal versions align exactly with the RealityKit sphere and cube."
        case .motionPreview: "Keep the viewpoint still while the panel moves in every direction."
        case .overview: "Metal inside the cyan frame; RealityKit objects cross its edge."
        case .tracking: "World and stereo tracking provide viewpoint transforms each frame."
        case .billboard: "Move the scene and watch the panel stay aligned with the camera."
        case .projection: "Move and resize the panel; the projection follows its shape."
        case .rendering: "Draw 3D entities with a custom Metal pipeline and depth testing."
        case .optimization: "Adjust rendering rate across the image with a RateMap."
        case .closing: "That concludes the presentation."
        }
    }

    func highlights(for language: NarrationLanguage) -> [String] {
        guard language == .english else { return highlights }
        return switch self {
        case .opening:
            ["Nothing is displayed yet. The scene will build one step at a time."]
        case .realityKitIntroduction:
            ["The orange sphere and mint cube are RealityKit entities rendered directly in the space."]
        case .metalIntroduction:
            [
                "Metal shaders calculate color and light per pixel, allowing detailed control over the image.",
                "The crystal and torus use reflected and refracted light to create a glass appearance.",
                "Bloom spreads bright light; blur blends nearby pixels.",
                "Pixelation groups pixels into larger blocks; edge detection traces changes in brightness."
            ]
        case .combinedIntroduction:
            [
                "MetalRenderTarget and RealityKit use the same coordinate system. A RealityKit entity's transform from the origin can position a Metal model directly.",
                "The glowing Metal sphere and cube stay aligned with their RealityKit counterparts as they move.",
                "Orbiting Metal crystals refract through the central transparent crystal and torus."
            ]
        case .motionPreview:
            ["Lines connect the viewpoint to the moving panel's corners. Its projection updates as the panel moves."]
        case .overview:
            [
                "Custom Metal output can be layered into a SwiftUI window and RealityKit immersive scene.",
                "Metal writes to a LowLevelTexture, which a ShaderGraphMaterial displays on the billboard.",
                "Metal renders the transparent crystal and torus; RealityKit renders the objects outside the frame."
            ]
        case .tracking:
            [
                "Helper entities start ARKit world-tracking and stereo-properties providers.",
                "WorldTrackingSystem reads the device pose every frame.",
                "StereoPropertiesSystem provides each eye's offset: two views on device, one in Simulator."
            ]
        case .billboard:
            [
                "A standard BillboardComponent can become unstable when viewed from directly above or below.",
                "CameraOrientationAlignedBillboardSystem copies the camera rotation to keep the panel stable at every angle.",
                "The cyan outline marks the RealityKit billboard that displays the Metal image."
            ]
        case .projection:
            [
                "CameraProjectionBillBoardSystem calculates an Off-Axis projection from the panel's four corners.",
                "The panel becomes smaller, taller, and wider. The projection updates to fit its changing shape.",
                "Green lines show the frustum from the viewpoint to each corner. RealityKit objects remain outside the panel."
            ]
        case .rendering:
            [
                "RenderingSystem automatically collects entities with a RenderingSystemEncoderComponent.",
                "The renderer receives camera projection, view, and entity transform matrices.",
                "Reverse-Z depth testing keeps orbiting satellites and the central crystal in the correct order."
            ]
        case .optimization:
            [
                "RateMap varies the rendering rate by screen position to reduce work near the edges.",
                "Simulator does not apply actual variable-rate rendering; this step explains the concept.",
                "A compatible device is required to see the effect."
            ]
        case .closing:
            ["Thank you for watching. Please share your thoughts or questions in the comments."]
        }
    }

    var narrationScript: String {
        switch self {
        case .opening:
            "ここではSwift PackageのMetalRenderTargetの使い方をデモ形式で解説します。まずは何もない空間から始めます。ここにRealityKitの立体とMetalの描画を一つずつ表示していきます。"
        case .realityKitIntroduction:
            "最初に表示したのはRealityKitのエンティティです。オレンジの球とミントの立方体は、RealityKitが空間に直接描画しています。"
        case .metalIntroduction:
            "RealityKitの立体に続いて、今度はMetalで描いた表現を見ていきます。Metalではシェーダーで画素ごとの色や光を計算できるため、表現の自由度が広がります。クリスタルとトーラスには反射と屈折を描き、その後は描いた画像全体に、明るい部分をにじませるブルーム、周囲の画素を混ぜるぼかし、大きな画素で表すピクセル化、明暗の変化を線にする輪郭抽出を加えます。"
        case .combinedIntroduction:
            "RealityKitの球と立方体に、光るMetal版を重ねています。MetalRenderTargetとRealityKitは座標系が一致しているため、RealityKitのentityの原点からの位置と姿勢をMetal側でもそのまま使えます。枠をまたいで移動する球と立方体の輪郭が光って見えるので、両方が同じ空間座標を使っていることを確かめてください。周囲を回る小さなMetalクリスタルは、中央の透明なクリスタルやトーラスに屈折して映ります。"
        case .motionPreview:
            "ここでは視点に対して描画板を左右、上下、前後へ動かします。視点から板の四隅へ伸びる線も動き、板の位置に合わせて投影が変わります。RealityKitの立体は空間に残ります。続けて、それぞれの仕組みを順に説明します。"
        case .overview:
            "ここから仕組みを順に見ていきます。MetalRenderTargetを使うと、通常のRealityKitのイマーシブ空間にカスタムMetalシェーダーの描画結果を重ねられます。枠内の立体と枠外の立体を見比べてください。"
        case .tracking:
            "ステップ2、頭と視点のトラッキングです。ヘルパーエンティティを追加すると、ワールドトラッキングシステムが頭部の位置姿勢を、ステレオプロパティーズシステムが左右の目のオフセットを毎フレーム取得します。実機では左右2視点、シミュレーターでは1視点で動作します。"
        case .billboard:
            "ステップ3、安定したビルボードの姿勢追従です。Simulatorのオートプレイでは、Metalの板とRealityKitの立体を含む親シーン全体を左右や上下に移動・回転させています。シーンが傾いてもCameraOrientationAlignedBillboardSystemが板の向きをカメラに合わせるため、枠外のRealityKitの立体と見比べると違いが分かります。実機ではユーザーの視点姿勢に追従します。水色の枠と面がMetalの描画先である板面です。"
        case .projection:
            "ステップ4、視点はそのままに、描画板を左右、上下、前後へ動かし、小さくしたり、縦長や横長に変形したりします。MetalRenderTargetは板の四隅を使ってOff-Axis投影を計算しなおすため、サイズを変えてもMetalの描画が板に正しく表示されます。緑の線が視点から板の四隅へ伸びる様子にも注目してください。枠の外のRealityKitの立体は空間に残ります。"
        case .rendering:
            "ステップ5、カスタムMetalパイプラインと深度テストです。任意のエンティティにレンダリングシステムエンコーダーコンポーネントを付けると、Metalのレンダーパスへ自動収集されます。深度テストにより、周回する衛星とクリスタルの前後関係が正しく遮蔽されます。"
        case .optimization:
            "ステップ6、RateMapによる可変レート描画です。対応する実機では画面の場所に応じて描画レートを調整し、周辺部の負荷を抑えられます。Simulatorでは実際の描画レート変更はできないため、ここでは仕組みの説明をご覧ください。"
        case .closing:
            "今回の説明は以上となります。コメント等で感想や疑問を教えてください。よろしければいいねやチャンネル登録もお願いします。ご試聴ありがとうございました。"
        }
    }

    var englishNarrationScript: String {
        switch self {
        case .opening:
            "This demo introduces the MetalRenderTarget Swift package. We will start with an empty space, then add RealityKit objects and Metal-rendered content one step at a time."
        case .realityKitIntroduction:
            "First, these orange and mint objects are RealityKit entities. RealityKit places and renders them directly in the shared space."
        case .metalIntroduction:
            "After seeing objects rendered with RealityKit, let us look at Metal. Shaders calculate color and light for each pixel, giving us more freedom to shape the image. The crystal and torus show reflection and refraction, followed by bloom, blur, pixelation, and edge detection."
        case .combinedIntroduction:
            "Glowing Metal copies sit exactly on top of the RealityKit sphere and cube. MetalRenderTarget and RealityKit use the same coordinate system, so the Metal renderer can use each RealityKit entity's transform from the origin directly. As the RealityKit objects move across the frame, their bright outlines remain aligned, showing that both renderers share the same space. Small orbiting Metal crystals also refract through the transparent crystal and torus."
        case .motionPreview:
            "Now the display panel moves left, right, up, down, and forward and back relative to the viewpoint. The lines to its corners move with it, showing how the projection changes. The RealityKit objects remain in the surrounding space. Next, we will look at each part step by step."
        case .overview:
            "We will now explore how the pieces work. MetalRenderTarget places custom Metal shader output inside a regular RealityKit immersive space. Compare the objects inside the frame with those outside it."
        case .tracking:
            "Step two: head and viewpoint tracking. The world tracking system provides the head pose, while the stereo properties system provides the offset of each eye. The app uses two viewpoints on device and one in Simulator."
        case .billboard:
            "Step three: keeping the billboard aligned with the camera. During autoplay in Simulator, the whole scene containing both the Metal panel and RealityKit objects moves and rotates. The billboard system keeps the panel facing the camera, even as the scene moves overhead. On device, it follows your actual viewpoint. The cyan frame marks the panel where the Metal image appears."
        case .projection:
            "Step four: the viewpoint stays still while the panel moves and changes size. It becomes smaller, taller, and wider. MetalRenderTarget recalculates the projection from the panel's corners so the image continues to fit. Watch the green lines from the viewpoint to each corner. RealityKit objects outside the frame stay in the surrounding space."
        case .rendering:
            "Step five: a custom Metal pipeline and depth testing. Entities with a rendering system encoder component are collected for the Metal render pass. Depth testing keeps the orbiting satellites and central crystal in the correct front-to-back order."
        case .optimization:
            "Step six: variable-rate rendering with RateMap. On supported hardware, the rendering rate can vary across the display to reduce work near the edges. Simulator does not apply actual variable-rate rendering, so this step explains the concept; use a compatible device to see the effect."
        case .closing:
            "That concludes this presentation. Please share your thoughts or questions in the comments. If you enjoyed it, please like and subscribe to the channel. Thank you for watching."
        }
    }

    func narrationScript(for language: NarrationLanguage) -> String {
        language == .japanese ? narrationScript : englishNarrationScript
    }

    var highlights: [String] {
        switch self {
        case .opening:
            ["まだ何も表示していません。ここから一つずつ立体を追加します。"]
        case .realityKitIntroduction:
            ["オレンジの球とミントの立方体は、RealityKit が空間に直接表示する Entity です。"]
        case .metalIntroduction:
            [
                "Metalのシェーダーは画素ごとの色や光を計算できるため、表現を細かく設計できます。",
                "クリスタルとトーラスは反射光・屈折光を描いたガラスです。",
                "ブルームは明るい部分を周囲へにじませ、ぼかしは近くの画素を平均します。",
                "ピクセル化は小さな領域を大きな画素としてまとめ、輪郭抽出は明暗の境目を線にします。"
            ]
        case .combinedIntroduction:
            [
                "MetalRenderTargetとRealityKitの座標系は一致しています。RealityKit entityの原点からの位置・姿勢を使って、Metal側にも同じ場所へ描画できます。",
                "光るMetalの球と立方体がRealityKitの球と立方体に重なり、動いても輪郭が一致します。",
                "周回するMetalクリスタルは、透明な中央クリスタルとトーラスに屈折して映ります。"
            ]
        case .motionPreview:
            ["視点から動く板の四隅へ緑の線が伸びます。板の移動に合わせて Off-Axis 投影が更新されます。"]
        case .overview:
            [
                "SwiftUI Window と RealityKit シーンを維持したまま、独自の Metal 描画結果を重ね合わせられます。",
                "Metal の出力は LowLevelTexture (2D Array) に書き込まれ、ShaderGraphMaterial 経由でビルボードに表示されます。ガラスは屈折・反射方向のレイから手続き的な環境光をサンプリングします。",
                "中央のクリスタルとトーラスはMetalシェーダーの透明ガラスです。周回する小さなMetalクリスタルを屈折させ、枠外の球と立方体はRealityKitが描きます。"
            ]
        case .tracking:
            [
                "Entity.renderingSystemHelperEntities() が ARKit の WorldTrackingProvider / StereoPropertiesProvider を自動起動します。",
                "WorldTrackingSystem が頭部の位置姿勢 (originFromDeviceTransform) を毎フレーム取得します。",
                "StereoPropertiesSystem が左右の視点オフセットを取得し、実機ではステレオ、Simulator ではモノラル1視点で動作します。"
            ]
        case .billboard:
            [
                "標準の BillboardComponent は視線ベクトル依存のため、真上・真下付近で回転が不安定になります（毛玉の定理）。",
                "CameraOrientationAlignedBillboardSystem はカメラの回転クォータニオンを直接コピーし、あらゆる角度で安定します。Simulatorのオートプレイでは親シーン全体を動かしても、板面がカメラ向きに保たれる様子を見せます。",
                "水色の枠線と薄色の面が「Metal 描画結果を貼り付けている RealityKit ビルボード板」です。"
            ]
        case .projection:
            [
                "CameraProjectionBillBoardSystem がビルボード4隅 (lt, lb, rb, rt) と視点から Off-Axis 投影行列を算出します。",
                "描画板を小さく、縦長、横長に変形します。板の四隅が変わるたびに Off-Axis 投影が再計算され、Metal の映像が板に追従します。",
                "緑の線は視点から動く板の4隅へのフラスタムです。枠外のオレンジ球とミント立方体は、板と別にRealityKitが描画しています。"
            ]
        case .rendering:
            [
                "任意の RealityKit Entity に RenderingSystemEncoderComponent を追加すると、RenderingSystem が自動収集します。",
                "RenderingSystemRenderer.encode() にカメラ投影行列・ビュー行列・各 Entity の worldFromModel 行列が渡されます。",
                "depth32Float (Reverse-Z) を有効化しているため、周回する Metal 衛星と中央クリスタルの前後関係が正しく遮蔽されます。"
            ]
        case .optimization:
            [
                "RateMap は画面上の場所ごとに描画レートを変え、周辺部の負荷を抑える仕組みです。",
                "SimulatorではRateMapによる実際の可変レート描画を確認できません。ここでは概念を説明しています。",
                "効果を確かめるには、RateMapに対応した実機が必要です。"
            ]
        case .closing:
            ["ご視聴ありがとうございました。感想や疑問はコメントでお聞かせください。"]
        }
    }

    var codeSnippet: String {
        switch self {
        case .opening, .realityKitIntroduction, .metalIntroduction, .combinedIntroduction, .motionPreview:
            ""
        case .overview:
            """
            let target = try Entity.renderingTarget(
                renderer: renderer,
                boardSize: [1.35, 0.95],
                vertexFunction: vertexFn,
                fragmentFunction: fragmentFn
            )
            content.add(target)
            """
        case .tracking:
            """
            content.add(
                Entity.renderingSystemHelperEntities(
                    registerSystems: true,
                    registerDebugSystems: true
                )
            )
            """
        case .billboard:
            """
            // CameraOrientationAlignedBillboardSystem
            e.setOrientation(
                simd_quatf(originFromDeviceTransform),
                relativeTo: nil
            )
            """
        case .projection:
            """
            // Change shape; the billboard corners and projection update with its transform.
            target.scale = [1.3, 0.6, 1]

            target.components.set(
                CameraToBillboardFrustumVisualizationComponent()
            )
            """
        case .rendering:
            """
            let crystal = Entity()
            crystal.components.set(
                RenderingSystemEncoderComponent(renderers: [renderer])
            )
            content.add(crystal)
            """
        case .optimization:
            """
            rasterizationRateMap: (
                horizontal: [1, 0.85, 0.7, 0.85, 1],
                vertical:   [1, 0.85, 0.7, 0.85, 1]
            )
            """
        case .closing:
            ""
        }
    }

    var showsRealityKitContent: Bool {
        switch self {
        case .opening, .metalIntroduction: false
        default: true
        }
    }

    var showsMetalContent: Bool {
        switch self {
        case .opening, .realityKitIntroduction: false
        default: true
        }
    }

    var defaultShowsBillboardFrame: Bool {
        switch self {
        case .opening, .realityKitIntroduction: false
        default: true
        }
    }

    var defaultShowsBillboardTint: Bool {
        switch self {
        case .billboard, .projection, .motionPreview: true
        default: false
        }
    }

    var defaultShowsFrustum: Bool {
        self == .projection || self == .motionPreview
    }

    var defaultOscillatesBillboard: Bool {
        self == .projection || self == .motionPreview
    }

    var defaultShowsRateMapOverlay: Bool {
        self == .optimization
    }

    var duration: TimeInterval { 9.0 }
}
