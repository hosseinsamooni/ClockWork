import ClockWorkCore
import SwiftUI

struct PopoverContentView: View {
    @Bindable var viewModel: ClockWorkViewModel

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    @State private var activeScreen: ActiveScreen = .main
    @State private var ntpDraft: String = ""

    private enum ActiveScreen {
        case main
        case timeZonePicker
        case regionPicker
    }

    private let popoverWidth: CGFloat = 396
    private let containerPadding: CGFloat = 12
    private let gridGap: CGFloat = 8
    private let tileCornerRadius: CGFloat = 20
    private var windowCornerRadius: CGFloat { tileCornerRadius + containerPadding }

    private var theme: RegionTheme {
        RegionTheme.forRegionIdentifier(viewModel.state.regionIdentifier)
    }

    var body: some View {
        Group {
            switch activeScreen {
            case .main:
                mainView
            case .timeZonePicker:
                SearchablePickerView(
                    title: "Time zone city",
                    placeholder: "Search city or zone",
                    items: viewModel.timeZoneCities.map { city in
                        let utcOffset = TimeZone(identifier: city.id).map {
                            ClockWorkViewModel.utcOffsetString(for: $0, at: viewModel.now)
                        } ?? ""
                        let subtitle = utcOffset.isEmpty ? city.id : "\(utcOffset) · \(city.id)"
                        return SearchablePickerItem(
                            id: city.id,
                            title: city.cityDisplay,
                            subtitle: subtitle,
                            searchText: "\(city.cityDisplay) \(utcOffset) \(city.timeZoneName) \(city.id)"
                        )
                    },
                    selectedID: viewModel.state.timeZoneIdentifier,
                    theme: theme,
                    onSelect: { identifier in
                        withAnimation(transitionAnimation) {
                            activeScreen = .main
                        }
                        viewModel.setTimeZone(identifier)
                    },
                    onCancel: {
                        withAnimation(transitionAnimation) {
                            activeScreen = .main
                        }
                    }
                )
            case .regionPicker:
                SearchablePickerView(
                    title: "System region",
                    placeholder: "Search region",
                    items: viewModel.regions.map { region in
                        SearchablePickerItem(
                            id: region.id,
                            title: region.displayName,
                            subtitle: region.id,
                            searchText: "\(region.displayName) \(region.id)"
                        )
                    },
                    selectedID: viewModel.state.regionIdentifier,
                    theme: theme,
                    onSelect: { localeIdentifier in
                        withAnimation(transitionAnimation) {
                            activeScreen = .main
                        }
                        viewModel.setRegion(localeIdentifier)
                    },
                    onCancel: {
                        withAnimation(transitionAnimation) {
                            activeScreen = .main
                        }
                    }
                )
            }
        }
        .tint(theme.accent)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.22), value: viewModel.state.regionIdentifier)
        .onAppear {
            viewModel.refresh()
        }
    }

    private var mainView: some View {
        LiquidGlassGroup(spacing: gridGap) {
            VStack(spacing: gridGap) {
                headerBar

                if let errorMessage = viewModel.errorMessage {
                    errorBanner(message: errorMessage)
                }

                // Row 1: 2x1 Hero Clock Tile (colorful regional centerpiece)
                heroClockTile

                // Row 2: 1x1 + 1x1 Quick Toggles
                HStack(alignment: .top, spacing: gridGap) {
                    autoTimeTile
                    twentyFourHourTile
                }

                // Row 3: NTP Source & Manual Set (2x1 expanded when editing NTP, else 1x1 + 1x1)
                if viewModel.isEditingNTP {
                    ntpSourceTile(isExpanded: true)
                    manualTimeTile
                } else {
                    HStack(alignment: .top, spacing: gridGap) {
                        ntpSourceTile(isExpanded: false)
                        manualTimeTile
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }

                // Row 4: 1x1 + 1x1 Time Zone Auto & City Picker
                HStack(alignment: .top, spacing: gridGap) {
                    autoTimeZoneTile
                    timeZoneCityTile
                }
                .fixedSize(horizontal: false, vertical: true)

                // Row 5: 2x1 Region Picker
                regionTile

                footerBar
            }
            .padding(containerPadding)
        }
        .frame(width: popoverWidth)
        .fixedSize(horizontal: false, vertical: true)
        .background(windowBackdrop)
        .clipShape(RoundedRectangle(cornerRadius: windowCornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: windowCornerRadius, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(colorScheme == .dark ? 0.24 : 0.65),
                            theme.hairline(for: colorScheme)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.75
                )
        )
        .background(SoftWindowCornerAccessor(cornerRadius: windowCornerRadius))
        .clearWindowContainerBackground()
    }

    private var windowBackdrop: some View {
        ZStack {
            VisualEffectSurface(material: .hudWindow, blendingMode: .behindWindow)
            theme.windowBackground(for: colorScheme)

            // Directional regional light field for the Liquid Glass tiles to refract.
            RadialGradient(
                colors: [
                    theme.accent.opacity(colorScheme == .dark ? 0.28 : 0.18),
                    .clear
                ],
                center: .topLeading,
                startRadius: 8,
                endRadius: 240
            )
            RadialGradient(
                colors: [
                    theme.secondaryAccent.opacity(colorScheme == .dark ? 0.18 : 0.12),
                    .clear
                ],
                center: .bottomTrailing,
                startRadius: 8,
                endRadius: 220
            )
        }
    }

    // MARK: - Header & Footer

    private var headerBar: some View {
        HStack(spacing: 8) {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(theme.accent.opacity(colorScheme == .dark ? 0.24 : 0.16))
                    .frame(width: 28, height: 28)
                Image(systemName: "clock.fill")
                    .foregroundStyle(theme.accent)
                    .font(.system(size: 13, weight: .medium))
            }

            Text("ClockWork")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.primary)

            Spacer()

            if viewModel.isApplying {
                ProgressView()
                    .controlSize(.small)
            }

            regionColorPill

            Button {
                viewModel.refresh()
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 28, height: 28)
                    .background(theme.tileBackground(for: colorScheme))
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(theme.hairline(for: colorScheme), lineWidth: 0.75)
                    )
            }
            .buttonStyle(.plain)
            .help("Refresh state")
            .accessibilityLabel("Refresh state")
            .disabled(viewModel.isApplying)
        }
        .padding(.horizontal, 4)
        .padding(.bottom, 4)
    }

    private var regionColorPill: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(theme.accent)
                .frame(width: 6, height: 6)
            Text(theme.regionCode)
                .font(.system(size: 11, weight: .medium, design: .monospaced))
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(theme.tileBackground(for: colorScheme))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(theme.hairline(for: colorScheme), lineWidth: 0.75)
        )
    }

    private var footerBar: some View {
        HStack(spacing: 8) {
            Button {
                viewModel.openSystemSettings()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "gearshape")
                        .font(.system(size: 12, weight: .regular))
                    Text("System Settings")
                        .font(.system(size: 12, weight: .medium))
                }
                .foregroundStyle(.secondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(theme.tileBackground(for: colorScheme))
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(theme.hairline(for: colorScheme), lineWidth: 0.75)
                )
            }
            .buttonStyle(.plain)

            Spacer()

            Button("Quit") {
                NSApp.terminate(nil)
            }
            .controlSize(.small)
            .buttonStyle(.bordered)
        }
        .padding(.horizontal, 4)
        .padding(.top, 4)
    }

    // MARK: - Bento Tiles

    private var heroClockTile: some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(theme.accent)
                .frame(width: 4)
                .padding(.vertical, 2)

            VStack(alignment: .leading, spacing: 4) {
                Text(liveTimeString)
                    .font(.system(size: 32, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                Text(liveDateString)
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 8) {
                statusBadge(
                    label: viewModel.state.autoTimeEnabled ? "Auto Sync" : "Manual",
                    dotColor: viewModel.state.autoTimeEnabled ? syncedDotColor : manualDotColor
                )

                Text("\(viewModel.state.timeZoneCityName) · \(viewModel.utcOffsetString)")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(theme.insetSurface(for: colorScheme))
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .liquidGlassTile(
            cornerRadius: tileCornerRadius,
            tint: theme.heroGlassTint(for: colorScheme),
            borderColor: theme.heroBorder(for: colorScheme)
        )
    }

    private var autoTimeTile: some View {
        BentoTile(theme: theme) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    BentoIconBadge(
                        systemName: "antenna.radiowaves.left.and.right",
                        tint: viewModel.state.autoTimeEnabled ? syncedDotColor : .secondary,
                        colorScheme: colorScheme
                    )
                    Spacer()
                    Toggle(
                        "Set date and time automatically",
                        isOn: Binding(
                            get: { viewModel.state.autoTimeEnabled },
                            set: { viewModel.setAutoTime($0) }
                        )
                    )
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .disabled(viewModel.isApplying)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text("Auto Time")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.primary)
                    Text(viewModel.state.autoTimeEnabled ? "Network synced" : "Manual override")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        }
    }

    private var twentyFourHourTile: some View {
        BentoTile(theme: theme) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    BentoIconBadge(
                        systemName: "clock.badge.checkmark",
                        tint: theme.accent,
                        colorScheme: colorScheme
                    )
                    Spacer()
                    Toggle(
                        "24-hour time",
                        isOn: Binding(
                            get: { viewModel.state.is24HourTime },
                            set: { viewModel.set24HourTime($0) }
                        )
                    )
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .disabled(viewModel.isApplying)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text("24-Hour Clock")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.primary)
                    Text(viewModel.state.is24HourTime ? "24h (14:30)" : "12h (2:30 PM)")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        }
    }

    private func ntpSourceTile(isExpanded: Bool) -> some View {
        BentoTile(theme: theme) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    BentoIconBadge(
                        systemName: "server.rack",
                        tint: theme.accent,
                        colorScheme: colorScheme
                    )

                    Text("NTP Source")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.primary)

                    Spacer()

                    Button(viewModel.isEditingNTP ? "Done" : "Edit") {
                        if !viewModel.isEditingNTP {
                            ntpDraft = viewModel.state.ntpServer
                        }
                        withAnimation(transitionAnimation) {
                            viewModel.isEditingNTP.toggle()
                        }
                    }
                    .controlSize(.mini)
                    .buttonStyle(.bordered)
                }

                if isExpanded {
                    ntpEditor
                } else {
                    Spacer(minLength: 0)
                    Text(viewModel.state.ntpServer)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(theme.insetSurface(for: colorScheme))
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
            }
            .frame(maxHeight: .infinity, alignment: .topLeading)
        }
        .disabled(!viewModel.state.autoTimeEnabled || viewModel.isApplying)
        .opacity(viewModel.state.autoTimeEnabled ? 1.0 : 0.45)
    }

    private var manualTimeTile: some View {
        BentoTile(theme: theme) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    BentoIconBadge(
                        systemName: "calendar.badge.clock",
                        tint: manualDotColor,
                        colorScheme: colorScheme
                    )

                    Text("Set Manually")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.primary)

                    Spacer()
                }

                DatePicker(
                    "",
                    selection: $viewModel.manualDate,
                    displayedComponents: [.date, .hourAndMinute]
                )
                .labelsHidden()
                .datePickerStyle(.field)
                .controlSize(.small)

                Button {
                    viewModel.setManualDate(viewModel.manualDate)
                } label: {
                    Text("Apply")
                        .frame(maxWidth: .infinity)
                }
                .controlSize(.small)
                .buttonStyle(.borderedProminent)
            }
            .frame(maxHeight: .infinity, alignment: .topLeading)
        }
        .disabled(viewModel.state.autoTimeEnabled || viewModel.isApplying)
        .opacity(viewModel.state.autoTimeEnabled ? 0.45 : 1.0)
    }

    private var autoTimeZoneTile: some View {
        BentoTile(theme: theme) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    BentoIconBadge(
                        systemName: "location.fill",
                        tint: viewModel.state.autoTimeZoneEnabled ? syncedDotColor : .secondary,
                        colorScheme: colorScheme
                    )
                    Spacer()
                    Toggle(
                        "Set time zone automatically",
                        isOn: Binding(
                            get: { viewModel.state.autoTimeZoneEnabled },
                            set: { viewModel.setAutoTimeZone($0) }
                        )
                    )
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .disabled(viewModel.isApplying)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text("Auto Zone")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.primary)
                    Text(viewModel.state.timeZoneDisplayName)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            }
            .frame(maxHeight: .infinity, alignment: .topLeading)
        }
    }

    private var timeZoneCityTile: some View {
        InteractiveBentoTile(
            theme: theme,
            isDisabled: viewModel.state.autoTimeZoneEnabled || viewModel.isApplying
        ) {
            withAnimation(transitionAnimation) {
                activeScreen = .timeZonePicker
            }
        } content: {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    BentoIconBadge(
                        systemName: "mappin.and.ellipse",
                        tint: theme.accent,
                        colorScheme: colorScheme
                    )
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.tertiary)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text("Zone City")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.primary)
                    Text("\(viewModel.state.timeZoneCityName) · \(viewModel.utcOffsetString)")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .frame(maxHeight: .infinity, alignment: .topLeading)
        }
    }

    private var regionTile: some View {
        InteractiveBentoTile(
            theme: theme,
            isDisabled: viewModel.state.autoTimeZoneEnabled || viewModel.isApplying
        ) {
            withAnimation(transitionAnimation) {
                activeScreen = .regionPicker
            }
        } content: {
            HStack(spacing: 12) {
                BentoIconBadge(
                    systemName: "globe",
                    tint: theme.secondaryAccent,
                    colorScheme: colorScheme
                )

                VStack(alignment: .leading, spacing: 2) {
                    Text("System Region")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.primary)
                    Text(viewModel.state.regionDisplayName)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer()

                HStack(spacing: 6) {
                    Circle()
                        .fill(theme.accent)
                        .frame(width: 6, height: 6)
                    Text(viewModel.state.regionIdentifier)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(theme.insetSurface(for: colorScheme))
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))

                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.tertiary)
            }
        }
    }

    // MARK: - Subviews

    private var ntpEditor: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                ForEach(ClockWorkService.commonNTPServers, id: \.host) { preset in
                    Button(preset.label) {
                        ntpDraft = preset.host
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                    .tint(ntpDraft == preset.host ? theme.accent : nil)
                }
            }

            HStack(spacing: 8) {
                TextField("time.apple.com", text: $ntpDraft)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 12, design: .monospaced))

                Button("Apply") {
                    let trimmed = ntpDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !trimmed.isEmpty else { return }
                    withAnimation(transitionAnimation) {
                        viewModel.isEditingNTP = false
                    }
                    viewModel.setNTPServer(trimmed)
                }
                .controlSize(.small)
                .buttonStyle(.borderedProminent)
                .disabled(
                    viewModel.isApplying ||
                    ntpDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                )
            }
        }
        .padding(8)
        .background(theme.insetSurface(for: colorScheme))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(theme.hairline(for: colorScheme), lineWidth: 0.5)
        )
    }

    private func errorBanner(message: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(errorColor)
                .font(.system(size: 12, weight: .medium))
                .frame(width: 16, height: 16)

            Text(message)
                .font(.system(size: 12))
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 4)

            Button {
                viewModel.dismissError()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 20, height: 20)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Dismiss error")
        }
        .padding(12)
        .background(errorColor.opacity(0.12))
        .clipShape(RoundedRectangle(cornerRadius: tileCornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: tileCornerRadius, style: .continuous)
                .stroke(errorColor.opacity(0.32), lineWidth: 0.75)
        )
    }

    private func statusBadge(label: String, dotColor: Color) -> some View {
        HStack(spacing: 6) {
            Circle()
                .fill(dotColor)
                .frame(width: 6, height: 6)

            Text(label)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.primary)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(theme.insetSurface(for: colorScheme))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(theme.hairline(for: colorScheme), lineWidth: 0.5)
        )
    }

    // MARK: - Formatting & Tokens

    private var transitionAnimation: Animation? {
        reduceMotion ? nil : .easeOut(duration: 0.16)
    }

    private var liveTimeString: String {
        let formatter = DateFormatter()
        formatter.timeZone = viewModel.currentTimeZone
        formatter.locale = viewModel.currentLocale
        formatter.dateFormat = viewModel.state.is24HourTime ? "HH:mm:ss" : "h:mm:ss a"
        return formatter.string(from: viewModel.now)
    }

    private var liveDateString: String {
        let formatter = DateFormatter()
        formatter.timeZone = viewModel.currentTimeZone
        formatter.locale = viewModel.currentLocale
        formatter.setLocalizedDateFormatFromTemplate("EEEEMMMd")
        return formatter.string(from: viewModel.now)
    }

    private var syncedDotColor: Color {
        colorScheme == .dark
            ? Color(red: 0.30, green: 0.76, blue: 0.54)
            : Color(red: 0.09, green: 0.64, blue: 0.29)
    }

    private var manualDotColor: Color {
        Color(red: 0.88, green: 0.54, blue: 0.14)
    }

    private var errorColor: Color {
        colorScheme == .dark
            ? Color(red: 0.90, green: 0.28, blue: 0.30)
            : Color(red: 0.86, green: 0.15, blue: 0.15)
    }
}

// MARK: - Bento Components

private struct BentoIconBadge: View {
    let systemName: String
    let tint: Color
    let colorScheme: ColorScheme

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(tint.opacity(colorScheme == .dark ? 0.18 : 0.14))
                .frame(width: 28, height: 28)
            Image(systemName: systemName)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(tint)
        }
    }
}

private struct BentoTile<Content: View>: View {
    let theme: RegionTheme
    var cornerRadius: CGFloat = 20
    @ViewBuilder let content: Content

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        content
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .liquidGlassTile(
                cornerRadius: cornerRadius,
                tint: theme.glassTileTint(for: colorScheme),
                borderColor: theme.tileBorder(for: colorScheme)
            )
    }
}

private struct InteractiveBentoTile<Content: View>: View {
    let theme: RegionTheme
    let isDisabled: Bool
    var cornerRadius: CGFloat = 20
    let action: () -> Void
    @ViewBuilder let content: Content

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            content
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .liquidGlassTile(
                    cornerRadius: cornerRadius,
                    tint: theme.glassTileTint(for: colorScheme, isHovered: isHovered && !isDisabled),
                    borderColor: theme.tileBorder(for: colorScheme, isHovered: isHovered && !isDisabled),
                    isInteractive: !isDisabled
                )
                .contentShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
        .opacity(isDisabled ? 0.45 : 1.0)
        .onHover { hovering in
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.15)) {
                isHovered = hovering
            }
        }
    }
}
