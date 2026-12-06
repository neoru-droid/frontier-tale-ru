# Frontier Tale - Русификатор

Сюжетные диалоги, предметы, рецепты, задания, экран модов, редактор карт и подписи мини-карты (`v1.6`, патч `2.2.1`, сборка Steam `26968919`, 7 401 строка, Windows и Steam Deck, без `.exe`).

## Скачать
**[Скачать русификатор v1.6 (FrontierTale-RU-v1.6.zip)](https://github.com/neoru-droid/frontier-tale-ru/releases/download/v1.6.0/FrontierTale-RU-v1.6.zip)** · [Все версии](https://github.com/neoru-droid/frontier-tale-ru/releases) · [Как установить](#установка-windows-0-exe) · [Руководство в Steam](https://steamcommunity.com/sharedfiles/filedetails/?id=3840837132)

- **VirusTotal (`FrontierTale-RU-v1.6.zip`):** [0/58](https://www.virustotal.com/gui/file/33d4a69dedf4fcd32157bab7283e6fa63583265f94ed110230e32f7ecfd0869c) (`SHA-256: 33d4a69dedf4fcd32157bab7283e6fa63583265f94ed110230e32f7ecfd0869c`)

![Frontier Tale - Русификатор](docs/screenshots/cover_wide.png)

## Установка (Windows)
1. Закройте игру, распакуйте архив `FrontierTale-RU-v1.6.zip` целиком в отдельную папку (вместе с папкой `payload/`).
2. Запустите `FrontierTale-RU-Install.bat`, проверьте папку с игрой в окне установщика (для не-Steam версий и любых других папок укажите путь кнопкой **«Обзор...»**) и нажмите **«Установить русификатор»** (в настройках игры оставьте язык **English**).
3. Для удаления нажмите **«Вернуть оригинал»** в том же установщике. После обновлений игры запустите установку повторно.

## Установка (Steam Deck / Linux)
1. Распакуйте архив целиком (вместе с папкой `payload/`) и выполните в терминале:
   ```bash
   chmod +x install-steamdeck.sh && ./install-steamdeck.sh
   ```

После установки папка игры выглядит так:

```text
FrontierTale/
  FrontierTale.exe
  FrontierTale_Data/
    StreamingAssets/Localization/en_US.json
  ru_backup_orig/
```

## Скриншоты
<details>
<summary>Открыть игровые кадры (4)</summary>

![Главное меню](docs/screenshots/guide_1_main_menu.png)
![Выбор сложности](docs/screenshots/guide_2_difficulty.png)
![Диалог](docs/screenshots/guide_3_dialogue.png)
![Инвентарь](docs/screenshots/guide_4_gameplay_ui.png)

</details>

## Обновления
- **[v1.6](https://github.com/neoru-droid/frontier-tale-ru/releases/tag/v1.6.0)** - переход на открытый WPF-установщик без `.exe` (`FrontierTale-RU-Install.bat`), формат `payload/manifest.json` и обновлённый `install-steamdeck.sh`.
- **[v1.5](https://github.com/neoru-droid/frontier-tale-ru/releases/tag/v1.5.0)** - патч `2.2.1` (`26968919`): 366 новых строк редактора карт (тайлы, наборы ресурсов, спавнеры, задания на картах, тест карты, облёт и экспорт видео).
- **[v1.4](https://github.com/neoru-droid/frontier-tale-ru/releases/tag/v1.4.0)** - патч `2.2.0` (`26889260`): 9 новых строк Мастерской Steam и управления (геймпад/мышь), кнопка «Новости», подсказка переноса.
- **[v1.3](https://github.com/neoru-droid/frontier-tale-ru/releases/tag/v1.3.0)** - патч `2.1.7` (`26862122`): экран модов и Мастерской Steam, описания построек и станков.
- **[v1.2](https://github.com/neoru-droid/frontier-tale-ru/releases/tag/v1.2.0)** - патч `2.1.5`: мини-карта, жилища и восстановление ресурсов.
- **[v1.1](https://github.com/neoru-droid/frontier-tale-ru/releases/tag/v1.1.0)** - адаптация под `2.1.0` и обновлённый установщик.
- **[v1.0](https://github.com/neoru-droid/frontier-tale-ru/releases/tag/v1.0.0)** - первый выпуск для Windows и Steam Deck.

Перевод сделан с помощью нейросети и проверен в игре. Найдёте опечатку или косяк - пишите в [Issues](https://github.com/neoru-droid/frontier-tale-ru/issues).

[Релизы](https://github.com/neoru-droid/frontier-tale-ru/releases) · [MIT](LICENSE) · Автор: `neoru-droid`

## Другие бесплатные русификаторы

- [Am I Nima](https://github.com/neoru-droid/am-i-nima-ru) · [Руководство в Steam](https://steamcommunity.com/sharedfiles/filedetails/?id=3847378430)
- [HARMA](https://github.com/neoru-droid/harma-ru) · [Руководство в Steam](https://steamcommunity.com/sharedfiles/filedetails/?id=3846639642)
- [Rekindled: Cozy Tavern Life](https://github.com/neoru-droid/rekindled-ru)
- [The Magus Circle](https://github.com/neoru-droid/the-magus-circle-ru)
- [Playrooms](https://github.com/neoru-droid/playrooms-ru) · [Руководство в Steam](https://steamcommunity.com/sharedfiles/filedetails/?id=3844623165)
- [Deleted Wiki: Clean Up the Lost Files](https://github.com/neoru-droid/deleted-wiki-ru) · [Руководство в Steam](https://steamcommunity.com/sharedfiles/filedetails/?id=3842897222)
- [Zombies Aren't Real](https://github.com/neoru-droid/zombies-arent-real-ru) · [Руководство в Steam](https://steamcommunity.com/sharedfiles/filedetails/?id=3840725363)
- [We March as One](https://github.com/neoru-droid/we-march-as-one-ru) · [Руководство в Steam](https://steamcommunity.com/sharedfiles/filedetails/?id=3840161059)
