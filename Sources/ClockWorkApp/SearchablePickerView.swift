import ClockWorkCore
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
    let glassNamespace: Namespace.ID
    let onSelect: (String) -> Void
    let onCancel: () -> Void

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorScheme) private var colorScheme
    @FocusState private var isSearchFocused: Bool
    @State private var query: String = ""

    private let containerPadding: CGFloat = 8
    private let cardCornerRadius: CGFloat = 12

    private var filteredItems: [SearchablePickerItem] {
        PickerSearchEngine.rank(
            items: items,
            query: query,
            title: \.title,
            secondaryText: \.searchText
        )
    }

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Button(action: onCancel) {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 13, weight: .regular))
                            .frame(width: 16, height: 16)
                        Text("Back")
                            .font(.system(size: 12, weight: .medium))
                    }
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 10)
                    .frame(height: 32)
                    .chromeGlassSurface(
                        cornerRadius: 8,
                        fallbackBackground: theme.raisedSurface(for: colorScheme, reduceTransparency: reduceTransparency),
                        fallbackBorder: theme.hairline(for: colorScheme, reduceTransparency: reduceTransparency)
                    )
                    .chromeGlassMorph(id: "chrome-top", in: glassNamespace)
                }
                .buttonStyle(.plain)

                Spacer()

                Text(title)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.primary)

                Spacer()

                Color.clear
                    .frame(width: 64, height: 1)
            }
            .padding(.horizontal, 4)

            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                    .font(.system(size: 13, weight: .regular))
                    .frame(width: 16, height: 16)

                TextField(placeholder, text: $query)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13))
                    .focused($isSearchFocused)
                    .onSubmit {
                        if let first = filteredItems.first {
                            onSelect(first.id)
                        }
                    }

                if !query.isEmpty {
                    Button {
                        query = ""
                    } label: {
                        Image(systemName: "xmark")
                            .foregroundStyle(.secondary)
                            .font(.system(size: 12, weight: .regular))
                            .frame(width: 16, height: 16)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clear search")
                }
            }
            .padding(.horizontal, 12)
            .frame(height: 36)
            .surfaceCard(
                cornerRadius: cardCornerRadius,
                background: theme.surfaceBackground(for: colorScheme, reduceTransparency: reduceTransparency),
                borderColor: theme.hairline(for: colorScheme, reduceTransparency: reduceTransparency)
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
                        LazyVStack(spacing: 4) {
                            ForEach(filteredItems) { item in
                                PickerRowButton(
                                    item: item,
                                    isSelected: item.id == selectedID,
                                    cornerRadius: cardCornerRadius,
                                    theme: theme
                                ) {
                                    onSelect(item.id)
                                }
                                .id(item.id)
                            }
                        }
                    }
                    .onAppear {
                        if filteredItems.contains(where: { $0.id == selectedID }) {
                            proxy.scrollTo(selectedID, anchor: .center)
                        }
                    }
                    .onChange(of: query) { _, newValue in
                        if newValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            if filteredItems.contains(where: { $0.id == selectedID }) {
                                proxy.scrollTo(selectedID, anchor: .center)
                            }
                        } else if let firstID = filteredItems.first?.id {
                            proxy.scrollTo(firstID, anchor: .top)
                        }
                    }
                }
            }
        }
        .padding(containerPadding)
        .frame(width: 396, height: 480)
        .onAppear {
            Task { @MainActor in
                isSearchFocused = true
            }
        }
    }
}

private struct PickerRowButton: View {
    let item: SearchablePickerItem
    let isSelected: Bool
    let cornerRadius: CGFloat
    let theme: RegionTheme
    let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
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
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }

                Spacer()

                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(theme.accent)
                        .frame(width: 16, height: 16)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .surfaceCard(
                cornerRadius: cornerRadius,
                background: isSelected
                    ? theme.raisedSurface(for: colorScheme, reduceTransparency: reduceTransparency)
                    : theme.surfaceBackground(
                        for: colorScheme,
                        isHovered: isHovered,
                        reduceTransparency: reduceTransparency
                    ),
                borderColor: isSelected
                    ? theme.accent.opacity(0.45)
                    : theme.surfaceBorder(
                        for: colorScheme,
                        isHovered: isHovered,
                        reduceTransparency: reduceTransparency
                    )
            )
            .contentShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.14)) {
                isHovered = hovering
            }
        }
    }
}
