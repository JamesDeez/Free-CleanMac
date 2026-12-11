import SwiftUI
import AppKit
import CleanMacCore

// MARK: - Per-Module Luminous Tahoe Glass Atmospheres

enum AtmosphericPalette: Equatable {
    case coralFlame       // 1. Smart Scan        (#FF5E62)
    case sunsetTangerine  // 2. System Junk       (#FF9966)
    case solarMarigold    // 3. Protection        (#FFC857)
    case mintLeaf         // 4. Space Lens        (#52D681)
    case lagoonTeal       // 5. Large & Old Files (#2EC4B6)
    case ceruleanSky      // 6. Uninstaller       (#3A86FF)
    case electricIndigo   // 7. Optimization      (#6C5CE7)
    case orchidPulse      // 8. Maintenance       (#B565D8)
    case magentaRose      // 9. System Monitor    (#FF5D8F)
    case royalIndigo      // Menu Bar Popover

    /// Exact primary RGB color from the 9-step spectrum (0...1).
    private var baseRGB: (r: Double, g: Double, b: Double) {
        switch self {
        case .coralFlame:      return (255/255.0,  94/255.0,  98/255.0) // #FF5E62
        case .sunsetTangerine: return (255/255.0, 153/255.0, 102/255.0) // #FF9966
        case .solarMarigold:   return (255/255.0, 200/255.0,  87/255.0) // #FFC857
        case .mintLeaf:        return ( 82/255.0, 214/255.0, 129/255.0) // #52D681
        case .lagoonTeal:      return ( 46/255.0, 196/255.0, 182/255.0) // #2EC4B6
        case .ceruleanSky:     return ( 58/255.0, 134/255.0, 255/255.0) // #3A86FF
        case .electricIndigo:  return (108/255.0,  92/255.0, 231/255.0) // #6C5CE7
        case .orchidPulse:     return (181/255.0, 101/255.0, 216/255.0) // #B565D8
        case .magentaRose:     return (255/255.0,  93/255.0, 143/255.0) // #FF5D8F
        case .royalIndigo:     return ( 68/255.0,  76/255.0, 198/255.0)
        }
    }

    var primaryColor: Color {
        let c = baseRGB
        return Color(red: c.r, green: c.g, blue: c.b)
    }

    /// Slightly darkened jewel shade for legible white typography over translucent glass.
    var topLeading: Color {
        let c = baseRGB
        let scale = (self == .solarMarigold || self == .mintLeaf || self == .sunsetTangerine) ? 0.56 : 0.68
        return Color(red: c.r * scale, green: c.g * scale, blue: c.b * scale)
    }

    var centerGlow: Color {
        let c = baseRGB
        let scale = (self == .solarMarigold || self == .mintLeaf || self == .sunsetTangerine) ? 0.44 : 0.54
        return Color(red: c.r * scale, green: c.g * scale, blue: c.b * scale)
    }

    var bottomTrailing: Color {
        let c = baseRGB
        return Color(red: c.r * 0.22, green: c.g * 0.22, blue: c.b * 0.22)
    }

    var highlightAccent: Color {
        primaryColor
    }

    static let spectrumRGB: [(r: Double, g: Double, b: Double)] = [
        (255/255.0,  94/255.0,  98/255.0), // 1. Coral Flame
        (255/255.0, 153/255.0, 102/255.0), // 2. Sunset Tangerine
        (255/255.0, 200/255.0,  87/255.0), // 3. Solar Marigold
        ( 82/255.0, 214/255.0, 129/255.0), // 4. Mint Leaf
        ( 46/255.0, 196/255.0, 182/255.0), // 5. Lagoon Teal
        ( 58/255.0, 134/255.0, 255/255.0), // 6. Cerulean Sky
        (108/255.0,  92/255.0, 231/255.0), // 7. Electric Indigo
        (181/255.0, 101/255.0, 216/255.0), // 8. Orchid Pulse
        (255/255.0,  93/255.0, 143/255.0)  // 9. Magenta Rose
    ]

    static func interpolatedSpectrumColor(at position: Double, brightness: Double) -> Color {
        let count = spectrumRGB.count
        let wrapped = ((position.truncatingRemainder(dividingBy: Double(count))) + Double(count))
            .truncatingRemainder(dividingBy: Double(count))
        let i0 = Int(floor(wrapped)) % count
        let i1 = (i0 + 1) % count
        let t = wrapped - floor(wrapped)
        // Smoothstep easing between neighboring stops so each of the 9 colors lingers gently before transitioning
        let smoothT = t * t * (3.0 - 2.0 * t)

        let a = spectrumRGB[i0]
        let b = spectrumRGB[i1]
        let r = (a.r + (b.r - a.r) * smoothT) * brightness
        let g = (a.g + (b.g - a.g) * smoothT) * brightness
        let bl = (a.b + (b.b - a.b) * smoothT) * brightness
        return Color(red: r, green: g, blue: bl)
    }
}

/// Continuously morphs the translucent Tahoe glass backdrop smoothly through all 9 spectrum colors in phase sync.
struct SpectrumGlassBackdrop: View {
    var material: NSVisualEffectView.Material = .hudWindow
    var secondsPerColor: Double = 3.2

    var body: some View {
        ZStack {
            VisualEffectBackdrop(material: material, blendingMode: .behindWindow)

            TimelineView(.animation(minimumInterval: 1.0 / 24.0)) { timeline in
                let pos = timeline.date.timeIntervalSinceReferenceDate / secondsPerColor
                let topColor = AtmosphericPalette.interpolatedSpectrumColor(at: pos, brightness: 0.62)
                let midColor = AtmosphericPalette.interpolatedSpectrumColor(at: pos + 0.45, brightness: 0.48)
                let bottomColor = AtmosphericPalette.interpolatedSpectrumColor(at: pos + 0.90, brightness: 0.24)

                LinearGradient(
                    colors: [
                        topColor.opacity(0.46),
                        midColor.opacity(0.40),
                        bottomColor.opacity(0.52)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
        }
        .ignoresSafeArea()
    }
}

// MARK: - macOS Tahoe Color Palette & Tokens

enum AppTheme {
    static let accentSky = Color(red: 0.46, green: 0.82, blue: 1.0)
    static let accentCyan = Color(red: 0.32, green: 0.86, blue: 0.98)
    static let accentViolet = Color(red: 0.64, green: 0.48, blue: 1.0)
    static let accentMagenta = Color(red: 0.94, green: 0.42, blue: 0.78)
    static let accentEmerald = Color(red: 0.28, green: 0.88, blue: 0.64)
    static let accentAmber = Color(red: 0.98, green: 0.78, blue: 0.30)
    static let accentCoral = Color(red: 0.98, green: 0.44, blue: 0.48)

    static let heroGradient = LinearGradient(
        colors: [accentSky, accentViolet],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let cleanGradient = LinearGradient(
        colors: [accentEmerald, accentSky],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let dangerGradient = LinearGradient(
        colors: [accentCoral, accentMagenta],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let specularRim = LinearGradient(
        colors: [
            Color.white.opacity(0.34),
            Color.white.opacity(0.12),
            Color.white.opacity(0.05),
            Color.white.opacity(0.18)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static func healthColor(for status: MacHealthStatus) -> Color {
        switch status {
        case .excellent: return accentSky
        case .good: return accentEmerald
        case .attention: return accentAmber
        }
    }
}

// MARK: - Native NSVisualEffectView Backdrop (Behind-Window Frosted Glass)

struct VisualEffectBackdrop: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .hudWindow
    var blendingMode: NSVisualEffectView.BlendingMode = .behindWindow
    var isEmphasized: Bool = false

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        view.isEmphasized = isEmphasized
        view.appearance = NSAppearance(named: .darkAqua)
        DispatchQueue.main.async {
            view.window?.appearance = NSAppearance(named: .darkAqua)
        }
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
        nsView.state = .active
        nsView.isEmphasized = isEmphasized
        nsView.appearance = NSAppearance(named: .darkAqua)
        nsView.window?.appearance = NSAppearance(named: .darkAqua)
    }
}

/// Configures the hosting NSWindow to be genuinely transparent & glass-backed like native macOS Tahoe apps.
struct WindowGlassConfigurator: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            guard let window = view.window else { return }
            window.appearance = NSAppearance(named: .darkAqua)
            window.isOpaque = false
            window.backgroundColor = .clear
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
            window.styleMask.insert(.fullSizeContentView)
            window.isMovableByWindowBackground = false
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {}
}

/// Lush, smooth translucent macOS Tahoe glass backdrop with an even edge-to-edge gradient that shifts color per module.
struct TahoeCanvasBackdrop: View {
    var material: NSVisualEffectView.Material = .hudWindow
    var palette: AtmosphericPalette = .royalIndigo
    var tintStrength: Double = 1.0

    var body: some View {
        ZStack {
            VisualEffectBackdrop(material: material, blendingMode: .behindWindow)

            // Airier, more transparent edge-to-edge jewel-toned glass veil so the blurred desktop shines through clearly
            LinearGradient(
                colors: [
                    palette.topLeading.opacity(0.46 * tintStrength),
                    palette.centerGlow.opacity(0.40 * tintStrength),
                    palette.bottomTrailing.opacity(0.52 * tintStrength)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
        .animation(.easeInOut(duration: 0.45), value: palette)
        .ignoresSafeArea()
    }
}

// MARK: - macOS 26 Tahoe Liquid Glass Modifiers

extension View {
    /// Applies native macOS 26 smoked Liquid Glass (`glassEffect(.clear)`) with high-contrast dark tint and specular rim.
    @ViewBuilder
    func tahoeGlassSurface(
        cornerRadius: CGFloat = 16,
        tint: Color? = nil,
        interactive: Bool = false
    ) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let darkFill = tint ?? Color.black.opacity(0.16)
        if #available(macOS 26.0, *) {
            let base: Glass = interactive ? .clear.interactive() : .clear
            self
                .background(shape.fill(darkFill))
                .glassEffect(base.tint(darkFill), in: shape)
                .overlay(shape.strokeBorder(AppTheme.specularRim, lineWidth: 0.75))
                .contentShape(shape)
        } else {
            self
                .background(
                    shape
                        .fill(.ultraThinMaterial)
                        .overlay(shape.fill(darkFill))
                )
                .overlay(
                    shape.strokeBorder(AppTheme.specularRim, lineWidth: 0.85)
                )
                .contentShape(shape)
        }
    }

    @ViewBuilder
    func tahoeGlassPill(tint: Color? = nil, interactive: Bool = true) -> some View {
        let fill = tint ?? Color.white.opacity(0.12)
        if #available(macOS 26.0, *) {
            let base: Glass = interactive ? .clear.interactive() : .clear
            self
                .background(Capsule().fill(fill))
                .glassEffect(base.tint(fill), in: Capsule())
                .overlay(Capsule().strokeBorder(AppTheme.specularRim, lineWidth: 0.75))
                .contentShape(Capsule())
        } else {
            self
                .background(
                    Capsule()
                        .fill(.ultraThinMaterial)
                        .overlay(Capsule().fill(fill))
                )
                .overlay(
                    Capsule().strokeBorder(AppTheme.specularRim, lineWidth: 0.8)
                )
                .contentShape(Capsule())
        }
    }

    @ViewBuilder
    func tahoeGlassCircle(tint: Color? = nil, interactive: Bool = true) -> some View {
        let fill = tint ?? Color.white.opacity(0.12)
        if #available(macOS 26.0, *) {
            let base: Glass = interactive ? .clear.interactive() : .clear
            self
                .glassEffect(base.tint(fill), in: Circle())
                .overlay(Circle().strokeBorder(AppTheme.specularRim, lineWidth: 0.85))
                .contentShape(Circle())
        } else {
            self
                .background(
                    Circle()
                        .fill(.ultraThinMaterial)
                        .overlay(Circle().fill(fill))
                )
                .overlay(
                    Circle().strokeBorder(AppTheme.specularRim, lineWidth: 0.85)
                )
                .contentShape(Circle())
        }
    }
}

/// Wraps sibling glass cards in macOS 26's native `GlassEffectContainer` for unified Liquid Glass refraction.
struct TahoeGlassGroup<Content: View>: View {
    var spacing: CGFloat = 12
    @ViewBuilder let content: () -> Content

    var body: some View {
        if #available(macOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) {
                content()
            }
        } else {
            content()
        }
    }
}

// MARK: - Reusable Tahoe Glass Card

struct GlassCard<Content: View>: View {
    var padding: CGFloat = 16
    var cornerRadius: CGFloat = 16
    var tint: Color? = nil
    var interactive: Bool = false
    @ViewBuilder let content: () -> Content

    var body: some View {
        content()
            .padding(padding)
            .tahoeGlassSurface(cornerRadius: cornerRadius, tint: tint, interactive: interactive)
    }
}

// MARK: - Flagship CleanMyMac-Style 3D Liquid Glass Hero Emblem

struct GlassHeroEmblem: View {
    let iconName: String
    let accentColor: Color
    var secondaryColor: Color = AppTheme.accentSky
    var isAnimating: Bool = false

    @State private var breathe = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 48, style: .continuous)

        ZStack {
            // Smooth, even diagonal jewel gradient across the entire glass squircle (no bright hot-spots)
            shape
                .fill(
                    LinearGradient(
                        colors: [
                            secondaryColor.opacity(0.66),
                            accentColor.opacity(0.62),
                            accentColor.opacity(0.42)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            // Crisp floating symbol
            Image(systemName: iconName)
                .font(.system(size: 74, weight: .medium))
                .foregroundStyle(.white.opacity(0.95))
                .shadow(color: Color.black.opacity(0.20), radius: 10, y: 4)
        }
        .frame(width: 196, height: 196)
        .tahoeGlassSurface(cornerRadius: 48, tint: accentColor.opacity(0.14), interactive: false)
        .overlay(
            shape.strokeBorder(
                LinearGradient(
                    colors: [
                        Color.white.opacity(0.58),
                        Color.white.opacity(0.18),
                        secondaryColor.opacity(0.35)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                lineWidth: 1.5
            )
        )
        .shadow(color: Color.black.opacity(0.34), radius: 26, y: 14)
        .scaleEffect(isAnimating && breathe ? 1.03 : 1.0)
        .animation(
            isAnimating ? .easeInOut(duration: 1.1).repeatForever(autoreverses: true) : .default,
            value: breathe
        )
        .onAppear { breathe = true }
    }
}

// MARK: - Directional Sidebar Navigation Environment

private struct NavigationDirectionKey: EnvironmentKey {
    static let defaultValue: Int = 1 // +1 moving down sidebar, -1 moving up
}

extension EnvironmentValues {
    var sectionNavigationDirection: Int {
        get { self[NavigationDirectionKey.self] }
        set { self[NavigationDirectionKey.self] = newValue }
    }
}

// MARK: - Flagship CleanMyMac-Style 2-Column Module Hero Stage

struct HeroFeatureRow: Identifiable {
    let id = UUID()
    let icon: String
    let title: String
}

struct ModuleHeroStage: View {
    let title: String
    let subtitle: String
    let emblemIcon: String
    let accentColor: Color
    let secondaryColor: Color
    let features: [HeroFeatureRow]
    let buttonTitle: String
    var secondaryButtonTitle: String? = nil
    var isScanning: Bool = false
    var statusText: String = ""
    let onPrimaryAction: () -> Void
    var onSecondaryAction: (() -> Void)? = nil

    @Environment(\.sectionNavigationDirection) private var direction
    @State private var appeared = false

    private var dirSign: CGFloat { direction >= 0 ? 1.0 : -1.0 }

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 24)

            HStack(alignment: .center, spacing: 46) {
                GlassHeroEmblem(
                    iconName: emblemIcon,
                    accentColor: accentColor,
                    secondaryColor: secondaryColor,
                    isAnimating: isScanning
                )
                .offset(y: appeared ? 0 : dirSign * 44)
                .scaleEffect(appeared ? 1.0 : 0.90)
                .opacity(appeared ? 1.0 : 0.0)
                .animation(.spring(response: 0.46, dampingFraction: 0.80), value: appeared)

                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(title)
                            .font(.system(size: 34, weight: .light, design: .rounded))
                            .foregroundStyle(.white)

                        Text(subtitle)
                            .font(.system(size: 13.5, weight: .regular))
                            .foregroundStyle(.white.opacity(0.78))
                            .lineSpacing(3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .offset(y: appeared ? 0 : dirSign * 22)
                    .opacity(appeared ? 1.0 : 0.0)
                    .animation(.spring(response: 0.44, dampingFraction: 0.84).delay(0.03), value: appeared)

                    VStack(alignment: .leading, spacing: 13) {
                        ForEach(Array(features.enumerated()), id: \.element.id) { index, feature in
                            HStack(spacing: 12) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                                        .fill(
                                            LinearGradient(
                                                colors: [secondaryColor.opacity(0.55), accentColor.opacity(0.35)],
                                                startPoint: .topLeading,
                                                endPoint: .bottomTrailing
                                            )
                                        )
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                                .strokeBorder(Color.white.opacity(0.32), lineWidth: 0.75)
                                        )
                                        .frame(width: 28, height: 28)

                                    Image(systemName: feature.icon)
                                        .font(.system(size: 12.5, weight: .semibold))
                                        .foregroundStyle(.white)
                                }

                                Text(feature.title)
                                    .font(.system(size: 13.5, weight: .medium))
                                    .foregroundStyle(.white.opacity(0.92))
                            }
                            .offset(y: appeared ? 0 : dirSign * 18)
                            .opacity(appeared ? 1.0 : 0.0)
                            .animation(.spring(response: 0.42, dampingFraction: 0.84).delay(0.06 + Double(index) * 0.045), value: appeared)
                        }
                    }
                    .padding(.top, 4)

                    if let secondaryButtonTitle, let onSecondaryAction {
                        Button(action: onSecondaryAction) {
                            Text(secondaryButtonTitle)
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundStyle(AppTheme.accentSky)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 6)
                                .tahoeGlassPill()
                        }
                        .buttonStyle(.plain)
                        .padding(.top, 4)
                        .opacity(appeared ? 1.0 : 0.0)
                        .animation(.easeOut(duration: 0.28).delay(0.18), value: appeared)
                    }
                }
                .frame(maxWidth: 340, alignment: .leading)
            }
            .padding(.horizontal, 36)

            Spacer(minLength: 24)

            // Bottom-Center Iconic Floating Glossy Scan Button
            VStack(spacing: 10) {
                if !statusText.isEmpty {
                    Text(statusText)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(.white.opacity(0.84))
                        .transition(.opacity)
                }

                GlossyScanButton(
                    title: buttonTitle,
                    accentColor: accentColor,
                    secondaryColor: secondaryColor,
                    isScanning: isScanning,
                    action: onPrimaryAction
                )
                .scaleEffect(appeared ? 1.0 : 0.90)
                .offset(y: appeared ? 0 : dirSign * 14)
                .opacity(appeared ? 1.0 : 0.0)
                .animation(.spring(response: 0.42, dampingFraction: 0.82).delay(0.08), value: appeared)
            }
            .padding(.bottom, 34)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear {
            appeared = true
        }
    }
}

/// CleanMyMac-inspired compact glossy circular floating Scan / Clean button anchored at bottom-center.
struct GlossyScanButton: View {
    let title: String
    let accentColor: Color
    var secondaryColor: Color = AppTheme.accentSky
    var isScanning: Bool = false
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            ZStack {
                // Soft glow underneath
                Circle()
                    .fill(secondaryColor.opacity(isHovered ? 0.45 : 0.28))
                    .frame(width: 102, height: 102)
                    .blur(radius: 14)

                // Glossy Liquid Glass orb
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [
                                    secondaryColor.opacity(0.85),
                                    accentColor.opacity(0.82)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )

                    // Upper glass shine
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [Color.white.opacity(0.38), Color.clear],
                                startPoint: .top,
                                endPoint: .center
                            )
                        )
                        .padding(2)
                }
                .frame(width: 84, height: 84)
                .tahoeGlassCircle(tint: accentColor.opacity(0.28), interactive: true)
                .overlay(
                    Circle()
                        .strokeBorder(Color.white.opacity(isHovered ? 0.72 : 0.46), lineWidth: 1.25)
                )
                .shadow(color: Color.black.opacity(0.35), radius: 14, y: 8)
                .scaleEffect(isHovered ? 1.05 : 1.0)
                .animation(.spring(response: 0.25, dampingFraction: 0.72), value: isHovered)

                if isScanning {
                    ProgressView()
                        .controlSize(.regular)
                        .tint(.white)
                } else {
                    Text(title)
                        .font(.system(size: 16, weight: .medium, design: .rounded))
                        .foregroundStyle(.white)
                }
            }
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}

// MARK: - Circular Metric Ring

struct MetricRing: View {
    let progress: Double
    let color: Color
    let lineWidth: CGFloat
    let centerText: String
    let caption: String

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.white.opacity(0.14), lineWidth: lineWidth)

            Circle()
                .trim(from: 0, to: min(1, max(0, progress)))
                .stroke(
                    color,
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(.easeOut(duration: 0.45), value: progress)

            VStack(spacing: 1) {
                Text(centerText)
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
                if !caption.isEmpty {
                    Text(caption)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.white.opacity(0.65))
                }
            }
        }
    }
}

// MARK: - Mini Sparkline Chart

struct SparklineChart: View {
    let values: [Double]
    let color: Color

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let points = values.isEmpty ? [0.0] : values

            ZStack {
                Path { path in
                    guard points.count > 1 else { return }
                    let step = w / CGFloat(points.count - 1)
                    path.move(to: CGPoint(x: 0, y: h))
                    for (idx, val) in points.enumerated() {
                        let x = CGFloat(idx) * step
                        let y = h - (CGFloat(min(100, max(0, val))) / 100.0) * h
                        path.addLine(to: CGPoint(x: x, y: y))
                    }
                    path.addLine(to: CGPoint(x: w, y: h))
                    path.closeSubpath()
                }
                .fill(
                    LinearGradient(
                        colors: [color.opacity(0.32), color.opacity(0.01)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

                Path { path in
                    guard points.count > 1 else { return }
                    let step = w / CGFloat(points.count - 1)
                    for (idx, val) in points.enumerated() {
                        let x = CGFloat(idx) * step
                        let y = h - (CGFloat(min(100, max(0, val))) / 100.0) * h
                        if idx == 0 {
                            path.move(to: CGPoint(x: x, y: y))
                        } else {
                            path.addLine(to: CGPoint(x: x, y: y))
                        }
                    }
                }
                .stroke(color, style: StrokeStyle(lineWidth: 1.75, lineCap: .round, lineJoin: .round))
            }
        }
    }
}

// MARK: - macOS Helpers

enum MacSystemHelper {
    static func revealInFinder(_ url: URL) {
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    static func openFullDiskAccessSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles") {
            NSWorkspace.shared.open(url)
        }
    }

    static func appIcon(for url: URL) -> NSImage {
        NSWorkspace.shared.icon(forFile: url.path)
    }

    static func pickFolder(startingAt initial: URL? = nil) -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.directoryURL = initial
        panel.prompt = "Analyze Folder"
        return panel.runModal() == .OK ? panel.url : nil
    }

    static func quitRunningApp(bundleIdentifier: String) -> Bool {
        let apps = NSWorkspace.shared.runningApplications.filter { $0.bundleIdentifier == bundleIdentifier }
        var ok = true
        for app in apps {
            if !app.terminate() {
                ok = false
            }
        }
        return ok
    }

    static func pickFileOrFolder(startingAt initial: URL? = nil, prompt: String = "Select") -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = true
        panel.allowsMultipleSelection = false
        panel.directoryURL = initial
        panel.prompt = prompt
        return panel.runModal() == .OK ? panel.url : nil
    }

    static func ejectVolume(_ url: URL) -> Bool {
        do {
            try NSWorkspace.shared.unmountAndEjectDevice(at: url)
            return true
        } catch {
            return false
        }
    }
}
