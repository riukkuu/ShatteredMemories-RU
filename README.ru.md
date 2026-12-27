# Silent Hill: Shattered Memories — нативная версия для Windows

[English version](README.md)

**Пройдите Wii-версию Silent Hill: Shattered Memories как нативную игру для Windows — до 4K, 60 кадров в секунду и выше.**

Silent Hill: Shattered Memories — психологический хоррор: Гарри Мейсон ищет в заснеженном городе свою пропавшую дочь,
с фонариком и телефоном, без оружия. Этот проект превращает Wii-версию игры (PAL, SHLPA4) в программу для Windows.
Это статическая рекомпиляция, а не эмулятор: код игры один раз переводится в C++ и компилируется на вашем ПК, а место
консоли занимает новый рантайм с графикой Vulkan, звуком, сохранениями и современным управлением.

Указание, взмахи и встряхивание Wii Remote заменены клавиатурой с мышью или геймпадом Xbox/PlayStation, а подсказки
в игре показывают кнопки, которыми вы пользуетесь.

<a href="https://recomplauncher.com"><picture><source media="(prefers-color-scheme: dark)" srcset="https://recomplauncher.com/assets/press/launcher/badge-light.svg"><img alt="Get it on RecompLauncher" src="https://recomplauncher.com/assets/press/launcher/badge-dark.svg" height="48"></picture></a>

<table>
<tr>
<td><a href="https://raw.githubusercontent.com/VictorMarcinschi/ShatteredMemories/main/screenshots/flashlight-in-the-snow.jpg"><img src="https://raw.githubusercontent.com/VictorMarcinschi/ShatteredMemories/main/screenshots/flashlight-in-the-snow.jpg" alt="Гарри в заснеженном дворе ночью с фонариком; в подсказке клавиша W"></a></td>
<td><a href="https://raw.githubusercontent.com/VictorMarcinschi/ShatteredMemories/main/screenshots/the-crash.jpg"><img src="https://raw.githubusercontent.com/VictorMarcinschi/ShatteredMemories/main/screenshots/the-crash.jpg" alt="Разбитая красная машина сверху, Гарри лежит в снегу"></a></td>
</tr>
<tr>
<td><a href="https://raw.githubusercontent.com/VictorMarcinschi/ShatteredMemories/main/screenshots/map-of-silent-hill.jpg"><img src="https://raw.githubusercontent.com/VictorMarcinschi/ShatteredMemories/main/screenshots/map-of-silent-hill.jpg" alt="Карта Сайлент Хилла в раме в свете фонарика"></a></td>
<td><a href="https://raw.githubusercontent.com/VictorMarcinschi/ShatteredMemories/main/screenshots/settings-menu.jpg"><img src="https://raw.githubusercontent.com/VictorMarcinschi/ShatteredMemories/main/screenshots/settings-menu.jpg" alt="Страница настроек в меню для ПК"></a></td>
</tr>
</table>

- Разрешение до 4K, от 60 до 240 кадров в секунду при правильной скорости игры
- Клавиатура и мышь, геймпады Xbox и PlayStation, а в подсказках игры — соответствующие им значки кнопок
- F1 показывает текущее управление; любую кнопку можно переназначить
- Поддерживает ваш собственный пак HD-текстур ([docs/HD_TEXTURES.md](docs/HD_TEXTURES.md); в комплект не входит)
- Собственное меню настроек и управления или меню RecompLauncher

**Файлы игры не входят в комплект.** Нужен собственный диск.

## Русская локализация

Это форк проекта [VictorMarcinschi/ShatteredMemories](https://github.com/VictorMarcinschi/ShatteredMemories) (исходный код
под MIT; этот форк распространяется под GPL-3.0): оригинальный рекомпилятор и его описание — там, здесь добавлены
русский интерфейс и патч локализации.

Текст игры переведён на русский локализацией **Metallist** (перевод и шрифт; используется и распространяется с его
разрешения). В репозитории лежит только сам патч — русские строки и шрифт (`localization\ru`, около 240 КБ), без
файлов игры. Установка применяет его сама после распаковки вашего PAL-диска (`tools\localize.ps1`); вручную:

```
powershell -ExecutionPolicy Bypass -File tools\localize.ps1 -Dir gamedata\extracted\DATA
```

Интерфейс лаунчера, настройки и подсказки управления тоже переведены на русский.

## Как играть

1. Запустите `ShatteredMemories.exe`, откройте страницу «Установка» и укажите образ диска (ISO, RVZ, WBFS, CISO, GCZ
   или WIA) либо папку с извлечённым разделом Data Partition.
2. Подождите несколько минут: игра один раз компилируется на вашем ПК. Недостающее скачивается в папку игры:
   компилятор и Windows SDK от Microsoft (130 МБ) — после согласия с их лицензиями — и инструмент
   [Dolphin](https://dolphin-emu.org/) для чтения образов дисков (20 МБ). В Windows ничего не устанавливается.
3. Играйте.

Нужны Windows 10 или 11 (64-бит), процессор с AVX2, видеокарта с Vulkan 1.3 и около 8 ГБ свободного места.

Настройки, сохранения и журналы лежат в `userdata\` рядом с программой ([docs/LAUNCHER.md](docs/LAUNCHER.md)).

## Состояние

Это ранняя версия: работают пролог, меню и первые улицы; целиком игра ещё не пройдена. См.
[docs/STATUS.md](docs/STATUS.md).

## Документация

[Управление](docs/CONTROLS.md) · [Меню](docs/LAUNCHER.md) · [HD-текстуры](docs/HD_TEXTURES.md) · [Состояние](docs/STATUS.md) ·
[Как это работает](docs/DISCOVERY.md) · [Релизы и установка](docs/PACKAGING.md)

## Лицензия

Форк в целом распространяется под GNU General Public License v3.0 ([LICENSE](LICENSE)). Оригинальный проект
(VictorMarcinschi/ShatteredMemories) и взятый из него код — под MIT ([LICENSE-MIT](LICENSE-MIT)). Русский перевод игры и
шрифт (`localization/ru`) — работа Metallist, используются и распространяются с его разрешения. Игра, её название и
содержимое принадлежат их правообладателям; проект с ними не связан. Использованные инструменты:
[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
