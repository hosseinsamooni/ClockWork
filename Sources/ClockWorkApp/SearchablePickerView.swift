import SwiftUI

struct SearchablePickerItem: Identifiable, Hashable {
    let id: String
    let title: String
    let subtitle: String?
    let searchText: String
}

struct SearchablePickerView: View {
    let title: String
    let placeholder: String
    let items: [SearchablePickerItem]
    let selectedID: String
    let theme: RegionTheme
    let onSelect: (String) -> Void
    let onCancel: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @State private var query: String = ""

    private var filteredItems: [SearchablePickerItem] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return items }
        return items.filter { $0.searchText.localizedCaseInsensitiveContains(trimmed) }
    }

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Button(action: onCancel) {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 11, weight: .medium))
                        Text("Back")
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

                Text(title)
                    .font(.system(size: 13, weight: .medium))

                Spacer()

                Color.clear
                    .frame(width: 56, height: 1)
            }
            .padding(.horizontal, 4)

            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                    .font(.system(size: 12, weight: .medium))
                    .frame(width: 16, height: 16)

                TextField(placeholder, text: $query)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13))

                if !query.isEmpty {
                    Button {
                        query = ""
                    } label: {
                        Image(systemName: "xmark")
                            .foregroundStyle(.secondary)
                            .font(.system(size: 11, weight: .medium))
                            .frame(width: 16, height: 16)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clear search")
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .liquidGlassTile(
                cornerRadius: 12,
                tint: theme.glassTileTint(for: colorScheme),
                borderColor: theme.hairline(for: colorScheme)
            )

            if filteredItems.isEmpty {
                ContentUnavailableView(
                    "No matches",
                    systemImage: "magnifyingglass",
                    description: Text("Try a different search term")
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LiquidGlassGroup(spacing: 8) {
                            LazyVStack(spacing: 8) {
                                ForEach(filteredItems) { item in
                                    PickerRowButton(
                                        item: item,
                                        isSelected: item.id == selectedID,
                                        theme: theme
                                    ) {
                                        onSelect(item.id)
                                    }
                                    .id(item.id)
                                }
                            }
                        }
                    }
                    .onAppear {
                        if filteredItems.contains(where: { $0.id == selectedID }) {
                            proxy.scrollTo(selectedID, anchor: .center)
                        }
                    }
                }
            }
        }
        .padding(12)
        .frame(width: 396, height: 480)
        .background(
            ZStack {
                VisualEffectSurface(material: .hudWindow, blendingMode: .behindWindow)
                theme.windowBackground(for: colorScheme)
                RadialGradient(
                    colors: [
                        theme.accent.opacity(colorScheme == .dark ? 0.24 : 0.16),
                        .clear
                    ],
                    center: .topLeading,
                    startRadius: 8,
                    endRadius: 240
                )
            }
        )
        .clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 32, style: .continuous)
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
        .background(SoftWindowCornerAccessor(cornerRadius: 32))
        .clearWindowContainerBackground()
    }
}

private struct PickerRowButton: View {
    let item: SearchablePickerItem
    let isSelected: Bool
    let theme: RegionTheme
    let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title)
                        .font(.system(size: 13, weight: isSelected ? .medium : .regular))
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    if let subtitle = item.subtitle, !subtitle.isEmpty {
                        Text(subtitle)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }

                Spacer()

                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(theme.accent)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .liquidGlassTile(
                cornerRadius: 12,
                tint: isSelected
                    ? theme.accent.opacity(colorScheme == .dark ? 0.24 : 0.16)
                    : theme.glassTileTint(for: colorScheme, isHovered: isHovered),
                borderColor: isSelected
                    ? theme.accent.opacity(0.55)
                    : theme.tileBorder(for: colorScheme, isHovered: isHovered),
                isInteractive: true
            )
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.14)) {
                isHovered = hovering
            }
        }
    }
}
