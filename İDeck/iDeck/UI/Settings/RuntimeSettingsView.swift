import SwiftUI

/// Screen E: Runtime Settings — lists installed runtimes, interpreter-only / AOT status,
/// platform compatibility, unavailable Milestone 1 features, and No-JIT security audit results.
public struct RuntimeSettingsView: View {
    @EnvironmentObject private var env: AppEnvironment
    @Environment(\.adaptiveLayout) private var layout

    public init() {}

    private var palette: iDeckThemePalette {
        iDeckThemePalette.palette(for: env.settings.theme)
    }

    public var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 20) {
                noJITBanner
                installedRuntimesSection
                prohibitedCapabilitiesSection
            }
            .padding(layout.contentHorizontalPadding)
        }
    }

    private var noJITBanner: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: "checkmark.shield.fill")
                .font(.system(size: 32))
                .foregroundColor(.green)

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text("Strict No-JIT Policy Active")
                        .font(.headline)
                        .foregroundColor(palette.textPrimary)
                    Text("v\(NoJITPolicy.policyVersion)")
                        .font(.caption2.monospaced().weight(.bold))
                        .foregroundColor(.green)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Color.green.opacity(0.18)))
                }

                Text(env.noJITPolicy.complianceStatement)
                    .font(.caption)
                    .foregroundColor(palette.textSecondary)

                Text("Audited Runtimes: \(env.runtimeRegistry.auditResults.filter(\.isCompliant).count)/\(env.runtimeRegistry.auditResults.count) Compliant • Rejected Non-Compliant: \(env.runtimeRegistry.rejectedRuntimeNames.count)")
                    .font(.caption2.monospaced())
                    .foregroundColor(palette.accent)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18).fill(palette.surface))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.green.opacity(0.42), lineWidth: 1))
    }

    private var installedRuntimesSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Registered Runtimes")
                .font(.title3.weight(.bold))
                .foregroundColor(palette.textPrimary)

            ForEach(env.runtimeRegistry.allCapabilityReports(), id: \.runtimeIdentifier) { report in
                runtimeCard(report)
            }
        }
    }

    private func runtimeCard(_ report: RuntimeCapabilityReport) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(report.runtimeName)
                        .font(.headline)
                        .foregroundColor(palette.textPrimary)
                    Text("\(report.runtimeIdentifier) • v\(report.version)")
                        .font(.caption2.monospaced())
                        .foregroundColor(palette.textSecondary)
                }

                Spacer()

                HStack(spacing: 6) {
                    statusPill(
                        text: report.executionMode.displayName,
                        color: .green
                    )
                    statusPill(
                        text: report.isImplemented ? "Runnable" : "Milestone 1 Placeholder",
                        color: report.isImplemented ? palette.accent : .orange
                    )
                }
            }

            HStack(spacing: 8) {
                Text("Platforms:")
                    .font(.caption.weight(.bold))
                    .foregroundColor(palette.textSecondary)
                ForEach(report.supportedPlatforms) { platform in
                    Text(platform.displayName)
                        .font(.caption2.weight(.semibold))
                        .foregroundColor(palette.textPrimary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(palette.elevatedSurface))
                }
            }

            Text(report.architectureNotes)
                .font(.caption)
                .foregroundColor(palette.textSecondary)

            Divider().background(palette.borderSubtle)

            VStack(alignment: .leading, spacing: 5) {
                Text("AVAILABLE IN MILESTONE 1")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.green)
                ForEach(report.availableFeatures, id: \.self) { item in
                    Label(item, systemImage: "checkmark.circle.fill")
                        .font(.caption)
                        .foregroundColor(palette.textPrimary)
                }
            }

            VStack(alignment: .leading, spacing: 5) {
                Text("UNAVAILABLE / NOT YET IMPLEMENTED")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.orange)
                ForEach(report.unavailableFeatures, id: \.self) { item in
                    Label(item, systemImage: "xmark.circle.fill")
                        .font(.caption)
                        .foregroundColor(palette.textSecondary)
                }
            }
        }
        .padding(18)
        .background(RoundedRectangle(cornerRadius: 18).fill(palette.surface))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(palette.borderSubtle, lineWidth: 1))
    }

    private func statusPill(text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .bold))
            .foregroundColor(color)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Capsule().fill(color.opacity(0.16)))
            .overlay(Capsule().stroke(color.opacity(0.45), lineWidth: 1))
    }

    private var prohibitedCapabilitiesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Permanently Prohibited Capabilities")
                .font(.headline)
                .foregroundColor(palette.textPrimary)

            ForEach(env.noJITPolicy.prohibitedCapabilities) { item in
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "hand.raised.slash.fill")
                        .foregroundColor(.red)
                        .font(.caption)
                        .padding(.top, 2)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.rawValue)
                            .font(.caption.weight(.bold))
                            .foregroundColor(palette.textPrimary)
                        Text(item.rationale)
                            .font(.caption2)
                            .foregroundColor(palette.textSecondary)
                    }
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18).fill(palette.surface))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(palette.borderSubtle, lineWidth: 1))
    }
}
