import SwiftUI

/// Screen D: Controller Settings — hardware discovery, connected device cards,
/// real-time input visualizer, supported buttons list, and customizable controller profiles.
public struct ControllerSettingsView: View {
    @EnvironmentObject private var env: AppEnvironment
    @Environment(\.adaptiveLayout) private var layout
    @State private var newProfileName: String = ""

    public init() {}

    private var palette: iDeckThemePalette {
        iDeckThemePalette.palette(for: env.settings.theme)
    }

    public var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 20) {
                connectedControllersSection
                liveInputTelemetrySection
                controllerProfilesSection
            }
            .padding(layout.contentHorizontalPadding)
        }
    }

    private var connectedControllersSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Connected Controllers")
                        .font(.title3.weight(.bold))
                        .foregroundColor(palette.textPrimary)
                    Text("Supports Xbox, PlayStation DualSense/DualShock, and MFi controllers via GameController.")
                        .font(.caption)
                        .foregroundColor(palette.textSecondary)
                }
                Spacer()
                Button {
                    if env.controllerService.isDiscovering {
                        env.controllerService.stopWirelessDiscovery()
                    } else {
                        env.controllerService.startWirelessDiscovery()
                    }
                } label: {
                    Label(
                        env.controllerService.isDiscovering ? "Scanning…" : "Scan Wireless",
                        systemImage: "dot.radiowaves.left.and.right"
                    )
                    .font(.caption.weight(.bold))
                    .foregroundColor(palette.background)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(Capsule().fill(palette.accent))
                }
            }

            if env.controllerService.connectedControllers.isEmpty {
                HStack(spacing: 14) {
                    Image(systemName: "gamecontroller")
                        .font(.system(size: 32))
                        .foregroundColor(palette.textSecondary)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("No Hardware Controller Detected")
                            .font(.subheadline.weight(.bold))
                            .foregroundColor(palette.textPrimary)
                        Text("Pair an Xbox, PlayStation, or MFi controller in iOS Bluetooth Settings or attach a Lightning/USB-C controller. iDeck remains 100% usable with touch controls.")
                            .font(.caption)
                            .foregroundColor(palette.textSecondary)
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 14).fill(palette.elevatedSurface))
            } else {
                ForEach(env.controllerService.connectedControllers) { controller in
                    controllerCard(controller)
                }
            }
        }
        .padding(18)
        .background(RoundedRectangle(cornerRadius: 18).fill(palette.surface))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(palette.borderSubtle, lineWidth: 1))
    }

    private func controllerCard(_ info: ConnectedControllerInfo) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "gamecontroller.fill")
                    .font(.title2)
                    .foregroundColor(palette.accent)
                VStack(alignment: .leading, spacing: 2) {
                    Text(info.name)
                        .font(.headline)
                        .foregroundColor(palette.textPrimary)
                    Text("\(info.productCategory) • \(info.playerIndexLabel) • \(info.isAttachedToDevice ? "Direct Attached" : "Wireless")")
                        .font(.caption)
                        .foregroundColor(palette.textSecondary)
                }
                Spacer()
                if let battery = info.batteryLevel {
                    Label("\(Int(battery * 100))% (\(info.batteryStateLabel))", systemImage: "battery.75")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(.green)
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("SUPPORTED INPUTS")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(palette.textSecondary)

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 95), spacing: 6)], alignment: .leading, spacing: 6) {
                    ForEach(info.supportedButtons, id: \.self) { buttonName in
                        Text(buttonName)
                            .font(.caption2.weight(.semibold))
                            .foregroundColor(palette.textPrimary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .frame(maxWidth: .infinity)
                            .background(RoundedRectangle(cornerRadius: 6).fill(palette.surface))
                    }
                }
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 14).fill(palette.elevatedSurface))
    }

    private var liveInputTelemetrySection: some View {
        let input = env.controllerService.liveInput

        return VStack(alignment: .leading, spacing: 12) {
            Text("Live Input Tester")
                .font(.headline)
                .foregroundColor(palette.textPrimary)

            let telemetryColumns = layout.isCompact && !layout.isLandscape
                ? [GridItem(.flexible()), GridItem(.flexible())]
                : [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())]

            LazyVGrid(columns: telemetryColumns, spacing: 10) {
                axisPill(title: "Left Stick", x: input.leftStickX, y: input.leftStickY)
                axisPill(title: "Right Stick", x: input.rightStickX, y: input.rightStickY)
                triggerPill(title: "L2 / LT", value: input.leftTrigger)
                triggerPill(title: "R2 / RT", value: input.rightTrigger)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    buttonLamp("A", active: input.buttonA)
                    buttonLamp("B", active: input.buttonB)
                    buttonLamp("X", active: input.buttonX)
                    buttonLamp("Y", active: input.buttonY)
                    buttonLamp("LB", active: input.leftShoulder)
                    buttonLamp("RB", active: input.rightShoulder)
                    buttonLamp("MENU", active: input.menuPressed)
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18).fill(palette.surface))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(palette.borderSubtle, lineWidth: 1))
    }

    private func axisPill(title: String, x: Float, y: Float) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.caption2.weight(.bold))
                .foregroundColor(palette.textSecondary)
            Text(String(format: "X: %.2f  Y: %.2f", x, y))
                .font(.caption.monospaced())
                .foregroundColor(palette.textPrimary)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 10).fill(palette.elevatedSurface))
    }

    private func triggerPill(title: String, value: Float) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption2.weight(.bold))
                .foregroundColor(palette.textSecondary)
            ProgressView(value: Double(value), total: 1.0)
                .tint(palette.accent)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 10).fill(palette.elevatedSurface))
    }

    private func buttonLamp(_ label: String, active: Bool) -> some View {
        Text(label)
            .font(.caption2.weight(.black))
            .foregroundColor(active ? palette.background : palette.textSecondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Capsule().fill(active ? palette.accent : palette.elevatedSurface))
    }

    private var controllerProfilesSection: some View {
        let active = env.controllerService.activeProfile

        return VStack(alignment: .leading, spacing: 14) {
            Text("Controller Profiles")
                .font(.title3.weight(.bold))
                .foregroundColor(palette.textPrimary)

            ForEach(env.controllerService.profiles) { profile in
                let isSelected = profile.id == env.controllerService.activeProfileID
                HStack {
                    Button {
                        env.controllerService.selectProfile(id: profile.id)
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                .foregroundColor(isSelected ? palette.accent : palette.textSecondary)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(profile.name)
                                    .font(.subheadline.weight(.bold))
                                    .foregroundColor(palette.textPrimary)
                                Text(profile.description)
                                    .font(.caption)
                                    .foregroundColor(palette.textSecondary)
                            }
                            Spacer()
                        }
                    }
                    .buttonStyle(.plain)

                    if !profile.isBuiltIn {
                        Button(role: .destructive) {
                            env.controllerService.deleteProfile(id: profile.id)
                        } label: {
                            Image(systemName: "trash")
                                .foregroundColor(.red)
                        }
                    }
                }
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 12).fill(isSelected ? palette.accent.opacity(0.14) : palette.elevatedSurface))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(isSelected ? palette.accent : palette.borderSubtle, lineWidth: 1))
            }

            Divider().background(palette.borderSubtle)

            // Active profile tuning controls
            VStack(alignment: .leading, spacing: 12) {
                Text("Active Profile Tuning: \(active.name)")
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(palette.textPrimary)

                VStack(alignment: .leading, spacing: 4) {
                    Text("Analog Deadzone: \(Int(active.analogDeadzone * 100))%")
                        .font(.caption)
                        .foregroundColor(palette.textSecondary)
                    Slider(
                        value: Binding(
                            get: { Double(active.analogDeadzone) },
                            set: { newValue in
                                var copy = active
                                copy.analogDeadzone = Float(newValue)
                                env.controllerService.updateProfile(copy)
                            }
                        ),
                        in: 0.08...0.45
                    )
                    .tint(palette.accent)
                }

                Toggle(isOn: Binding(
                    get: { active.swapABButtons },
                    set: { newValue in
                        var copy = active
                        copy.swapABButtons = newValue
                        env.controllerService.updateProfile(copy)
                    }
                )) {
                    Text("Swap A / B Confirm & Back Navigation")
                        .font(.subheadline)
                        .foregroundColor(palette.textPrimary)
                }
                .tint(palette.accent)

                Toggle(isOn: Binding(
                    get: { active.invertYAxis },
                    set: { newValue in
                        var copy = active
                        copy.invertYAxis = newValue
                        env.controllerService.updateProfile(copy)
                    }
                )) {
                    Text("Invert Analog Y-Axis")
                        .font(.subheadline)
                        .foregroundColor(palette.textPrimary)
                }
                .tint(palette.accent)
            }

            HStack(spacing: 10) {
                TextField("New custom profile name...", text: $newProfileName)
                    .foregroundColor(palette.textPrimary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 10).fill(palette.elevatedSurface))

                Button("Create Profile") {
                    _ = env.controllerService.createCustomProfile(named: newProfileName)
                    newProfileName = ""
                }
                .font(.caption.weight(.bold))
                .foregroundColor(palette.background)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(RoundedRectangle(cornerRadius: 10).fill(palette.accent))
            }
        }
        .padding(18)
        .background(RoundedRectangle(cornerRadius: 18).fill(palette.surface))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(palette.borderSubtle, lineWidth: 1))
    }
}
