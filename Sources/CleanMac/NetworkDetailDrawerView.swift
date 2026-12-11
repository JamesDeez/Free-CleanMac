import SwiftUI
import CleanMacCore

struct NetworkDetailDrawerView: View {
    @Bindable var state: AppState
    let onClose: () -> Void

    private var displayedMbps: Double {
        if state.isRunningSpeedTest {
            return state.liveSpeedTestMbps
        }
        return state.lastSpeedTestResult?.downloadMbps ?? 0
    }

    private var securityRatingColor: Color {
        switch state.metrics.wifiSecurityRating {
        case "Excellent": return AppTheme.accentEmerald
        case "Good": return AppTheme.accentSky
        case "Fair": return AppTheme.accentAmber
        default: return AppTheme.accentCoral
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header
            HStack {
                Text("Network")
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.96))
                Spacer()
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.white.opacity(0.75))
                        .frame(width: 24, height: 24)
                        .tahoeGlassCircle()
                }
                .buttonStyle(.plain)
                .help("Close Network Panel")
            }

            // Wi-Fi Identity & Security Card
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    Image(systemName: state.metrics.networkName == "Offline" ? "wifi.slash" : "wifi")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.92))
                        .frame(width: 24, height: 24)
                        .background(Circle().fill(Color.white.opacity(0.10)))

                    VStack(alignment: .leading, spacing: 1) {
                        Text(state.metrics.networkName)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.96))
                        Text(state.metrics.networkConnectionType)
                            .font(.system(size: 10.5))
                            .foregroundStyle(.white.opacity(0.62))
                    }
                    Spacer()
                }

                securityDescriptionText
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.78))
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(11)
            .tahoeGlassSurface(cornerRadius: 14)

            // Download & Upload Live Sparkline Cards
            HStack(spacing: 10) {
                throughputCard(
                    title: "Download",
                    totalText: ByteFormatter.format(Int64(state.metrics.networkTotalInBytes)),
                    rateText: ByteFormatter.formatSpeed(state.metrics.networkInBytesPerSec),
                    values: state.networkDownloadHistory,
                    color: AppTheme.accentSky
                )

                throughputCard(
                    title: "Upload",
                    totalText: ByteFormatter.format(Int64(state.metrics.networkTotalOutBytes)),
                    rateText: ByteFormatter.formatSpeed(state.metrics.networkOutBytesPerSec),
                    values: state.networkUploadHistory,
                    color: AppTheme.accentCoral
                )
            }

            // Test Your Connection Section
            VStack(alignment: .leading, spacing: 10) {
                Text("Test Your Connection")
                    .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.96))

                HStack(alignment: .center, spacing: 14) {
                    Button {
                        if state.isRunningSpeedTest {
                            state.stopNetworkSpeedTest()
                        } else {
                            state.runNetworkSpeedTest()
                        }
                    } label: {
                        SegmentedSpeedGauge(
                            mbps: displayedMbps,
                            isTesting: state.isRunningSpeedTest
                        )
                        .frame(width: 112, height: 112)
                    }
                    .buttonStyle(.plain)
                    .help(state.isRunningSpeedTest ? "Stop speed test" : "Start speed test")

                    VStack(alignment: .leading, spacing: 7) {
                        if let result = state.lastSpeedTestResult, !state.isRunningSpeedTest {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Latest Results")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(.white.opacity(0.95))

                                HStack(spacing: 5) {
                                    Image(systemName: "arrow.down")
                                        .font(.system(size: 9.5, weight: .bold))
                                        .foregroundStyle(AppTheme.accentSky)
                                    Text(String(format: "%.1f Mbps", result.downloadMbps))
                                        .font(.system(size: 11.5, weight: .semibold))
                                        .monospacedDigit()
                                        .foregroundStyle(.white.opacity(0.92))
                                }

                                HStack(spacing: 5) {
                                    Image(systemName: "arrow.up")
                                        .font(.system(size: 9.5, weight: .bold))
                                        .foregroundStyle(AppTheme.accentCoral)
                                    Text(String(format: "%.1f Mbps", result.uploadMbps))
                                        .font(.system(size: 11.5, weight: .semibold))
                                        .monospacedDigit()
                                        .foregroundStyle(.white.opacity(0.92))
                                }

                                if let rpm = result.responsivenessRPM {
                                    Text("\(rpm) RPM responsiveness")
                                        .font(.system(size: 10))
                                        .foregroundStyle(.white.opacity(0.6))
                                }
                            }
                        } else {
                            VStack(alignment: .leading, spacing: 3) {
                                Text("How it works")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(.white.opacity(0.95))

                                Text("Uses Apple's built-in networkQuality test to measure real download & upload speed.")
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(.white.opacity(0.65))
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }

                        if let err = state.speedTestError, !state.isRunningSpeedTest {
                            Text(err)
                                .font(.system(size: 10))
                                .foregroundStyle(AppTheme.accentCoral)
                                .lineLimit(2)
                        }

                        Button {
                            if state.isRunningSpeedTest {
                                state.stopNetworkSpeedTest()
                            } else {
                                state.runNetworkSpeedTest()
                            }
                        } label: {
                            HStack(spacing: 5) {
                                if state.isRunningSpeedTest {
                                    ProgressView()
                                        .controlSize(.mini)
                                    Text("Stop")
                                } else {
                                    Text(state.lastSpeedTestResult == nil ? "Test Speed" : "Test Again")
                                }
                            }
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(state.isRunningSpeedTest ? .white : AppTheme.accentSky)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 5)
                            .tahoeGlassPill(
                                tint: (state.isRunningSpeedTest ? AppTheme.accentCoral : AppTheme.accentSky).opacity(0.24)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(.horizontal, 2)

            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(width: 344, height: 422, alignment: .topLeading)
        .background(SpectrumGlassBackdrop(material: .hudWindow))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(AppTheme.specularRim, lineWidth: 0.9)
        )
        .preferredColorScheme(.dark)
    }

    private var securityDescriptionText: Text {
        let rating = state.metrics.wifiSecurityRating
        let advice = (rating == "Weak" || rating == "Offline")
            ? " Consider using a VPN."
            : " Safe to continue using."

        return Text("Security uses ")
            + Text(state.metrics.wifiSecurityLabel).fontWeight(.semibold).foregroundStyle(.white)
            + Text(" and is rated ")
            + Text(rating).fontWeight(.semibold).foregroundStyle(securityRatingColor)
            + Text(".\(advice)")
    }

    private func throughputCard(
        title: String,
        totalText: String,
        rateText: String,
        values: [Double],
        color: Color
    ) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white.opacity(0.94))

            HStack {
                Text(totalText)
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.58))
                Spacer()
                Text(rateText)
                    .font(.system(size: 10, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(.white.opacity(0.84))
            }
            .lineLimit(1)

            NetworkAreaSparkline(values: values, color: color)
                .frame(height: 36)
                .padding(.top, 2)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .tahoeGlassSurface(cornerRadius: 14)
    }
}

// MARK: - Auto-Scaling Network Area Sparkline

private struct NetworkAreaSparkline: View {
    let values: [Double]
    let color: Color

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let samples = values.isEmpty ? [0.0, 0.0] : values
            let peak = max(samples.max() ?? 1.0, 16_384.0)

            ZStack {
                Path { path in
                    path.move(to: CGPoint(x: 0, y: h - 1))
                    path.addLine(to: CGPoint(x: w, y: h - 1))
                }
                .stroke(color.opacity(0.28), lineWidth: 1)

                Path { path in
                    guard samples.count > 1 else { return }
                    let step = w / CGFloat(samples.count - 1)
                    path.move(to: CGPoint(x: 0, y: h))
                    for (idx, val) in samples.enumerated() {
                        let x = CGFloat(idx) * step
                        let norm = min(1.0, max(0.0, val / peak))
                        let y = (h - 2) - CGFloat(norm) * (h - 5)
                        path.addLine(to: CGPoint(x: x, y: y))
                    }
                    path.addLine(to: CGPoint(x: w, y: h))
                    path.closeSubpath()
                }
                .fill(
                    LinearGradient(
                        colors: [color.opacity(0.38), color.opacity(0.02)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

                Path { path in
                    guard samples.count > 1 else { return }
                    let step = w / CGFloat(samples.count - 1)
                    for (idx, val) in samples.enumerated() {
                        let x = CGFloat(idx) * step
                        let norm = min(1.0, max(0.0, val / peak))
                        let y = (h - 2) - CGFloat(norm) * (h - 5)
                        if idx == 0 {
                            path.move(to: CGPoint(x: x, y: y))
                        } else {
                            path.addLine(to: CGPoint(x: x, y: y))
                        }
                    }
                }
                .stroke(color, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
            }
        }
    }
}

// MARK: - Segmented Radial Speedometer Gauge

private struct SegmentedSpeedGauge: View {
    let mbps: Double
    let isTesting: Bool

    private let totalSegments = 38

    private var normalizedFill: Double {
        guard mbps > 0.05 else { return isTesting ? 0.10 : 0 }
        let logVal = log10(mbps + 1.0) / log10(1001.0)
        return min(1.0, max(0.06, logVal))
    }

    var body: some View {
        TimelineView(.animation(paused: !isTesting)) { timeline in
            let sweepHead: Double = {
                guard isTesting else { return -1 }
                let t = timeline.date.timeIntervalSinceReferenceDate
                return (t * 0.85).truncatingRemainder(dividingBy: 1.0)
            }()

            ZStack {
                Circle()
                    .fill(Color.black.opacity(0.34))
                    .overlay(
                        Circle().strokeBorder(AppTheme.specularRim, lineWidth: 0.7)
                    )

                Canvas { context, size in
                    let center = CGPoint(x: size.width / 2, y: size.height / 2)
                    let outerRadius = min(size.width, size.height) * 0.455
                    let innerRadius = outerRadius - 10
                    let activeCount = Int(round(normalizedFill * Double(totalSegments)))

                    for i in 0..<totalSegments {
                        let fraction = Double(i) / Double(totalSegments)
                        let angle = Angle.degrees(fraction * 360.0 - 90.0)
                        let cosA = cos(angle.radians)
                        let sinA = sin(angle.radians)

                        let start = CGPoint(
                            x: center.x + CGFloat(cosA) * innerRadius,
                            y: center.y + CGFloat(sinA) * innerRadius
                        )
                        let end = CGPoint(
                            x: center.x + CGFloat(cosA) * outerRadius,
                            y: center.y + CGFloat(sinA) * outerRadius
                        )

                        var tick = Path()
                        tick.move(to: start)
                        tick.addLine(to: end)

                        let isLit = i < activeCount
                        let sweepProximity: Double = {
                            guard sweepHead >= 0 else { return 0 }
                            var dist = sweepHead - fraction
                            if dist < 0 { dist += 1.0 }
                            return dist < 0.22 ? (1.0 - dist / 0.22) : 0
                        }()

                        let strokeColor: Color
                        if isLit {
                            strokeColor = Color(
                                red: 0.34 + 0.16 * fraction,
                                green: 0.87,
                                blue: 0.98 - 0.10 * fraction
                            )
                        } else if sweepProximity > 0 {
                            strokeColor = AppTheme.accentCyan.opacity(0.14 + 0.52 * sweepProximity)
                        } else {
                            strokeColor = Color.white.opacity(0.11)
                        }

                        context.stroke(
                            tick,
                            with: .color(strokeColor),
                            style: StrokeStyle(lineWidth: 2.2, lineCap: .round)
                        )
                    }
                }
                .animation(.easeOut(duration: 0.35), value: normalizedFill)

                VStack(spacing: 1) {
                    if mbps > 0.05 || isTesting {
                        Text(String(format: "%.1f", mbps))
                            .font(.system(size: 19, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .contentTransition(.numericText())
                            .animation(.easeOut(duration: 0.25), value: mbps)
                            .foregroundStyle(.white)
                        Text("Mbps")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(.white.opacity(0.62))
                    } else {
                        Image(systemName: "gauge.with.needle.fill")
                            .font(.system(size: 18))
                            .foregroundStyle(AppTheme.accentSky)
                        Text("Start")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.9))
                    }
                }
            }
            .contentShape(Circle())
        }
    }
}
