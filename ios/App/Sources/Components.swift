import SwiftUI

// MARK: - Liquid Glass с фолбэком на iOS 17–25

extension View {
    @ViewBuilder
    func gtGlass(
        _ colors: GTPaletteColors,
        scheme: ColorScheme,
        tint: Color? = nil,
        interactive: Bool = false
    ) -> some View {
        gtGlass(colors, scheme: scheme, in: Capsule(), tint: tint, interactive: interactive)
    }

    @ViewBuilder
    func gtGlass<S: Shape>(
        _ colors: GTPaletteColors,
        scheme: ColorScheme,
        in shape: S,
        tint: Color? = nil,
        interactive: Bool = false
    ) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            self.glassEffect(gtMakeGlass(colors: colors, scheme: scheme, tint: tint, interactive: interactive), in: shape)
        } else {
            self.gtFallbackGlass(colors: colors, scheme: scheme, shape: shape)
        }
        #else
        self.gtFallbackGlass(colors: colors, scheme: scheme, shape: shape)
        #endif
    }

    @ViewBuilder
    func gtFallbackGlass<S: Shape>(colors: GTPaletteColors, scheme: ColorScheme, shape: S) -> some View {
        self
            .background(.ultraThinMaterial, in: shape)
            .background(
                shape.fill(colors.surfaceContainerHigh.opacity(scheme == .dark ? 0.45 : 0.55))
            )
            .overlay(
                shape.strokeBorder(colors.outlineVariant.opacity(0.55), lineWidth: 0.8)
            )
            .shadow(color: Color.black.opacity(scheme == .dark ? 0.35 : 0.12), radius: 16, x: 0, y: 8)
    }
}

#if compiler(>=6.2)
@available(iOS 26.0, *)
private func gtMakeGlass(
    colors: GTPaletteColors,
    scheme: ColorScheme,
    tint: Color?,
    interactive: Bool
) -> Glass {
    let resolvedTint = tint ?? colors.surfaceContainerHigh.opacity(scheme == .dark ? 0.28 : 0.32)
    return Glass.regular.tint(resolvedTint).interactive(interactive)
}
#endif

// MARK: - Стили нажатий

struct GTPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
            .opacity(configuration.isPressed ? 0.86 : 1.0)
            .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

// MARK: - Логотип

struct GTLogo: View {
    let colors: GTPaletteColors
    var size: CGFloat = 28

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.30, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [colors.primary, colors.tertiary],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            Image(systemName: "play.fill")
                .font(.system(size: size * 0.42, weight: .bold))
                .foregroundStyle(colors.onPrimary)
                .offset(x: size * 0.02)
            Circle()
                .fill(colors.classicRed)
                .frame(width: size * 0.22, height: size * 0.22)
                .overlay(Circle().strokeBorder(Color.white.opacity(0.9), lineWidth: 1))
                .offset(x: size * 0.27, y: size * 0.27)
        }
        .frame(width: size, height: size)
    }
}

// MARK: - Круглая стеклянная кнопка

struct GlassCircleButton: View {
    let icon: String
    let label: String
    let colors: GTPaletteColors
    let action: () -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(colors.onSurface)
                .frame(width: 44, height: 44)
                .contentShape(Circle())
        }
        .buttonStyle(GTPressStyle())
        .gtGlass(colors, scheme: scheme, in: Circle(), interactive: true)
        .accessibilityLabel(label)
    }
}

// MARK: - Карточка Material 3

struct M3Card<Content: View>: View {
    let colors: GTPaletteColors
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(colors.surfaceContainerLow, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .strokeBorder(colors.outlineVariant.opacity(0.35), lineWidth: 0.6)
            )
    }
}

struct SectionTitle: View {
    let icon: String
    let title: String
    let colors: GTPaletteColors

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(colors.onSecondaryContainer)
                .frame(width: 30, height: 30)
                .background(colors.secondaryContainer, in: Circle())
            Text(title)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(colors.onSurface)
            Spacer(minLength: 0)
        }
    }
}

struct M3IconBadge: View {
    let icon: String
    let colors: GTPaletteColors
    var size: CGFloat = 36

    var body: some View {
        Image(systemName: icon)
            .font(.system(size: size * 0.42, weight: .semibold))
            .foregroundStyle(colors.onSecondaryContainer)
            .frame(width: size, height: size)
            .background(colors.secondaryContainer, in: Circle())
    }
}

// MARK: - Переключатель M3

struct M3ToggleStyle: ToggleStyle {
    let colors: GTPaletteColors

    func makeBody(configuration: Configuration) -> some View {
        let isOn = configuration.isOn.wrappedValue
        Button {
            withAnimation(.snappy(duration: 0.22)) {
                configuration.isOn.wrappedValue.toggle()
            }
        } label: {
            HStack(spacing: 12) {
                configuration.label
                Spacer(minLength: 8)
                ZStack(alignment: isOn ? .trailing : .leading) {
                    Capsule()
                        .fill(isOn ? colors.primary : colors.surfaceContainerHighest)
                        .overlay(
                            Capsule().strokeBorder(
                                colors.outline.opacity(isOn ? 0 : 0.7),
                                lineWidth: 1
                            )
                        )
                        .frame(width: 52, height: 32)
                    Circle()
                        .fill(isOn ? colors.onPrimary : colors.outline)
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

// MARK: - Сегментированный контрол M3

struct M3SegmentedControl<T: Hashable>: View {
    let options: [T]
    let title: (T) -> String
    @Binding var selection: T
    let colors: GTPaletteColors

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
                        .foregroundStyle(isSelected ? colors.onSecondaryContainer : colors.onSurfaceVariant)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                        .background(
                            isSelected ? colors.secondaryContainer : Color.clear,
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
        .background(colors.surfaceContainerHigh, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

// MARK: - Чип M3

struct M3Chip: View {
    let title: String
    let selected: Bool
    var dot: Color? = nil
    var icon: String? = nil
    let colors: GTPaletteColors
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let dot {
                    Circle()
                        .fill(dot)
                        .frame(width: 10, height: 10)
                }
                if let icon {
                    Image(systemName: icon)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(selected ? colors.onSecondaryContainer : colors.onSurfaceVariant)
                }
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(selected ? colors.onSecondaryContainer : colors.onSurface)
                    .lineLimit(1)
                if selected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(colors.onSecondaryContainer)
                }
            }
            .padding(.horizontal, 12)
            .frame(height: 36)
            .background(
                selected ? colors.secondaryContainer : colors.surfaceContainerHigh,
                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(
                        selected ? Color.clear : colors.outlineVariant.opacity(0.7),
                        lineWidth: 1
                    )
            )
            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(GTPressStyle())
        .accessibilityLabel(title)
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }
}

// MARK: - Кнопка-таблетка M3

struct M3PillButton: View {
    let title: String
    var icon: String? = nil
    var filled: Bool = true
    let colors: GTPaletteColors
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
            .foregroundStyle(filled ? colors.onPrimary : colors.primary)
            .padding(.horizontal, 18)
            .frame(height: 42)
            .background(filled ? colors.primary : Color.clear, in: Capsule())
            .overlay(
                Capsule().strokeBorder(filled ? Color.clear : colors.outlineVariant, lineWidth: 1)
            )
            .contentShape(Capsule())
        }
        .buttonStyle(GTPressStyle())
        .accessibilityLabel(title)
    }
}

// MARK: - Шапка шторки

struct SheetHeader: View {
    let title: String
    let subtitle: String
    let colors: GTPaletteColors
    let onClose: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            GTLogo(colors: colors, size: 30)
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(colors.onSurface)
                Text(subtitle)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(colors.onSurfaceVariant)
            }
            Spacer(minLength: 8)
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(colors.onSurface)
                    .frame(width: 38, height: 38)
                    .background(colors.surfaceContainerHigh, in: Circle())
                    .contentShape(Circle())
            }
            .buttonStyle(GTPressStyle())
            .accessibilityLabel("Закрыть")
        }
    }
}

// MARK: - Всплывающее уведомление

struct ToastView: View {
    let text: String
    let colors: GTPaletteColors

    var body: some View {
        Text(text)
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(colors.onSurface)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 18)
            .padding(.vertical, 11)
            .background(colors.surfaceContainerHighest, in: Capsule())
            .overlay(Capsule().strokeBorder(colors.outlineVariant.opacity(0.5), lineWidth: 0.7))
            .shadow(color: Color.black.opacity(0.18), radius: 14, x: 0, y: 6)
            .padding(.horizontal, 24)
            .accessibilityLabel(text)
    }
}

// MARK: - Оверлей отсутствия сети

struct OfflineOverlay: View {
    let colors: GTPaletteColors
    let onRetry: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "wifi.slash")
                .font(.system(size: 34, weight: .medium))
                .foregroundStyle(colors.onSurfaceVariant)
            Text("Нет подключения")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(colors.onSurface)
            Text("Проверьте интернет и попробуйте ещё раз.")
                .font(.system(size: 14))
                .foregroundStyle(colors.onSurfaceVariant)
                .multilineTextAlignment(.center)
            M3PillButton(title: "Повторить", icon: "arrow.clockwise", colors: colors, action: onRetry)
                .padding(.top, 4)
        }
        .padding(28)
        .background(colors.surfaceContainerLow, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .strokeBorder(colors.outlineVariant.opacity(0.4), lineWidth: 0.7)
        )
        .shadow(color: Color.black.opacity(0.2), radius: 24, x: 0, y: 12)
        .padding(36)
    }
}
