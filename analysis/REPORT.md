# RXTikTok-v2.1.1-48.0.0.ipa — технический разбор

Дата разбора: 2026-12-10
Файл: `C:\Users\ZALMAN\Downloads\Telegram Desktop\RXTikTok-v2.1.1-48.0.0.ipa`
Размер: 529 971 975 байт
SHA-256: `4AD7C6AF26C17D71702BE592AF585960682281CEC00042170146A1131CEE2592`

## 1. Что это

Стандартный TikTok, пересобранный сторонним сервисом и с рантайм-инъекцией твика RXTikTok.

| Параметр | Значение |
|---|---|
| Bundle ID | `com.zhiliaoapp.musically` |
| Версия TikTok | 48.0.0 (build 480032) |
| MinimumOSVersion | 15.0 |
| CFBundleExecutable | `TikTok` (83 104 байт — заглушка-лоадер) |
| Реальный код приложения | `Frameworks/MusicallyCore.framework/MusicallyCore` — 943 765 568 байт |
| Подпись | `_CodeSignature/CodeResources` есть, `embedded.mobileprovision` **отсутствует** (для установки нужна переподпись) |
| Пометка пересборщика | `Payload/TikTok.app/CraftedByJIREX` (14 байт, текст `CraftedByJIREX`) |

## 2. Инъецированные компоненты (Frameworks)

| Файл | Размер | Что это |
|---|---|---|
| `___RXTikTok.dylib` | 38 612 416 | сам твик RXTikTok 2.1.1 (bundle `com.raulsaeed.rxtiktok`, 110 ObjC-классов, ~3285 селекторов) |
| `libFLEX.dylib` + `FLEXing.dylib` | 2,9 МБ + 172 КБ | отладочный тулкит FLEX (инспектор UI/памяти), в оригинале TikTok отсутствует |
| `zxPluginsInject.dylib` | 75 584 | хук NSUserDefaults/SecItem — «починка» app-group контейнеров при сайдлоаде |
| `libsubstrate_shim.dylib` | 55 920 | шим Substrate (нужен твику без джейлбрейка) |

Главный бинарь `TikTok` — штатная заглушка TikTok, в неё добавлены только `LC_LOAD_DYLIB`
на `@rpath/___RXTikTok.dylib`, `@rpath/FLEXing.dylib`, `@rpath/libFLEX.dylib`.
Проверено по таблице символов: заглушка импортирует только `_awemeMain`, dyld/libc/Swift-рантайм,
никакой сетевой/UI-логики в ней нет.

## 3. Как проверялось отсутствие проверки ключа

Искал по всему артефакту:

- все строки `___RXTikTok.dylib` (224 158 строк), секции `__cstring`, `__objc_classname`,
  `__objc_methname`, `__cfstring`, `__DATA`;
- все 19 файлов локализации `RXTikTok.bundle/*.lproj/Localizable.strings` (1225 ключей в en, 1196 в ru);
- `MusicallyCore` — полное потоковое сканирование 943 765 568 байт;
- все ресурсы/plists/js/strings остальных членов IPA.

Шаблоны поиска: `license`, `licence`, `activation key`, `enter key`, `invalid key`,
`key expired`, `RXTikTok key`, `RX key`, `purchase`, `redeem`, `jirex`, `ключ`, `лиценз`.

Результат: **кода и строк проверки ключа/лицензии в этой сборке не найдено.**
В локализациях RXTikTok нет ни одного экрана «введите ключ»/«покупка»; единственное,
что похоже на монетизацию, — страница «Support» (`Buy Me a Coffee`, «Support RXTikTok
and Get Access to Our Beta Testing Group»).

Оговорка: в `__DATA.__data` твика лежит ~342 КБ нечитаемых (похоже, упакованных/обфусцированных)
данных. Если проверка ключа существует, её строки могут быть там или приходить с сервера.
Статически подтвердить «ключ есть» не удалось — но и «ключа точно нет» на 100% утверждать нельзя.

## 4. Признаки пересборки (JIREX)

- `CraftedByJIREX` в корне бандла, запечатан в `CodeResources` — файл добавлен подписантом.
- `CodeResources` пересчитан: все 3186 запечатанных файлов совпадают с содержимым IPA,
  кроме `TikTok` (заменён лоадер) и самого `CodeResources`.
- `archived-expanded-entitlements.xcent` — оригинальные entitlements TikTok (team `MJ797D8U6F`).
- Твик-бинарь (`___RXTikTok.dylib`, SHA-256 `77A7553D700BE7C7CD192A0E42D65ADC9EF70759F1731D4743ED3E014BA3C485`)
  по классам/строкам соответствует официальному RXTikTok 2.1.1: bundle id `com.raulsaeed.rxtiktok`,
  фичи из changelog v2.1.1 (auto story downloads, liquid glass, feed rules и т.д.).
- Заглушка `TikTok`, SHA-256 `878CDE8BA9389C7977C3EE88257793E0BB7293078DBC5A57052601704F4CFF82`.

## 5. Вывод

1. Это не официальная сборка авторов твика, а пересборка стороннего сервиса JIREX
   (подпись, лоадер, FLEX).
2. RXTikTok официально платный (по данным Telegram-канала авторов: v1.0 — 4$ lifetime,
   ключи/лицензии раздаются и продаются), но **в этой конкретной сборке** in-app проверки
   ключа статически не видно.
3. Для установки IPA нужно подписать своим сертификатом: `embedded.mobileprovision` нет.
