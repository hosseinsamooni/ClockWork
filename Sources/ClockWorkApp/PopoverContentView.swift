import ClockWorkCore
import SwiftUI

struct PopoverContentView: View {
    @Bindable var viewModel: ClockWorkViewModel

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorScheme) private var colorScheme

    @State private var activeScreen: ActiveScreen = .main
    @State private var ntpDraft: String = ""
    @State private var refreshSpinCount: Int = 0
    @Namespace private var glassNamespace

    private enum ActiveScreen {
        case main
        case timeZonePicker
        case regionPicker
    }

    private let popoverWidth: CGFloat = 396
    private let containerPadding: CGFloat = 8
    private let gridGap: CGFloat = 8
    private let cardCornerRadius: CGFloat = 12

    private var theme: RegionTheme {
        RegionTheme.forRegionIdentifier(viewModel.state.regionIdentifier)
    }

    var body: some View {
        ChromeGlassContainer {
            ZStack {
                switch activeScreen {
                case .main:
                    mainView
                case .timeZonePicker:
                    SearchablePickerView(
                        title: "Time zone city",
                        placeholder: "Search city or zone",
                        items: viewModel.timeZoneCities.map { city in
                            let tz = TimeZone(identifier: city.id)
                            let utcOffset = tz.map {
                                ClockWorkViewModel.utcOffsetString(for: $0, at: viewModel.now)
                            } ?? ""
                            let abbreviation = tz?.abbreviation(for: viewModel.now) ?? ""
                            let subtitle = utcOffset.isEmpty ? city.id : "\(utcOffset) · \(city.id)"
                            return SearchablePickerItem(
                                id: city.id,
                                title: city.cityDisplay,
                                subtitle: subtitle,
                                searchText: "\(city.cityDisplay) \(utcOffset) \(abbreviation) \(city.timeZoneName) \(city.id)"
                            )
                        },
                        selectedID: viewModel.state.timeZoneIdentifier,
                        theme: theme,
                        glassNamespace: glassNamespace,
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
                        glassNamespace: glassNamespace,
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
        }
        .background(Color.clear)
        .tint(theme.accent)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: viewModel.state.regionIdentifier)
        .onAppear {
            viewModel.refresh()
        }
    }

    private var mainView: some View {
        VStack(spacing: gridGap) {
            headerBar

            if let errorMessage = viewModel.errorMessage {
                errorBanner(message: errorMessage)
            }

            heroClockTile

            HStack(alignment: .top, spacing: gridGap) {
                autoTimeTile
                twentyFourHourTile
            }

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

            HStack(alignment: .top, spacing: gridGap) {
                autoTimeZoneTile
                timeZoneCityTile
            }
            .fixedSize(horizontal: false, vertical: true)

            regionTile

            footerBar
        }
        .padding(containerPadding)
        .frame(width: popoverWidth)
        .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: - Header & Footer

    private var headerBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "clock")
                .foregroundStyle(.secondary)
                .font(.system(size: 14, weight: .regular))
                .frame(width: 16, height: 16)

            Text("ClockWork")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.primary)

            Spacer()

            if viewModel.isApplying {
                ProgressView()
                    .controlSize(.small)
            }

            Button {
                if !reduceMotion {
                    refreshSpinCount += 1
                }
                viewModel.refresh()
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(.secondary)
                    .rotationEffect(.degrees(Double(refreshSpinCount) * 360))
                    .animation(reduceMotion ? nil : .spring(duration: 0.45, bounce: 0.2), value: refreshSpinCount)
                    .symbolEffect(.pulse, isActive: !reduceMotion && viewModel.isApplying)
                    .frame(width: 28, height: 28)
                    .chromeGlassSurface(
                        cornerRadius: 8,
                        fallbackBackground: theme.raisedSurface(for: colorScheme, reduceTransparency: reduceTransparency),
                        fallbackBorder: theme.hairline(for: colorScheme, reduceTransparency: reduceTransparency)
                    )
                    .chromeGlassMorph(id: "chrome-top", in: glassNamespace)
            }
            .buttonStyle(.plain)
            .help("Refresh state")
            .accessibilityLabel("Refresh state")
            .disabled(viewModel.isApplying)
        }
        .padding(.horizontal, 4)
        .frame(height: 32)
    }

    private var footerBar: some View {
        HStack(spacing: 8) {
            Button {
                viewModel.openSystemSettings()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "gearshape")
                        .font(.system(size: 13, weight: .regular))
                        .frame(width: 16, height: 16)
                    Text("System Settings")
                        .font(.system(size: 12, weight: .medium))
                }
                .foregroundStyle(.secondary)
                .padding(.horizontal, 12)
                .frame(height: 32)
                .chromeGlassSurface(
                    cornerRadius: 8,
                    fallbackBackground: theme.raisedSurface(for: colorScheme, reduceTransparency: reduceTransparency),
                    fallbackBorder: theme.hairline(for: colorScheme, reduceTransparency: reduceTransparency)
                )
                .chromeGlassMorph(id: "chrome-settings", in: glassNamespace)
            }
            .buttonStyle(.plain)

            Spacer()

            Button {
                NSApp.terminate(nil)
            } label: {
                Text("Quit")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 12)
                    .frame(height: 32)
                    .chromeGlassSurface(
                        cornerRadius: 8,
                        fallbackBackground: theme.raisedSurface(for: colorScheme, reduceTransparency: reduceTransparency),
                        fallbackBorder: theme.hairline(for: colorScheme, reduceTransparency: reduceTransparency)
                    )
                    .chromeGlassMorph(id: "chrome-quit", in: glassNamespace)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 4)
    }

    // MARK: - Instrument Cards

    private var heroClockTile: some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                .fill(theme.accent)
                .frame(width: 3)
                .padding(.vertical, 2)

            VStack(alignment: .leading, spacing: 4) {
                Text(liveTimeString)
                    .font(.system(size: 32, weight: .medium))
                    .monospacedDigit()
                    .contentTransition(reduceMotion ? .identity : .numericText())
                    .animation(reduceMotion ? nil : .snappy(duration: 0.25), value: liveTimeString)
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
                HStack(spacing: 6) {
                    Circle()
                        .fill(viewModel.state.autoTimeEnabled ? syncedDotColor : manualDotColor)
                        .frame(width: 6, height: 6)

                    Text(viewModel.state.autoTimeEnabled ? "Auto sync" : "Manual")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.primary)
                }

                Text("\(viewModel.state.timeZoneCityName) · \(viewModel.utcOffsetString)")
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .surfaceCard(
            cornerRadius: cardCornerRadius,
            background: theme.heroBackground(for: colorScheme, reduceTransparency: reduceTransparency),
            borderColor: theme.heroBorder(for: colorScheme, reduceTransparency: reduceTransparency)
        )
    }

    private var autoTimeTile: some View {
        InstrumentCard(cornerRadius: cardCornerRadius, theme: theme) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    CardIcon(systemName: "antenna.radiowaves.left.and.right")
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
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.primary)
                    Text(viewModel.state.autoTimeEnabled ? "Network synced" : "Manual override")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        }
    }

    private var twentyFourHourTile: some View {
        InstrumentCard(cornerRadius: cardCornerRadius, theme: theme) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    CardIcon(systemName: "clock.badge.checkmark")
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
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.primary)
                    Text(viewModel.state.is24HourTime ? "24h (14:30)" : "12h (2:30 PM)")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        }
    }

    private func ntpSourceTile(isExpanded: Bool) -> some View {
        InstrumentCard(cornerRadius: cardCornerRadius, theme: theme) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    CardIcon(systemName: "server.rack")

                    Text("NTP Source")
                        .font(.system(size: 13, weight: .medium))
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
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(theme.insetSurface(for: colorScheme, reduceTransparency: reduceTransparency))
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
            }
            .frame(maxHeight: .infinity, alignment: .topLeading)
        }
        .disabled(!viewModel.state.autoTimeEnabled || viewModel.isApplying)
        .opacity(viewModel.state.autoTimeEnabled ? 1.0 : 0.45)
    }

    private var manualTimeTile: some View {
        InstrumentCard(cornerRadius: cardCornerRadius, theme: theme) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    CardIcon(systemName: "calendar.badge.clock")

                    Text("Set Manually")
                        .font(.system(size: 13, weight: .medium))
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
                .applyProminentGlassButtonStyle()
            }
            .frame(maxHeight: .infinity, alignment: .topLeading)
        }
        .disabled(viewModel.state.autoTimeEnabled || viewModel.isApplying)
        .opacity(viewModel.state.autoTimeEnabled ? 0.45 : 1.0)
    }

    private var autoTimeZoneTile: some View {
        InstrumentCard(cornerRadius: cardCornerRadius, theme: theme) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    CardIcon(systemName: "location")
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
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.primary)
                    Text(viewModel.state.timeZoneDisplayName)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            }
            .frame(maxHeight: .infinity, alignment: .topLeading)
        }
    }

    private var timeZoneCityTile: some View {
        InteractiveInstrumentCard(
            cornerRadius: cardCornerRadius,
            theme: theme,
            isDisabled: viewModel.state.autoTimeZoneEnabled || viewModel.isApplying
        ) {
            withAnimation(transitionAnimation) {
                activeScreen = .timeZonePicker
            }
        } content: {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    CardIcon(systemName: "mappin.and.ellipse")
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .regular))
                        .foregroundStyle(.tertiary)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text("Zone City")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.primary)
                    Text("\(viewModel.state.timeZoneCityName) · \(viewModel.utcOffsetString)")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .frame(maxHeight: .infinity, alignment: .topLeading)
        }
    }

    private var regionTile: some View {
        InteractiveInstrumentCard(
            cornerRadius: cardCornerRadius,
            theme: theme,
            isDisabled: viewModel.state.autoTimeZoneEnabled || viewModel.isApplying
        ) {
            withAnimation(transitionAnimation) {
                activeScreen = .regionPicker
            }
        } content: {
            HStack(spacing: 12) {
                CardIcon(systemName: "globe")

                VStack(alignment: .leading, spacing: 2) {
                    Text("System Region")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.primary)
                    Text(viewModel.state.regionDisplayName)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer()

                HStack(spacing: 6) {
                    Circle()
                        .fill(theme.accent)
                        .frame(width: 6, height: 6)
                    Text(viewModel.state.regionIdentifier)
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(.secondary)
                }

                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .regular))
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
                .applyProminentGlassButtonStyle()
                .disabled(
                    viewModel.isApplying ||
                    ntpDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                )
            }
        }
        .padding(8)
        .background(theme.insetSurface(for: colorScheme, reduceTransparency: reduceTransparency))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(theme.hairline(for: colorScheme, reduceTransparency: reduceTransparency), lineWidth: 1)
        )
    }

    private func errorBanner(message: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle")
                .foregroundStyle(errorColor)
                .font(.system(size: 14, weight: .regular))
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
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(.secondary)
                    .frame(width: 16, height: 16)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Dismiss error")
        }
        .padding(12)
        .background(errorColor.opacity(0.10))
        .clipShape(RoundedRectangle(cornerRadius: cardCornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: cardCornerRadius, style: .continuous)
                .strokeBorder(errorColor.opacity(0.30), lineWidth: 1)
        )
    }

    // MARK: - Formatting & Tokens

    private var transitionAnimation: Animation? {
        reduceMotion ? nil : .spring(duration: 0.28, bounce: 0.18)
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
            ? Color(red: 0.298, green: 0.765, blue: 0.541) // #4cc38a
            : Color(red: 0.086, green: 0.639, blue: 0.290) // #16a34a
    }

    private var manualDotColor: Color {
        Color(red: 0.851, green: 0.467, blue: 0.024) // #d97706
    }

    private var errorColor: Color {
        colorScheme == .dark
            ? Color(red: 0.898, green: 0.282, blue: 0.302) // #e5484d
            : Color(red: 0.863, green: 0.149, blue: 0.149) // #dc2626
    }
}

// MARK: - Card Primitives

private struct CardIcon: View {
    let systemName: String

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: 14, weight: .regular))
            .foregroundStyle(.secondary)
            .frame(width: 16, height: 16)
    }
}

private struct InstrumentCard<Content: View>: View {
    var cornerRadius: CGFloat = 12
    let theme: RegionTheme
    @ViewBuilder let content: Content

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        content
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .surfaceCard(
                cornerRadius: cornerRadius,
                background: theme.surfaceBackground(for: colorScheme, reduceTransparency: reduceTransparency),
                borderColor: theme.surfaceBorder(for: colorScheme, reduceTransparency: reduceTransparency)
            )
    }
}

private struct InteractiveInstrumentCard<Content: View>: View {
    var cornerRadius: CGFloat = 12
    let theme: RegionTheme
    let isDisabled: Bool
    let action: () -> Void
    @ViewBuilder let content: Content

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorScheme) private var colorScheme
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            content
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .surfaceCard(
                    cornerRadius: cornerRadius,
                    background: theme.surfaceBackground(
                        for: colorScheme,
                        isHovered: isHovered && !isDisabled,
                        reduceTransparency: reduceTransparency
                    ),
                    borderColor: theme.surfaceBorder(
                        for: colorScheme,
                        isHovered: isHovered && !isDisabled,
                        reduceTransparency: reduceTransparency
                    )
                )
                .contentShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        }
        .buttonStyle(CardPressButtonStyle(reduceMotion: reduceMotion))
        .disabled(isDisabled)
        .opacity(isDisabled ? 0.45 : 1.0)
        .onHover { hovering in
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.15)) {
                isHovered = hovering
            }
        }
    }
}

private struct CardPressButtonStyle: ButtonStyle {
    let reduceMotion: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.985 : 1.0)
            .animation(reduceMotion ? nil : .spring(duration: 0.2, bounce: 0.25), value: configuration.isPressed)
    }
}

private struct ChromeGlassContainer<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        if #available(macOS 26.0, *) {
            GlassEffectContainer(spacing: 24) {
                content
            }
        } else {
            content
        }
    }
}

extension View {
    @ViewBuilder
    func chromeGlassSurface(
        cornerRadius: CGFloat = 8,
        fallbackBackground: Color,
        fallbackBorder: Color
    ) -> some View {
        if #available(macOS 26.0, *) {
            self.glassEffect(.regular.interactive(), in: .rect(cornerRadius: cornerRadius))
        } else {
            self
                .background(fallbackBackground)
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(fallbackBorder, lineWidth: 1)
                )
        }
    }

    @ViewBuilder
    func chromeGlassMorph(id: String, in namespace: Namespace.ID) -> some View {
        if #available(macOS 26.0, *) {
            self
                .glassEffectID(id, in: namespace)
                .glassEffectTransition(.materialize)
        } else {
            self
        }
    }

    @ViewBuilder
    func applyProminentGlassButtonStyle() -> some View {
        if #available(macOS 26.0, *) {
            self.buttonStyle(.glassProminent)
        } else {
            self.buttonStyle(.borderedProminent)
        }
    }
}
