# Установка TikTokNoBuy

## Что собирается

`dist/TikTok-48.0.0-TikTokNoBuy.ipa` — **неподписанный** IPA:

* TikTok 48.0.0 (build 480032), исходные бинари из decrypted-сборки;
* из исходного (JIREX) репака удалены: `___RXTikTok.dylib`, `FLEXing.dylib`, `libFLEX.dylib`,
  `libsubstrate_shim.dylib`, `zxPluginsInject.dylib`, `RXTikTok.bundle`, `CraftedByJIREX`,
  их `LC_LOAD_DYLIB` из главного бинаря;
* добавлен `Frameworks/TikTokNoBuy.dylib` + `LC_LOAD_DYLIB @rpath/TikTokNoBuy.dylib`.

**Подписи нет** — её нужно поставить своим сертификатом (любой из способов ниже).

## Способ A. ESign / Feather (платный или бесплатный сертификат на устройстве)

1. Скинуть IPA на iPhone (AirDrop / Files / iCloud).
2. Открыть ESign → Import → выбрать IPA.
3. Подписать своим сертификатом (`.p12` + `.mobileprovision` или аккаунт) → Install.
4. Если ESign спрашивает про dylib injection — ничего добавлять не нужно, наш dylib уже внутри.

## Способ B. Sideloadly (Windows, Apple ID)

1. Установить Sideloadly, подключить iPhone по USB.
2. Перетащить `TikTok-48.0.0-TikTokNoBuy.ipa` в окно Sideloadly.
3. Ввести свой Apple ID (и app-specific password — создаётся на appleid.apple.com; **вводишь сам**).
4. Start. На iPhone: Настройки → Основные → VPN и управление устройством → довериться профилю.
5. Ограничения бесплатного Apple ID: подпись живёт 7 дней, потом переподписать.

## Способ C. TrollStore (если на устройстве уже стоит TrollStore)

1. Открыть TrollStore → Install IPA → выбрать `TikTok-48.0.0-TikTokNoBuy.ipa`.
2. Требуется, чтобы IPA был валидно подписан (ad-hoc достаточно). Если TrollStore ругается —
   переподписать любым ldid-инструментом на устройстве (Filza/NewTerm: `ldid -S Payload/TikTok.app/TikTok`
   и все Mach-O внутри).

## Первый запуск: как проверить, что твик загрузился

1. Через ~2 секунды после запуска TikTok должен появиться алерт **«TikTokNoBuy»**.
   Он показывается один раз на каждую установку (build).
2. Вкладка Shop должна исчезнуть из таб-бара.
3. Лог: `Documents/tiktoknobuy.log` внутри контейнера TikTok.
   Достать можно:
   * Finder (macOS) / iTunes (Windows) → устройство → TikTok → File Sharing → Documents;
   * либо `3uTools` / `iMazing` → Apps → TikTok → Documents;
   * либо через Filza, если есть джейлбрейк/TrollStore:
     `/var/mobile/Containers/Data/Application/<UUID>/Documents/tiktoknobuy.log`.

В логе будут строки вида:

```
[HH:mm:ss.SSS] loaded v0.1.0 into com.zhiliaoapp.musically 48.0.0 (build 480032), iOS 17.x
[HH:mm:ss.SSS] hooks installed: UITabBarController setViewControllers
[HH:mm:ss.SSS] hide shop tab candidate: class=... title=...
```

Если лог пустой/алерта нет — dylib не загрузился (не подписан, не добавлен load command,
или не совпала архитектура). В этом случае нужен crash log: Настройки → Конфиденциальность →
Аналитика и улучшения → Данные аналитики → ищи `TikTok-...`.

## Если TikTok не запускается или не логинится

Это нормальный риск модифицированного клиента и переподписи (app groups/keychain
у TikTok свои). Варианты:

* переподписать ещё раз и перезапустить;
* очистить данные TikTok (удалить приложение) и поставить заново;
* сообщить в лог/чат — будем добавлять обходы (свои, не из RXTikTok).

## Важно

* Модифицированный клиент TikTok нарушает ToS TikTok — аккаунт может получить ограничения.
  Лучше тестировать на отдельном (не основном) аккаунте.
* В сборке нет стороннего кода из RXTikTok/FLEX/JIREX: только оригинальные файлы TikTok
  и наш dylib.
