# winget (`tools/winget`)

English: [winget.md](winget.md).

Цель: `winget install Loglux.BlueEdit` на любой Windows 10 или 11, где winget есть с системой. winget ставит из
[microsoft/winget-pkgs](https://github.com/microsoft/winget-pkgs): пакет там — три YAML-файла на версию (манифесты),
которые добавляются pull request'ом; его проверяет конвейер Microsoft (ставит пакет в чистой виртуальной машине,
проверяет установщик антивирусом) и принимает модератор. Начато 9 ноября 2026 года с версии 0.4.9: pull request
[microsoft/winget-pkgs#475293](https://github.com/microsoft/winget-pkgs/pull/475293) из форка `loglux/winget-pkgs`,
там же в тот день принято соглашение Microsoft для участников (CLA, как частное лицо). 17 декабря 2026 года, всё ещё в
ожидании модератора, тот же pull request переведён на 0.4.11 (папка 0.4.9 заменена на 0.4.11, заголовок изменён), чтобы
первая установка получила установщик, который не скачивает модели заново. Схема манифестов 1.28 — её
требует шаблон pull request'а в winget-pkgs.

## Манифесты

`tools/winget/make.py <версия>` пишет их в `publish-winget\manifests\l\Loglux\BlueEdit\<версия>\` — тот путь, что у
них в winget-pkgs (`.\tasks.ps1 winget <версия>` заодно прогоняет `winget validate`). Между версиями меняются только
адрес установщика, его SHA-256 (из digest файла в выпуске на GitHub) и дата выпуска; остальное задано в скрипте.

| Поле | Значение | Почему |
|---|---|---|
| `PackageIdentifier` | `Loglux.BlueEdit` | издатель.имя, издатель — как на GitHub; после публикации не меняется |
| `InstallerType` | `inno` | установщик — Inno Setup ([installer.ru.md](installer.ru.md)); winget знает его ключи тихой установки (`/VERYSILENT /SUPPRESSMSGBOXES /NORESTART`) |
| `Scope` | `user` | установщик ставит только для пользователя (`PrivilegesRequired=lowest`): без прав администратора |
| `ProductCode`, `AppsAndFeaturesEntries` | `{6A3F1C2E-…}_is1`, BlueEdit, Vladislav Sorokin | как установленную программу знают «Программы и компоненты» (AppId Inno + `_is1`): по этому `winget list` и `winget upgrade` её находят, и когда она поставлена не через winget |
| `UpgradeBehavior` | `install` | установщик ставит поверх старой версии |
| `Commands` | `be` | установщик добавляет свою папку в PATH пользователя (отмечено по умолчанию) |

Только установщик, не zip: zip был бы «portable»-пакетом, вторым путём к той же программе со своим PATH;
пользователь winget ждёт установщик.

Тихая установка с настройками по умолчанию — то, что запускает winget, — ничего не скачивает (ни проверка, ни модель,
ни инструменты кода не выбраны), кладёт `be` в PATH, добавляет «Open with BlueEdit» и модуль картинок формул:
`tasks installer-sandbox` проверяет ровно это на чистой Windows, а с этой страницы ещё и запись в «Программах и
компонентах», которую называют манифесты.

## Слова, на которые срабатывает проверка

Конвейер ищет в описании чужие торговые марки, в том числе как буквы внутри слов: в «typeset» есть «ESET» — антивирус.
На #475293 из-за этого pull request ушёл на ручную проверку правил (`Policy-Test-1.2`, «Targeted Brand»), пока через
двенадцать дней (21 ноября 2026 года) модератор не назвал это ложным срабатыванием и не снял проверку. Теперь в
описании «rendered as pictures»; новое слово в описании перед выпуском стоит проверить на такую марку.

## Что проверено, что нет

- `winget validate` (winget 1.29) манифесты принимает.
- `tasks installer-sandbox`: тихая установка, запись в «Программах и компонентах» (имя, издатель, версия), установка
  поверх, тихое удаление.
- Здесь не проверено: сам `winget install --manifest`. Ему нужна настройка winget `LocalManifestFiles` — настройка
  администратора этого компьютера, а на чистой Windows в Sandbox winget нет вовсе ([ci.md](../ci.md)). Эту установку
  делает конвейер Microsoft на pull request'е.

## Новая версия

После выпуска: `.\tasks.ps1 winget <версия>`, затем pull request в microsoft/winget-pkgs с новой папкой (из форка
`loglux/winget-pkgs`). В `release.yml` пока не встроено; каждый pull request проверяют, версию обычно за несколько
дней.
