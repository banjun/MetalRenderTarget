import Foundation
import RealityKit

/// System.update can be called more than once per frame.
/// PerFrameRenderingSystem skips redundant frames by heuristic deltaTime expected.
///
///  1. scene can be unexpected instance, containing 0 relevant entities. skip it.
///  2. in Simulator, typically update is called after 11ms, 5ms, 11ms, 5ms, ..., and that is 2 calls per a frame. (60fps)
///  in contrast to that, in Device typical update sequence is 11ms, 11ms, 11ms, 11ms,... (90fps)
/// see more context: https://x.com/banjun/status/2137821250601025916
public protocol PerFrameRenderingSystem: System {
    static var query: EntityQuery { get }
    var lastRendered: Date { get set }
    @MainActor func render(context: SceneUpdateContext, entities: QueryResult<Entity>) -> Bool // rendered?
}

public extension PerFrameRenderingSystem {
    @MainActor mutating func update(context: SceneUpdateContext) {
        let now = Date()
        guard now.timeIntervalSince(lastRendered) >= 1.0 / 140 else { return } // expecting 60fps (Simulator), 90fps (Device), 120fps (Mac)

        let entities = context.entities(matching: Self.query, updatingSystemWhen: .rendering)
        guard (entities.first {_ in true}) != nil else { return }

        if render(context: context, entities: entities) {
            lastRendered = now
        }
    }
}
