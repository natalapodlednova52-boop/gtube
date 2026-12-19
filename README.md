# gtube

Переделанный модифицированный IPA для iOS: **нативный YouTube 21.45.4** (не web) из `ttet.ipa`, переименованный в **gtube** и дополненный SwiftUI-твиком оформления.

## Что сделано с исходным IPA

- `Payload/YouTube.app` → **`Payload/gtube.app`**, бинарник `YouTube` → **`gtube`** (нативный движок YouTube сохранён полностью).
- `Info.plist`: `CFBundleDisplayName`/`CFBundleName` = **gtube**, `CFBundleIdentifier` = **app.gtube.ios**, `CFBundleExecutable` = `gtube`, добавлена URL-схема `gtube://`, вложенные extensions переименованы в `app.gtube.ios.*`. Версия и возможности YouTube (iOS 17.0+, iPhone/iPad, фоновое аудио) сохранены.
- **Иконки**: все `AppIconMain*`, `MODOriginal*`, `MODNeon*`, `icon1–3` заменены на новую иконку gtube (`assets/gtube-icon-1024.png`, генерация через `sips`).
- **Оригинальный мод сохранён**: `Frameworks/MOD.dylib` → `Frameworks/MODCore.dylib` с install name `@rpath/MODCore.dylib`; все его функции (имитация Premium, Sponsor-сегменты и т.д.) остаются.
- **Новый твик gtube** (Swift + SwiftUI, компилируется в `GTubeTweak.dylib`):
  - **Material Design 3**: 5 приглушённых палитр (Шалфей, Лаванда, Песок, Туман, Роза), светлая/тёмная/системная тема, акценты (`tint`, `UINavigationBar`/`UITabBar`, переключатели, слайдеры) в цветах палитры.
  - **Официальный Liquid Glass iOS 26**: SwiftUI `.glassEffect(_:in:)` для плавающей кнопки gtube и шторки настроек на iOS 26+ (сборка с Xcode 26 SDK); на iOS 17–25 — автоматический фолбэк на `.ultraThinMaterial`.
  - **Ретро-детали YouTube 2021**: кнопки «Подписаться» / «Subscribe» / «Вы подписаны» перекрашиваются в красную прямоугольную кнопку `#CC0000` со скруглением `2 px` (серое состояние «Вы подписаны»), вместо современной pill.
  - **SwiftUI-настройки gtube** (открываются по плавающей стеклянной кнопке): тема, палитра, Material 3 акценты, ретро-кнопка, плавающая кнопка, сброс; настройки хранятся в `UserDefaults` (`gtube.settings`).
- **Надёжная загрузка**: слот `LC_LOAD_DYLIB @rpath/MOD.dylib` занимает чистый C-шим без Swift/UIKit-зависимостей (`tweak/MODShim.c`), который через `dlopen` подгружает `MODCore.dylib` и `GTubeTweak.dylib` — при сбое твика приложение всё равно запускается.

## Сборка IPA в GitHub Actions

Workflow: `.github/workflows/build-ipa.yml` (push в `main`, теги `v*`, PR, `workflow_dispatch`), раннер `macos-26`:

1. Скачивает базовый `ttet.ipa` из release-ассета `base-youtube-21.45.4` (137 МБ; в git не хранится).
2. `scripts/build_tweak.sh` компилирует `build/MOD.dylib` (C-шим) и `build/GTubeTweak.dylib` (SwiftUI, `-target arm64-apple-ios17.0`).
3. `scripts/repack_ipa.py` переименовывает приложение, правит Info.plist, подменяет иконки через `sips`, сохраняет `MODCore.dylib`, кладёт шим и твик, удаляет `_CodeSignature` и собирает `dist/gtube.ipa`.
4. Артефакт Actions: `gtube-ipa` (`dist/gtube.ipa`); на тег `v*` создаётся GitHub Release с IPA.

## Структура

```
.github/workflows/build-ipa.yml   CI-сборка gtube.ipa (macos-26)
tweak/MODShim.c                   C-шим в слоте @rpath/MOD.dylib (dlopen MODCore + GTubeTweak)
tweak/GTubeSettings.swift         палитры, темы, GTSettingsStore
tweak/GTubeViews.swift            SwiftUI: Liquid Glass, M3-компоненты, кнопка gtube, настройки
tweak/GTubeRuntime.swift          свайзлы UIKit, ретро-кнопка «Подписаться», акценты, оверлей
scripts/build_tweak.sh            компиляция твика для arm64 iOS 17+
scripts/repack_ipa.py             перепаковка базового IPA в gtube.ipa
assets/gtube-icon-1024.png        мастер-иконка gtube
```

## Установка

`gtube.ipa` — неподписанный перепакованный IPA. Для установки на iPhone подпишите его своим Apple ID (Sideloadly, AltStore и т.п.) или установите через TrollStore. Оригинальный IPA — собственность Google; используйте только для личных целей.

## Ограничения

- Твик меняет оформление поверх нативного YouTube (`UIView`/`UIViewController`-хуки и перекраска кнопок по тексту/`accessibilityLabel`); из-за закрытости YouTube возможны изменения DOM/иерархии в будущих версиях.
- Проверка сборки статическая (компиляция, `otool`, состав IPA); запуск на реальном устройстве требует подписи.
- gtube не связан с Google или YouTube. «YouTube» — товарный знак Google LLC.
