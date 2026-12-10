# TikTokNoBuy

Свой свободный твик для TikTok (iOS): повторяем фичи RXTikTok, но без ключей, лицензий и чужого кода.

> **Важно**
> * Это независимая реализация: исходники RXTikTok не используются, код пишется с нуля.
> * Модифицированный клиент TikTok нарушает ToS TikTok. Возможны ограничения/бан аккаунта — ставишь на свой риск.
> * Никакой обход платных лицензий: проект не трогает RXTikTok и его ключи.

## Что уже есть

| Этап | Статус |
|---|---|
| Разбор оригинального IPA (структура, JIREX-репак, найденные компоненты) | ✅ `analysis/REPORT.md` |
| Каркас проекта + CI-сборка `.dylib` (Linux clang + ld64.lld и macOS) | ✅ `.github/workflows/build.yml` |
| Сборка готового IPA: сток TikTok 48.0.0 + наш dylib, без RXTikTok/FLEX/JIREX | ✅ `dist/TikTok-48.0.0-TikTokNoBuy.ipa` (SHA-256 `7c6922a5…1bee64`) |
| Первая фича: скрытие вкладки Shop + алерт/лог проверки инъекции | ✅ v0.1.0 |
| Проверка инъекции на реальном iPhone | ⏳ нужен девайс |
| Остальные фичи | ⏳ `docs/ROADMAP.md` |

## Файлы

* `dist/TikTok-48.0.0-TikTokNoBuy.ipa` — неподписанный IPA (514.8 МБ): TikTok 48.0.0 (480032)
  без RXTikTok/FLEX/JIREX + `TikTokNoBuy.dylib`. Подписать своим сертификатом — см. `docs/INSTALL.md`.
* `tools/pack_ipa.py` — сборщик IPA: чистит репак, патчит load commands, вкладывает dylib.

## Как это устроено

* `Tweak.m` — весь код твика. Без Theos/Logos/Substrate: чистый Objective-C,
  конструктор dylib + swizzling через `objc/runtime.h`. Такой dylib можно
  инжектировать в подписываемый IPA (Sideloadly / ESign / TrollStore).
* Сборка — GitHub Actions на macOS-раннере (`xcrun clang` + iPhoneOS SDK).
* Лог пишется в `Documents/tiktoknobuy.log` контейнера TikTok (TikTok отдаёт
  Documents по Files/ iTunes — можно вытащить лог с устройства).
* Настройки — `NSUserDefaults` с префиксом `tnb_` (пока через код, позже — экран настроек).

## Сборка

```bash
# на macOS с установленным Xcode:
SDK=$(xcrun --sdk iphoneos --show-sdk-path)
xcrun --sdk iphoneos clang -isysroot "$SDK" \
  -arch arm64 -arch arm64e -miphoneos-version-min=15.0 \
  -fobjc-arc -O2 -dynamiclib \
  -framework Foundation -framework UIKit \
  -o TikTokNoBuy.dylib Tweak.m
```

В CI: push в `main` → artifact `TikTokNoBuy.dylib`.

## Установка (черновик)

1. Взять **чистый** decrypted IPA TikTok 15.x (без RXTikTok/FLEX).
2. Инжектировать `TikTokNoBuy.dylib` в `Payload/TikTok.app/Frameworks/`
   и добавить `LC_LOAD_DYLIB` (`@rpath/TikTokNoBuy.dylib`).
3. Подписать своим сертификатом (ESign/Sideloadly) и установить.

Пока это ручной путь; позже сделаем скрипт/CI-артефакт «чистый IPA + наш dylib».

## План фич

Полный список и порядок — в `docs/ROADMAP.md`.
