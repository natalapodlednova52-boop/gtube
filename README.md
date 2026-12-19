# gtube

Современный iOS-клиент для YouTube: **Material Design 3** + официальный **Liquid Glass** iOS 26 + лёгкие ретро-детали YouTube 2021. Весь интерфейс написан на **SwiftUI** (единственный UIKit-мост — `UIViewRepresentable` вокруг `WKWebView` для показа m.youtube.com).

## Возможности

**Интерфейс (SwiftUI)**
- Плавающая стеклянная шапка с логотипом gtube, кнопками «Назад», поиском и меню.
- Нижний док: Главная · Shorts · Подписки · Библиотека · Настройки с M3 pill-индикатором и анимацией `matchedGeometryEffect`.
- Быстрая панель над доком на странице видео: «В закладки», «Скорость», активный таймер сна.
- Поиск с недавними запросами; шторки настроек, плеера и закладок; тосты; офлайн-оверлей.
- SwiftUI `.sensoryFeedback` для тактильного отклика.

**Дизайн**
- **Material Design 3**: 5 приглушённых палитр (Шалфей, Лаванда, Песок, Туман, Роза), светлая/тёмная/системная тема, M3-компоненты — карточки, чипы, сегментированные кнопки, переключатели, таблетки.
- **Liquid Glass (iOS 26)**: официальный SwiftUI API `.glassEffect(_:in:)` на iOS 26+ (Xcode 26 SDK); на iOS 17–25 автоматический фолбэк на `.ultraThinMaterial` с мягкой обводкой и тенью.
- **Ретро-2021**: красная прямоугольная кнопка «Подписаться» (`#CC0000`, `border-radius: 2px`, uppercase), серое состояние «Вы подписаны», классические акценты — включается/выключается в настройках.
- **Тема сайта m.youtube.com**: внедряемые CSS/JS — приглушённые поверхности в цветах палитры, скругления карточек 16–20 px, M3-чипы и кнопки, скрытие дублирующей навигации сайта; переприменение по `yt-navigate-finish` и `MutationObserver`.

**Привычные функции YouTube**
- Лента, Shorts, подписки, библиотека, поиск, просмотр видео, вход в Google-аккаунт, комментарии, плейлисты, трансляции, Cast, поделиться.
- Picture-in-Picture и фоновый аудио-режим (`UIBackgroundModes: audio`, `allowsPictureInPictureMediaPlayback`).
- Deep links: `gtube://watch?v=ID`, `gtube://open?url=...`.

**Новые улучшения**
- Режим фокуса — скрывает комментарии и похожие видео.
- Скрытие полок Shorts; компактная лента.
- Скорость воспроизведения 0.5×–2× с сохранением.
- Таймер сна 15/30/45/60 мин с обратным отсчётом и автопаузой.
- Локальные закладки «Мои видео» (UserDefaults, не зависят от DOM).
- Недавние поисковые запросы; нативное «Поделиться» и копирование ссылки.
- Офлайн-оверлей с восстановлением соединения и сетевым монитором `NWPathMonitor`.

## Сборка IPA в GitHub Actions

Workflow: `.github/workflows/build-ipa.yml` (запуск на `push` в `main`, тегах `v*`, PR и вручную).

1. Раннер `macos-26`, Xcode 26+ (iOS 26 SDK — нужен для Liquid Glass).
2. Установка XcodeGen и генерация `ios/gtube.xcodeproj` из `ios/project.yml`.
3. `xcodebuild ... CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY=""`.
4. `scripts/package_ipa.sh` собирает `dist/gtube-unsigned.ipa`.
5. Артефакт Actions: `gtube-ipa`; на тег `v*` создаётся GitHub Release с IPA.

Локальная сборка (macOS):

```bash
brew install xcodegen
cd ios && xcodegen generate
xcodebuild -project gtube.xcodeproj -scheme gtube -configuration Release \
  -sdk iphoneos -destination 'generic/platform=iOS' -derivedDataPath build \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" build
cd .. && bash scripts/package_ipa.sh
```

**Установка:** артефакт неподписанный. Для установки на iPhone его нужно подписать своим Apple ID (Sideloadly, AltStore и т.п.) или установить через TrollStore. В CI сертификат не используется.

## Структура проекта

```
.github/workflows/build-ipa.yml   CI-сборка IPA (macos-26)
ios/project.yml                   XcodeGen-описание проекта (iOS 17.0+)
ios/App/Info.plist                Манифест приложения
ios/App/Sources/                  SwiftUI-код
  GTubeApp.swift                  Точка входа (@main)
  RootView.swift                  Корневая компоновка
  Chrome.swift                    Шапка, нижний док, панель плеера
  Sheets.swift                    Настройки, плеер, закладки, поиск
  Components.swift                Liquid Glass, M3-компоненты, логотип
  Theme.swift                     Палитры и цветовые токены
  Models.swift                    AppModel, BookmarkStore
  BrowserController.swift         WKWebView, JS-мост, таймер сна, сеть
  WebPlayerView.swift             UIViewRepresentable для WKWebView
ios/App/Web/gtube.css, gtube.js   Тема m.youtube.com, ретро-кнопка, скорость/пауза
ios/App/Assets.xcassets           AppIcon (генератор scripts/make_icons.py), LaunchBackground
scripts/package_ipa.sh            Упаковка неподписанного IPA
scripts/make_icons.py             Генератор иконок
```

## Ограничения

- gtube — самостоятельная SwiftUI-оболочка над m.youtube.com, а не пересобранный бинарник YouTube из исходного IPA.
- Google может ограничивать вход во встроенном WKWebView — это ограничение Google; воспроизведение и аккаунт работают на стороне YouTube.
- Селекторы m.youtube.com меняются: ретро-кнопка ищется по `aria-label`/тексту и переприменяется динамически, а отдельные стили сайта могут потребовать обновления селекторов.
- Настоящий фоновый звук при заблокированном экране из WKWebView не гарантируется; PiP работает системно.
- gtube не связан с Google или YouTube. «YouTube» — товарный знак Google LLC.
