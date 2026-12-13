import SwiftUI
import AppKit
import CleanMacCore

struct BatteryEnergyDrawerView: View {
    @Bindable var state: AppState
    let onClose: () -> Void

    private var details: BatteryHealthDetails {
        state.metrics.batteryDetails
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header
            HStack {
                Text("Battery & Energy")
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
                .help("Close Battery Panel")
            }

            // Battery Overview & Power Draw Card
            VStack(alignment: .leading, spacing: 9) {
                HStack(alignment: .center) {
                    HStack(spacing: 9) {
                        Image(systemName: state.metrics.batteryIsCharging ? "battery.100.bolt" : "battery.75")
                            .font(.system(size: 17, weight: .medium))
                            .foregroundStyle(state.metrics.batteryIsCharging ? AppTheme.accentEmerald : AppTheme.accentSky)

                        VStack(alignment: .leading, spacing: 1) {
                            HStack(spacing: 6) {
                                Text(state.metrics.batteryPercent.map { "\($0)%" } ?? "AC Power")
                                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                                    .monospacedDigit()
                                    .foregroundStyle(.white)
                                Text("• \(state.metrics.batteryTimeDescription)")
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(.white.opacity(0.70))
                                    .lineLimit(1)
                            }
                            if let health = details.healthPercent, let cycles = details.cycleCount {
                                Text("Health: \(health)%  •  \(cycles) cycles")
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(.white.opacity(0.56))
                            } else {
                                Text(details.isExternalPower ? "Connected to power adapter" : "Running on battery")
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(.white.opacity(0.56))
                            }
                        }
                    }

                    Spacer(minLength: 4)

                    VStack(alignment: .trailing, spacing: 1) {
                        Text(String(format: "%.1f W", details.powerDrawWatts))
                            .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(powerTint(for: details.powerDrawWatts))
                        Text(details.isExternalPower ? "Est. Load" : "Power Draw")
                            .font(.system(size: 9.5))
                            .foregroundStyle(.white.opacity(0.54))
                    }
                }

                // Charge bar
                if let pct = state.metrics.batteryPercent {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.white.opacity(0.12))
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: pct <= 20
                                            ? [AppTheme.accentCoral, AppTheme.accentAmber]
                                            : [AppTheme.accentEmerald, AppTheme.accentSky],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(width: max(8, geo.size.width * CGFloat(pct) / 100.0))
                        }
                    }
                    .frame(height: 5)
                }
            }
            .padding(12)
            .tahoeGlassSurface(cornerRadius: 14)

            // Energy Consumers Header
            HStack {
                Text("Top Energy Consumers")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.95))
                Spacer()
                Text("Est. Battery Cost")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(.white.opacity(0.56))
            }
            .padding(.horizontal, 2)

            // Scrollable Per-App Energy List
            if state.metrics.topEnergyConsumers.isEmpty {
                VStack(spacing: 8) {
                    Spacer()
                    Image(systemName: "leaf.fill")
                        .font(.system(size: 24))
                        .foregroundStyle(AppTheme.accentEmerald)
                    Text("No apps using significant energy right now.")
                        .font(.system(size: 12))
                        .foregroundStyle(.white.opacity(0.68))
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .tahoeGlassSurface(cornerRadius: 14)
            } else {
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 7) {
                        ForEach(state.metrics.topEnergyConsumers) { item in
                            energyRow(item)
                        }
                    }
                    .padding(10)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .tahoeGlassSurface(cornerRadius: 14)
            }

            // Helpful calibration note
            Text("Battery hours show estimated runtime saved if an app's current power draw stops.")
                .font(.system(size: 10))
                .foregroundStyle(.white.opacity(0.48))
                .lineLimit(2)
                .padding(.horizontal, 2)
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

    private func energyRow(_ item: EnergyConsumerItem) -> some View {
        let barColor = energyColor(for: item.energySharePercent)
        return HStack(spacing: 9) {
            if let appURL = item.appURL {
                Image(nsImage: MacSystemHelper.appIcon(for: appURL))
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 24, height: 24)
            } else {
                ZStack {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Color.white.opacity(0.10))
                        .frame(width: 24, height: 24)
                    Image(systemName: "cpu")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.white.opacity(0.75))
                }
            }

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    Text(item.appName)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.95))
                        .lineLimit(1)
                    if item.processCount > 1 {
                        Text("×\(item.processCount)")
                            .font(.system(size: 9.5, weight: .medium))
                            .foregroundStyle(.white.opacity(0.48))
                    }
                }

                HStack(spacing: 6) {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.white.opacity(0.10))
                            Capsule()
                                .fill(barColor)
                                .frame(width: max(4, geo.size.width * CGFloat(min(100, item.energySharePercent)) / 100.0))
                        }
                    }
                    .frame(width: 68, height: 4)

                    Text(String(format: "%.1f W • %.0f%%", item.estimatedWatts, item.energySharePercent))
                        .font(.system(size: 10))
                        .monospacedDigit()
                        .foregroundStyle(.white.opacity(0.62))
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 4)

            // Estimated Battery Hours Impact
            Text("−\(item.formattedHoursImpact)")
                .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(barColor)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(Capsule().fill(barColor.opacity(0.15)))
                .help("Estimated battery runtime cost at current load")

            if item.canQuit, let bid = item.bundleIdentifier {
                Button {
                    _ = MacSystemHelper.quitRunningApp(bundleIdentifier: bid)
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(.white.opacity(0.45))
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .help("Quit \(item.appName)")
            }
        }
        .padding(.vertical, 3)
    }

    private func powerTint(for watts: Double) -> Color {
        if watts >= 28 { return AppTheme.accentCoral }
        if watts >= 16 { return AppTheme.accentAmber }
        return AppTheme.accentEmerald
    }

    private func energyColor(for sharePercent: Double) -> Color {
        if sharePercent >= 40 { return AppTheme.accentCoral }
        if sharePercent >= 18 { return AppTheme.accentAmber }
        return AppTheme.accentSky
    }
}
