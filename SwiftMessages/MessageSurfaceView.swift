import UIKit

/// A message background with system Liquid Glass and a configurable legacy material.
/// Add custom message content to `contentView`.
public final class MessageSurfaceView: UIVisualEffectView {
    private let fallbackEffect: UIVisualEffect?
    private var radius: CGFloat
    private var roundedCorners: UIRectCorner = .allCorners

    var glassTint: UIColor? {
        didSet {
            if glassTint != oldValue { refreshMaterial() }
        }
    }

    public init(cornerRadius: CGFloat = 0, fallbackEffect: UIVisualEffect? = nil) {
        self.radius = cornerRadius
        self.fallbackEffect = fallbackEffect
        super.init(effect: nil)
        updateCorners()
        refreshMaterial()
        if Self.supportsLiquidGlass {
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(refreshMaterial),
                name: UIAccessibility.reduceTransparencyStatusDidChangeNotification,
                object: nil
            )
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Use init(cornerRadius:fallbackEffect:)") }

    static var supportsLiquidGlass: Bool {
        #if compiler(>=6.2) && !os(visionOS)
        if #available(iOS 26.0, *) { return true }
        #endif
        return false
    }

    func updateCorners(radius: CGFloat, roundedCorners: UIRectCorner) {
        guard radius != self.radius || roundedCorners != self.roundedCorners else { return }
        self.radius = radius
        self.roundedCorners = roundedCorners
        updateCorners()
    }

    private func updateCorners() {
        #if compiler(>=6.2) && !os(visionOS)
        if #available(iOS 26.0, *) {
            let radius = UICornerRadius.fixed(Double(radius))
            let square = UICornerRadius.fixed(0)
            cornerConfiguration = .corners(
                topLeftRadius: roundedCorners.contains(.topLeft) ? radius : square,
                topRightRadius: roundedCorners.contains(.topRight) ? radius : square,
                bottomLeftRadius: roundedCorners.contains(.bottomLeft) ? radius : square,
                bottomRightRadius: roundedCorners.contains(.bottomRight) ? radius : square
            )
            return
        }
        #endif
        layer.cornerRadius = radius
        layer.cornerCurve = .continuous
        clipsToBounds = radius > 0
    }

    @objc private func refreshMaterial() {
        updateMaterial(reduceTransparency: UIAccessibility.isReduceTransparencyEnabled)
    }

    func updateMaterial(reduceTransparency: Bool) {
        #if compiler(>=6.2) && !os(visionOS)
        if #available(iOS 26.0, *) {
            if reduceTransparency {
                effect = nil
                backgroundColor = .secondarySystemBackground
            } else {
                let glass = UIGlassEffect(style: .regular)
                glass.isInteractive = false
                glass.tintColor = glassTint
                backgroundColor = .clear
                effect = glass
            }
            return
        }
        #endif
        effect = fallbackEffect
    }
}
