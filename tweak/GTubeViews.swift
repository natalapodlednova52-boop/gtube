import SwiftUI

// MARK: - Liquid Glass с фолбэком на iOS 17–25

extension View {
    @ViewBuilder
    func gtGlass(_ palette: GTPalette, scheme: ColorScheme, interactive: Bool = true) -> some View {
        gtGlass(palette, scheme: scheme, in: Capsule(), interactive: interactive)
    }

    @ViewBuilder
    func gtGlass<S: InsettableShape>(
        _ palette: GTPalette,
        scheme: ColorScheme,
        in shape: S,
        interactive: Bool = true
    ) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            self.glassEffect(gtMakeGlass(palette: palette, scheme: scheme, interactive: interactive), in: shape)
        } else {
            self.gtFallbackGlass(palette: palette, scheme: scheme, shape: shape)
        }
        #else
        self.gtFallbackGlass(palette: palette, scheme: scheme, shape: shape)
        #endif
    }

    @ViewBuilder
    func gtFallbackGlass<S: InsettableShape>(palette: GTPalette, scheme: ColorScheme, shape: S) -> some View {
        self
            .background(.ultraThinMaterial, in: shape)
            .background(shape.fill(palette.surfaceContainerHigh.opacity(scheme == .dark ? 0.45 : 0.55)))
            .overlay(shape.strokeBorder(palette.outlineVariant.opacity(0.55), lineWidth: 0.8))
            .shadow(color: Color.black.opacity(scheme == .dark ? 0.35 : 0.14), radius: 14, x: 0, y: 7)
    }
}

#if compiler(>=6.2)
@available(iOS 26.0, *)
private func gtMakeGlass(palette: GTPalette, scheme: ColorScheme, interactive: Bool) -> Glass {
    let tint = palette.surfaceContainerHigh.opacity(scheme == .dark ? 0.28 : 0.32)
    return Glass.regular.tint(tint).interactive(interactive)
}
#endif

// MARK: - Стили и компоненты

struct GTPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.95 : 1.0)
            .opacity(configuration.isPressed ? 0.86 : 1.0)
            .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

struct GTLogo: View {
    let palette: GTPalette
    var size: CGFloat = 34

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.30, style: .continuous)
                .fill(LinearGradient(colors: [palette.primary, palette.tertiary], startPoint: .topLeading, endPoint: .bottomTrailing))
            Image(systemName: "play.fill")
                .font(.system(size: size * 0.42, weight: .bold))
                .foregroundStyle(palette.onPrimary)
                .offset(x: size * 0.02)
            Circle()
                .fill(palette.classicRed)
                .frame(width: size * 0.22, height: size * 0.22)
                .overlay(Circle().strokeBorder(Color.white.opacity(0.9), lineWidth: 1))
                .offset(x: size * 0.27, y: size * 0.27)
        }
        .frame(width: size, height: size)
    }
}

struct M3Card<Content: View>: View {
    let palette: GTPalette
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(palette.surfaceContainerLow, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .strokeBorder(palette.outlineVariant.opacity(0.35), lineWidth: 0.6)
            )
    }
}

struct GTSectionTitle: View {
    let icon: String
    let title: String
    let palette: GTPalette

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(palette.onSecondaryContainer)
                .frame(width: 30, height: 30)
                .background(palette.secondaryContainer, in: Circle())
            Text(title)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(palette.onSurface)
            Spacer(minLength: 0)
        }
    }
}

struct M3ToggleStyle: ToggleStyle {
    let palette: GTPalette

    func makeBody(configuration: Configuration) -> some View {
        let isOn = configuration.isOn
        Button {
            withAnimation(.snappy(duration: 0.22)) {
                configuration.isOn.toggle()
            }
        } label: {
            HStack(spacing: 12) {
                configuration.label
                Spacer(minLength: 8)
                ZStack(alignment: isOn ? .trailing : .leading) {
                    Capsule()
                        .fill(isOn ? palette.primary : palette.surfaceContainerHighest)
                        .overlay(Capsule().strokeBorder(palette.outline.opacity(isOn ? 0 : 0.7), lineWidth: 1))
                        .frame(width: 52, height: 32)
                    Circle()
                        .fill(isOn ? palette.onPrimary : palette.outline)
                        .frame(width: 24, height: 24)
                        .padding(4)
                        .shadow(color: Color.black.opacity(0.18), radius: 2, x: 0, y: 1)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(isOn ? "Включено" : "Выключено")
    }
}

struct M3SegmentedControl<T: Hashable>: View {
    let options: [T]
    let title: (T) -> String
    @Binding var selection: T
    let palette: GTPalette

    var body: some View {
        HStack(spacing: 4) {
            ForEach(options, id: \.self) { option in
                let isSelected = option == selection
                Button {
                    withAnimation(.snappy(duration: 0.22)) {
                        selection = option
                    }
                } label: {
                    Text(title(option))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(isSelected ? palette.onSecondaryContainer : palette.onSurfaceVariant)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                        .background(
                            isSelected ? palette.secondaryContainer : Color.clear,
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                        )
                        .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(GTPressStyle())
                .accessibilityLabel(title(option))
                .accessibilityAddTraits(isSelected ? [.isSelected] : [])
            }
        }
        .padding(4)
        .background(palette.surfaceContainerHigh, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

struct M3Chip: View {
    let title: String
    let selected: Bool
    var dot: Color? = nil
    let palette: GTPalette
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let dot {
                    Circle()
                        .fill(dot)
                        .frame(width: 10, height: 10)
                }
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(selected ? palette.onSecondaryContainer : palette.onSurface)
                    .lineLimit(1)
                if selected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(palette.onSecondaryContainer)
                }
            }
            .padding(.horizontal, 12)
            .frame(height: 36)
            .background(
                selected ? palette.secondaryContainer : palette.surfaceContainerHigh,
                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(selected ? Color.clear : palette.outlineVariant.opacity(0.7), lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(GTPressStyle())
        .accessibilityLabel(title)
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }
}

struct M3PillButton: View {
    let title: String
    var icon: String? = nil
    let palette: GTPalette
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let icon {
                    Image(systemName: icon)
                        .font(.system(size: 13, weight: .semibold))
                }
                Text(title)
                    .font(.system(size: 14, weight: .semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(palette.onPrimary)
            .padding(.horizontal, 18)
            .frame(height: 42)
            .background(palette.primary, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(GTPressStyle())
        .accessibilityLabel(title)
    }
}

// MARK: - Плавающая стеклянная кнопка gtube

struct GTFloatingButton: View {
    @ObservedObject private var store = GTSettingsStore.shared
    @Environment(\.colorScheme) private var scheme
    let onTap: () -> Void

    init(onTap: @escaping () -> Void) {
        self.onTap = onTap
    }

    private var palette: GTPalette { store.colors(scheme: scheme) }

    var body: some View {
        Button(action: onTap) {
            GTLogo(palette: palette, size: 34)
                .frame(width: 58, height: 58)
                .contentShape(Circle())
        }
        .buttonStyle(GTPressStyle())
        .gtGlass(palette, scheme: scheme, in: Circle(), interactive: true)
        .accessibilityLabel("gtube: настройки оформления")
    }
}

// MARK: - Настройки gtube

struct GTSettingsView: View {
    @ObservedObject private var store = GTSettingsStore.shared
    @Environment(\.colorScheme) private var scheme
    let onClose: () -> Void

    init(onClose: @escaping () -> Void) {
        self.onClose = onClose
    }

    private var palette: GTPalette { store.colors(scheme: scheme) }

    var body: some View {
        ZStack {
            palette.surface.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    header
                    appearanceCard
                    resetButton
                    aboutCard
                    Text("gtube 1.0.0 · база YouTube 21.45.4 · оригинальный мод сохранён")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(palette.onSurfaceVariant)
                        .frame(maxWidth: .infinity)
                        .padding(.bottom, 8)
                }
                .padding(16)
            }
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            GTLogo(palette: palette, size: 34)
            VStack(alignment: .leading, spacing: 1) {
                Text("gtube")
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .foregroundStyle(palette.onSurface)
                Text("Оформление · Material Design 3")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(palette.onSurfaceVariant)
            }
            Spacer(minLength: 8)
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(palette.onSurface)
                    .frame(width: 38, height: 38)
                    .background(palette.surfaceContainerHigh, in: Circle())
                    .contentShape(Circle())
            }
            .buttonStyle(GTPressStyle())
            .accessibilityLabel("Закрыть")
        }
    }

    private var appearanceCard: some View {
        M3Card(palette: palette) {
            VStack(alignment: .leading, spacing: 12) {
                GTSectionTitle(icon: "paintpalette.fill", title: "Оформление", palette: palette)
                fieldLabel("Тема")
                M3SegmentedControl(
                    options: GTThemeMode.allCases,
                    title: { $0.title },
                    selection: $store.themeMode,
                    palette: palette
                )
                fieldLabel("Палитра")
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(GTPaletteID.allCases) { id in
                            M3Chip(
                                title: id.title,
                                selected: store.paletteID == id,
                                dot: id.swatchColor,
                                palette: palette
                            ) {
                                store.paletteID = id
                            }
                        }
                    }
                    .padding(.vertical, 2)
                }
                Divider().overlay(palette.outlineVariant.opacity(0.5))
                settingToggle(
                    title: "Material Design 3 акценты",
                    subtitle: "Tint, навигация и элементы управления в цветах выбранной палитры.",
                    isOn: $store.materialEnabled
                )
                settingToggle(
                    title: "Ретро-кнопка «Подписаться» (2021)",
                    subtitle: "Красная прямоугольная кнопка со скруглением 2 px вместо современной pill; серое состояние «Вы подписаны».",
                    isOn: $store.retroEnabled
                )
                settingToggle(
                    title: "Плавающая кнопка gtube",
                    subtitle: "Стеклянная кнопка настроек поверх интерфейса YouTube.",
                    isOn: $store.glassEnabled
                )
            }
        }
    }

    private var aboutCard: some View {
        M3Card(palette: palette) {
            VStack(alignment: .leading, spacing: 10) {
                GTSectionTitle(icon: "info.circle.fill", title: "О приложении", palette: palette)
                Text("gtube — оформление поверх оригинального YouTube 21.45.4: Material Design 3, официальный Liquid Glass iOS 26 (на iOS 26+), ретро-детали 2021 и спокойные палитры цветов. Модификации исходного IPA сохранены.")
                    .font(.system(size: 13))
                    .foregroundStyle(palette.onSurfaceVariant)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 8) {
                    featureBadge("Material 3")
                    featureBadge("Liquid Glass")
                    featureBadge("Retro 2021")
                }
                Text("gtube не связан с Google или YouTube. «YouTube» — товарный знак Google LLC.")
                    .font(.system(size: 11))
                    .foregroundStyle(palette.onSurfaceVariant.opacity(0.8))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var resetButton: some View {
        Button {
            store.resetAll()
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "arrow.counterclockwise")
                    .font(.system(size: 14, weight: .semibold))
                Text("Сбросить оформление")
                    .font(.system(size: 14, weight: .semibold))
            }
            .foregroundStyle(palette.error)
            .frame(maxWidth: .infinity)
            .frame(height: 46)
            .background(palette.error.opacity(0.08), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(palette.error.opacity(0.25), lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(GTPressStyle())
        .accessibilityLabel("Сбросить оформление")
    }

    private func fieldLabel(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(palette.onSurfaceVariant)
    }

    private func settingToggle(title: String, subtitle: String, isOn: Binding<Bool>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Toggle(isOn: isOn) {
                Text(title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(palette.onSurface)
            }
            .toggleStyle(M3ToggleStyle(palette: palette))
            Text(subtitle)
                .font(.system(size: 12))
                .foregroundStyle(palette.onSurfaceVariant)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func featureBadge(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(palette.onSecondaryContainer)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(palette.secondaryContainer, in: Capsule())
    }
}
