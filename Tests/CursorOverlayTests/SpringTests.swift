import Testing

@testable import CursorOverlay

private let target = SIMD2(300.0, -120.0)

private func run(seconds: Double, fps: Double) -> Spring {
    var spring = Spring(position: .zero)
    for _ in 0..<Int((seconds * fps).rounded()) {
        spring.advance(toward: target, stiffness: 200, damping: 20, dt: 1 / fps)
    }
    return spring
}

@Test func settlesOnTarget() {
    #expect(!run(seconds: 0.1, fps: 120).isSettled(at: target))
    #expect(run(seconds: 2, fps: 120).isSettled(at: target))
}

@Test func motionMatchesAcrossRefreshRates() {
    let slow = run(seconds: 0.2, fps: 60).position
    let fast = run(seconds: 0.2, fps: 120).position
    #expect(abs(slow.x - fast.x) < 0.001)
}

@Test func zeroTimeStepDoesNothing() {
    var spring = Spring(position: .zero)
    spring.advance(toward: target, stiffness: 200, damping: 20, dt: 0)
    #expect(spring.position == .zero)
}
