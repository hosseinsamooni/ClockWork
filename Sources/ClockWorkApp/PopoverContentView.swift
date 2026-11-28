import ClockWorkCore
import SwiftUI

struct PopoverContentView: View {
    @Bindable var viewModel: ClockWorkViewModel

    @State private var activeScreen: ActiveScreen = .main
    @State private var ntpDraft: String = ""

    private enum ActiveScreen {
        case main
        case timeZonePicker
        case regionPicker
    }

    var body: some View {
        Group {
            switch activeScreen {
            case .main:
                mainView
            case .timeZonePicker:
                SearchablePickerView(
                    title: "Time Zone City",
                    placeholder: "Search city or time zone...",
                    items: viewModel.timeZoneCities.map { city in
                        let utcOffset = TimeZone(identifier: city.id).map {
                            ClockWorkViewModel.utcOffsetString(for: $0, at: viewModel.now)
                        } ?? ""
                        let subtitle = utcOffset.isEmpty ? city.id : "\(utcOffset) • \(city.id)"
                        return SearchablePickerItem(
                            id: city.id,
                            title: city.cityDisplay,
                            subtitle: subtitle,
                            searchText: "\(city.cityDisplay) \(utcOffset) \(city.timeZoneName) \(city.id)"
                        )
                    },
                    selectedID: viewModel.state.timeZoneIdentifier,
                    onSelect: { identifier in
                        activeScreen = .main
                        viewModel.setTimeZone(identifier)
                    },
                    onCancel: {
                        activeScreen = .main
                    }
                )
            case .regionPicker:
                SearchablePickerView(
                    title: "System Region",
                    placeholder: "Search country or locale...",
                    items: viewModel.regions.map { region in
                        SearchablePickerItem(
                            id: region.id,
                            title: region.displayName,
                            subtitle: nil,
                            searchText: "\(region.displayName) \(region.id)"
                        )
                    },
                    selectedID: viewModel.state.regionIdentifier,
                    onSelect: { localeIdentifier in
                        activeScreen = .main
                        viewModel.setRegion(localeIdentifier)
                    },
                    onCancel: {
                        activeScreen = .main
                    }
                )
            }
        }
        .onAppear {
            viewModel.refresh()
        }
    }

    private var mainView: some View {
        VStack(spacing: 0) {
            headerBar

            Divider()

            ScrollView {
                VStack(spacing: 12) {
                    if let errorMessage = viewModel.errorMessage {
                        errorBanner(message: errorMessage)
                    }

                    dateAndTimeSection
                    timeZoneSection
                    regionSection
                }
                .padding(12)
            }

            Divider()

            footerBar
        }
        .frame(width: 360)
        .frame(maxHeight: 560)
    }

    private var headerBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "clock.fill")
                .foregroundStyle(Color.accentColor)
                .font(.system(size: 14))

            Text("ClockWork")
                .font(.headline)

            Spacer()

            if viewModel.isApplying {
                ProgressView()
                    .controlSize(.small)
            }

            Button {
                viewModel.refresh()
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 12, weight: .medium))
            }
            .buttonStyle(.borderless)
            .help("Refresh state")
            .disabled(viewModel.isApplying)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private func errorBanner(message: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.red)
                .font(.system(size: 13))
                .padding(.top, 1)

            Text(message)
                .font(.system(size: 12))
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 4)

            Button {
                viewModel.dismissError()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
        }
        .padding(10)
        .background(Color.red.opacity(0.12))
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.red.opacity(0.3), lineWidth: 1)
        )
    }

    private var dateAndTimeSection: some View {
        SettingsCard(title: "Date & Time") {
            settingRow {
                Toggle("Set time and date automatically", isOn: Binding(
                    get: { viewModel.state.autoTimeEnabled },
                    set: { viewModel.setAutoTime($0) }
                ))
                .toggleStyle(.switch)
                .controlSize(.small)
                .disabled(viewModel.isApplying)
            }

            Divider()

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Source")
                        .font(.system(size: 13))

                    Spacer()

                    Text(viewModel.state.ntpServer)
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)

                    Button(viewModel.isEditingNTP ? "Close" : "Set...") {
                        if !viewModel.isEditingNTP {
                            ntpDraft = viewModel.state.ntpServer
                        }
                        withAnimation(.easeInOut(duration: 0.15)) {
                            viewModel.isEditingNTP.toggle()
                        }
                    }
                    .controlSize(.small)
                }

                if viewModel.isEditingNTP {
                    ntpEditor
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .disabled(!viewModel.state.autoTimeEnabled || viewModel.isApplying)
            .opacity(viewModel.state.autoTimeEnabled ? 1.0 : 0.5)

            Divider()

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Date and time")
                        .font(.system(size: 13))
                    Spacer()
                    Text(viewModel.detailedDateTimeString)
                        .font(.system(size: 12))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }

                HStack(spacing: 8) {
                    DatePicker(
                        "",
                        selection: $viewModel.manualDate,
                        displayedComponents: [.date, .hourAndMinute]
                    )
                    .labelsHidden()
                    .datePickerStyle(.field)
                    .controlSize(.small)

                    Spacer()

                    Button("Apply") {
                        viewModel.setManualDate(viewModel.manualDate)
                    }
                    .controlSize(.small)
                    .buttonStyle(.borderedProminent)
                }
                .disabled(viewModel.state.autoTimeEnabled || viewModel.isApplying)
                .opacity(viewModel.state.autoTimeEnabled ? 0.5 : 1.0)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)

            Divider()

            settingRow {
                Toggle("24-hour time", isOn: Binding(
                    get: { viewModel.state.is24HourTime },
                    set: { viewModel.set24HourTime($0) }
                ))
                .toggleStyle(.switch)
                .controlSize(.small)
                .disabled(viewModel.isApplying)
            }
        }
    }

    private var ntpEditor: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                ForEach(ClockWorkService.commonNTPServers, id: \.host) { preset in
                    Button(preset.label) {
                        ntpDraft = preset.host
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                    .tint(ntpDraft == preset.host ? .accentColor : nil)
                }
            }

            HStack(spacing: 6) {
                TextField("time.apple.com", text: $ntpDraft)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 12, design: .monospaced))

                Button("Apply") {
                    let trimmed = ntpDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !trimmed.isEmpty else { return }
                    viewModel.isEditingNTP = false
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
        .background(Color(nsColor: .controlBackgroundColor).opacity(0.6))
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }

    private var timeZoneSection: some View {
        SettingsCard(title: "Time Zone") {
            settingRow {
                Toggle(
                    "Set time zone automatically using your current location",
                    isOn: Binding(
                        get: { viewModel.state.autoTimeZoneEnabled },
                        set: { viewModel.setAutoTimeZone($0) }
                    )
                )
                .toggleStyle(.switch)
                .controlSize(.small)
                .disabled(viewModel.isApplying)
            }

            Divider()

            HStack {
                Text("Time zone")
                    .font(.system(size: 13))

                Spacer()

                VStack(alignment: .trailing, spacing: 1) {
                    Text(viewModel.state.timeZoneDisplayName)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Text(viewModel.utcOffsetString)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.tertiary)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)

            Divider()

            Button {
                activeScreen = .timeZonePicker
            } label: {
                HStack {
                    Text("Time zone city")
                        .font(.system(size: 13))
                        .foregroundStyle(.primary)

                    Spacer()

                    Text(viewModel.state.timeZoneCityName)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)

                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.tertiary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(viewModel.state.autoTimeZoneEnabled || viewModel.isApplying)
            .opacity(viewModel.state.autoTimeZoneEnabled ? 0.5 : 1.0)
        }
    }

    private var regionSection: some View {
        SettingsCard(title: "Region") {
            Button {
                activeScreen = .regionPicker
            } label: {
                HStack {
                    Text("System Region")
                        .font(.system(size: 13))
                        .foregroundStyle(.primary)

                    Spacer()

                    Text("\(viewModel.state.regionDisplayName) (\(viewModel.state.regionIdentifier))")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)

                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.tertiary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(viewModel.state.autoTimeZoneEnabled || viewModel.isApplying)
            .opacity(viewModel.state.autoTimeZoneEnabled ? 0.5 : 1.0)
        }
    }

    private var footerBar: some View {
        HStack {
            Button("Open System Settings...") {
                viewModel.openSystemSettings()
            }
            .buttonStyle(.link)
            .font(.system(size: 12))

            Spacer()

            Button("Quit") {
                NSApp.terminate(nil)
            }
            .controlSize(.small)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private func settingRow<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        HStack {
            content()
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
    }
}

private struct SettingsCard<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)

            VStack(spacing: 0) {
                content
            }
            .background(Color(nsColor: .controlBackgroundColor).opacity(0.45))
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color(nsColor: .separatorColor), lineWidth: 0.5)
            )
        }
    }
}
