/// Movement math for the dot. Contains no UI code, so it can be tested on its own.
struct Spring {
    var position: SIMD2<Double>
    var velocity: SIMD2<Double> = .zero

    /// Long frames are advanced in small steps so the motion feels the same
    /// at 60 Hz and 120 Hz.
    private static let maxStep = 1.0 / 240.0

    init(position: SIMD2<Double>) {
        self.position = position
    }

    mutating func advance(
        toward target: SIMD2<Double>, stiffness: Double, damping: Double, dt: Double
    ) {
        guard dt > 0 else { return }
        let steps = (dt / Self.maxStep).rounded(.up)
        let step = dt / steps
        for _ in 0..<Int(steps) {
            let acceleration = (target - position) * stiffness - velocity * damping
            velocity += acceleration * step
            position += velocity * step
        }
    }

    /// Jumps straight to a point and stops there.
    mutating func snap(to target: SIMD2<Double>) {
        position = target
        velocity = .zero
    }

    /// True once the dot is close enough, and slow enough, to count as arrived.
    func isSettled(at target: SIMD2<Double>) -> Bool {
        let offset = target - position
        return (offset * offset).sum() < 0.01 && (velocity * velocity).sum() < 1
    }
}
