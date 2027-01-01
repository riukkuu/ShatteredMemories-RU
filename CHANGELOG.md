# Changes

## 1.2 (русский форк)

- **Белые текстуры и зелёные персонажи на Radeon RX 9070 (титры, заставки, вся игра)**: компилятор шейдеров AMD (LLPC)
  неверно компилировал старый шейдер, который собирал константы TEV в локальные массивы (та же ошибка, что исправлена в
  порте 0.1.14). Шейдер переписан на `switch` без массивов, заодно рисуется результат последней стадии TEV — чёрные
  зеркала снова отражают. На других видеокартах картинка не изменилась (проверено на записях кадров).
- **Сохранение не зависает, если файл на секунду занял антивирус или облако**: открытие, удаление и замена файлов NAND
  ждут до 3 с, файл, который нельзя заменить, но можно переписать, пишется на месте; старый сейв больше не удаляется до
  записи нового. Раньше после фото рамка «Сохранение» и часы телефона могли остаться на экране навсегда.
- **Плавность картинки**: часы игры подстраиваются под частоту монитора (пропадают подёргивания раз в 10–17 с), а окно
  показывает кадры в том порядке, в котором их сделала игра (без коротких рывков). В журнале — строки `display: … in
  step` и счётчик кадров не по порядку в строке `presenter:`.
- **Долгая игра без вылета**: неиспользуемые копии экрана (EFB) теперь освобождаются вместе со своими наборами
  дескрипторов; раньше через 2–3 часа игра падала с «out of EFB copy descriptor sets», а потребление видеопамяти росло.
- **Яркая линия у правого и нижнего края кадра**: квадрат свечения обрезается по центру последнего текселя (отключается
  `SHSM_CORNER_EDGE=0`).
- **Подсказки «удерживайте»**: иногда одна-две подсказки оставались без значка стика — теперь они ждут, пока игровая
  таблица текстов заполнится целиком.
- **Установка и обновление**: сборка берёт собственный CMake Visual Studio (иначе иконки не собирались, ошибка RC1107);
  игра больше не собирается clang 19 из Visual Studio 2022 (такая сборка падала при запуске, «exit code 3») — нужен
  clang 22 или новее, иначе установщик скачивает проверенный компилятор; при обновлении поверх старой версии изменённые
  файлы исходников определяются по SHA-256, а не по дате, и даты «из будущего» из zip больше не ломают Ninja.
- **Американский диск NTSC-U (США, R5WEA4)**: лаунчер и установщик принимают и европейский диск PAL (SHLPA4), и
  американский — образ (ISO, RVZ, WBFS, CISO, GCZ, WIA) или извлечённый раздел Data Partition. Диск определяется сам, по
  заголовку образа или `sys\boot.bin` (для GCZ — через инструмент Dolphin); под него берутся свои хеши файлов
  (`tools\recomp\config\<id>\extract_sha1.txt`), своя конфигурация рекомпилятора и своя сборка. Установленный диск
  запоминается в `gamedata\title.txt`; выбор другого диска заменяет сохранённые файлы и пересобирает игру.
- Конфигурация американского диска: `tools\recomp\config\R5WEA4\` (анализ кода, HLE, символы, константы заголовка
  `title.txt`), его переведённый код — в `generated_ntsc\` (`tools\build.ps1 -Title R5WEA4`). Рантайм берёт
  различающиеся между дисками значения из конфигурации: смещения меню и телефона, таблицу подсказок, режим
  пробуждения Wii Remote, тайминги VI, расшифровку WPAD и т. д.
- **Русская локализация американского диска** от Metallist — патч `localization\ru_ntsc` (~1,7 МБ, поле
  `"game": "R5WEA4"` в `patch.json`): две таблицы русских строк, кириллический шрифт и 17 переведённых экранов
  предупреждений и безопасности. Установщик применяет его к файлам американского диска сам, как и `localization\ru` к
  европейскому. Переключатель RU | EN меняет и текст, и шрифт, и экраны в памяти, ничего не переписывая на диске.
- `tools\localize.ps1` берёт диск из `patch.json` (поле `"game"`), `tools\setup.ps1` и `tools\build.ps1` понимают оба
  диска, `recomplauncher.json` и экран установки больше не говорят только о PAL.
- Контрольная сумма списка текстур: для диска без `texture_hashes.txt` установщик не отбрасывает файлы HD-пака, а
  передаёт их рекомпилятору, который сам решает, что подходит.
- **Установка из папки со скобками**: если в пути к игре есть `[`, `]`, `*` или `?` (например,
  `[00] Games\[18] Konami\Silent Hill\[00] Silent Hill - Shattered Memories\...`), CMake принимал их за шаблон поиска
  файлов, не находил свои файлы компилятора и считал clang-cl неизвестным компилятором — установка останавливалась на
  «Сборке рекомпилятора». Теперь `tools\build.ps1` в таком случае собирает игру через ссылку на папку игры с обычным
  именем (`%LOCALAPPDATA%\ShatteredMemories\build-<хеш>`): права администратора не нужны, а готовые файлы как и раньше
  оказываются в `build\release` самой игры.
- **Папка пользователя с кириллицей (и любым не-ASCII именем)**: если путь к папке игры или к папке пользователя
  (`userdata`, `%RECOMPLAUNCHER_DATA%\user` или `--user`) содержит русские буквы, игра при обычном запуске в окне
  падала сразу после старта: `settings.ini` искался как путь в UTF-8, а игра получает свои аргументы в системной
  кодировке Windows. Теперь настройки читаются по тому же пути, что и остальные файлы игры (диск, NAND, журнал);
  заодно поправлен самотест `--selftest settings` с таким путём.

## 1.1 (русский форк)

- **Один переключатель языка RU/EN**: кнопка **RU | EN** в правом верхнем углу лаунчера (или клавиша **L**) сразу меняет
  язык всего — меню, все 16 настроек с описаниями, экраны управления и установки, подсказки, диалоги, строки установщика
  и текст со шрифтом в самой игре (русский патч Metallist или оригинальные английские файлы PAL-диска). Выбор хранится в
  `settings.ini` (`[launcher] language=ru|en`) и передаётся игре при запуске; вручную — `--lang ru|en` или `SHSM_LANG`.
- Язык игры переключается **мгновенно и без перезаписи файлов**: игра при чтении `files/data.arc` и `sys/main.dol`
  подставляет в память либо русские байты, либо оригинальные (`localization\ru\*_orig.bin`, `runtime/core/localization.cpp`).
- **Счётчик FPS**: настройка «Счётчик FPS» в лаунчере (и в `recomplauncher.json`), клавиша **F10** в игре; частота кадров
  рисуется в левом верхнем углу экрана обоими способами вывода (Vulkan-презентер и окно GDI).
- Строки самого порта (справка F1, подсказки, пункт выхода в меню паузы, подписи действий) — на русском и английском.
- `recomplauncher.json`: добавлены настройки «Язык» и «Счётчик FPS».
- Исправлено после аудита: F10 в игре (это системная клавиша, приходит как `WM_SYSKEYDOWN`); заголовки разделов на
  странице «Параметры» больше не перекрываются полосой выделения; счётчик FPS компактнее (1,6 % высоты кадра);
  GDI-окно перерисовывается при смене числа, а не на каждом тике таймера; `SHSM_LANG` не зависит от регистра;
  `localize.ps1` проверяет и оригинальные файлы `*_orig.bin`, без которых не работает английский режим.
- **Понятная ошибка на странице «Установка»**: если сборка остановилась, страница показывает последние строки
  установщика — путь к журналу и сами строки ошибки компилятора (раньше выводилась только последняя строка, то есть
  одна фраза «Сборка остановлена. Полный журнал: …»). Если строки, похожей на ошибку, в журнале нет, берутся его
  последние строки. Текст переносится и ограничен по высоте, чтобы не наезжать на кнопки; полный журнал — в
  `gamedata\setup.log`.

## 1.0 (русский форк)

Первый релиз русского форка на основе [VictorMarcinschi/ShatteredMemories](https://github.com/VictorMarcinschi/ShatteredMemories)
0.1.13. Лицензия форка — GPL-3.0, код оригинала остаётся под MIT (`LICENSE-MIT`).

- Лаунчер полностью на русском: меню, все 15 настроек с описаниями, экраны управления и установки, подсказки, диалоги.
- Русская локализация игры от Metallist: патч `localization\ru` (~240 КБ, только строки и шрифт, без файлов игры).
  Установщик применяет его сам после распаковки PAL-диска (`tools\localize.ps1`), повторный запуск безопасен.
- Русский текст, который добавляет порт: справка по управлению на F1, подсказки про стик в игре, пункт «Выйти на
  рабочий стол» в меню паузы.
- `recomplauncher.json` переведён на русский.
- В релизный zip входят `localization\ru`, `tools\localize.ps1`, `README.md`, `README.ru.md`, `LICENSE-MIT`.

## 0.1.13

- HD textures: the set-up checks a pack before it does anything else. One for another game or console, or one of PNG files, is
  refused at once with the reason. Files that cannot be used are left out and counted, with the reason
  ([what a pack needs](docs/HD_TEXTURES.md#what-a-pack-needs)).

## 0.1.12

- HD textures: the set-up takes your own copy of an HD pack made for the Wii version in Dolphin (.rar, .zip, .7z or a
  folder), and the game draws it. No pack is included. It can be added later in Settings, "HD Textures", which also
  switches it off ([docs/HD_TEXTURES.md](docs/HD_TEXTURES.md)).

## 0.1.11

- Setting up needs neither Visual Studio nor the Vulkan SDK any more. If this PC has no Visual Studio, the set-up downloads
  Microsoft's compiler and Windows SDK (130 MB) into the game's folder, once you have accepted their licences. Nothing is
  installed in Windows.
- The set-up takes a disc image directly (ISO, RVZ, WBFS, CISO, GCZ, WIA). If Dolphin is not on this PC, it downloads
  Dolphin's disc tool (20 MB) from dolphin-emu.org. A wrong disc is refused before anything is downloaded.

## 0.1.10

- Textures no longer turn white after a long session. The renderer had room for 4,096 textures and never gave one back;
  now those not seen for the longest time make room for new ones, which also keeps the video memory in use bounded.

## 0.1.9

- The game's main menu has a third line, "Quit to Desktop", in the language of the game. It closes the PC menu too.
- RecompLauncher: the two buttons for pulling down obstacles can be changed there as well, and its page says that Play
  goes straight into the game.

## 0.1.8

- Pulling obstacles down in a chase takes one button: LB when it stands on the left, RB on the right (L1 / R1, on the
  keyboard Q / E). The game's hint shows the button, and its arrow points at the obstacle. The controls page can change them.
- Shaking a pursuer off while climbing or crawling works the way it does when one jumps Harry: push a stick, W A S D, an
  arrow key or the mouse, any way. The shake button (a click of the right stick, Space) does too. The game gives a little
  over a second for it.

## 0.1.7

- Throwing pursuers off: while one holds Harry, push either stick the way it is to go; on the keyboard W A S D, the arrow
  keys or a flick of the mouse. Pushing again, or holding on, tries again. LB + right stick still works.
- The phone's camera shows its picture. Copies of a picture without transparency were taken over as see-through.
- Leaving the game alone for a few minutes no longer brings up the "Wii Remote disconnected" message: the game switched
  the idle remote off, and nothing could switch it on again. If the link is ever closed, the remote now comes back.
- Fixed a crash that could come when a movie started, for one the title screen's after five minutes without a press.

## 0.1.6

- The game's own hints show the new control: "A + LT + LS Grab" and "A + LT + LS Turn" (the mouse on the keyboard), the
  left stick beside "Tilt" for mementos, and the lesson and the Hints page about holding things say so too.

## 0.1.5

- On a controller the left stick pulls and turns what you hold, so the right thumb can stay on A (hold A + LT, or RB).
  RT + left stick turns an object in the hand. Walking waits meanwhile; the right stick still works as before.

## 0.1.4

- The sound no longer comes before the lips in cutscenes. 0.1.3 added a guessed delay on top of the measured one; now only
  the measured one counts. It also stays right after a dropout and while other programs play sound: Windows then named
  40 ms where one pair of headphones took 224. "Cutscene Sound Delay" in the menu adds to it or takes away.
- Harry is in the car again after the crash. The way 0.1.3 made a cutscene wait for its sound removed him.

## 0.1.3

- Lips and voices in cutscenes: the sound's own delay no longer grows while you play, and a cutscene's picture now waits
  for its sound. A setting in the menu changes the amount.
- With a dial in the hand (both mouse buttons, or the middle one), moving the mouse sideways turns it. On a controller
  the right stick does. The mouse wheel turns whatever is held; Z and X work as before.
- Mementos turn and tip with the mouse or the right stick.
- While the phone is out, the arrow keys and the controller's D-pad move through its menus. The game's hint shows them.

## 0.1.2

- Shadows are smooth. The game stores a shadow's depth in 256 steps, which drew dashed bands on nearby surfaces and
  dropped the shadows of low things far from the light; they are now drawn and compared in 65,536 steps.
- Above the original resolution, strips of light and shadow no longer appear on the ground and change with the picture:
  the edge of the shadow map kept a line of the previous picture.
- Snow no longer thins out for two seconds after a cut. The flakes of the new place were tested against the roofs of
  the old one.
- Saving a picture's data with F12 stops the game's time meanwhile. Before, a cutscene raced to catch up with its sound
  and things could vanish from it, such as the car after the crash.

## 0.1.1

- The pointer reaches the whole screen at every frame rate. Above 100 pictures a second it moved only an eighth of the
  way: the game's own list of recent pointer samples lost one entry whenever a single new sample came in.
- Above 60 pictures a second the game no longer takes a slow moment for a hung graphics unit: it waits a full second
  again, as on the console.
- The game has an icon. Set-up makes it on your PC from the title logo on your disc; the menu window uses it too.

## 0.1.0

First version. Vulkan renderer up to 4K, 60 to 240 pictures a second, menu, keyboard and mouse, Xbox and PlayStation
controllers with matching button pictures, help on F1, RecompLauncher support.
