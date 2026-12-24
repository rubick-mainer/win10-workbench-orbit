# Win10 Workbench · Orbit

Отдельная версия [Win10 Workbench v0.2.1](https://github.com/rubick-mainer/win10-workbench/tree/v0.2.1). Установщик использует только **Rainmeter**, **Seelen UI** и шесть ресурсов автора [@ickyaidy](https://seelen.io/profile/ickyaidy). Существующие скины Rainmeter сохраняются.

## Установка

Скачайте `Install-Orbit.ps1` из [релиза](https://github.com/rubick-mainer/win10-workbench-orbit/releases/latest). Сохраните изменения в Seelen UI. В папке загрузки откройте обычный 64-разрядный Windows PowerShell и выполните команду.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Install-Orbit.ps1
```

Команда действует в пределах одного процесса PowerShell. Если обе программы уже стоят, WinGet не нужен. При первой установке подтвердите запросы установщика и завершите начальную настройку Seelen UI. Если приложение запросит вход, войдите в нём. При необходимости повторите команду. Если WinGet отсутствует, можно заранее установить [Seelen UI](https://seelen.io/download) и [Rainmeter](https://www.rainmeter.net/) вручную.

Скрипт передаёт идентификаторы в официальный обработчик Seelen, ждёт появления файлов, активирует ресурсы через `slu resource load` и проверяет настройки. Закройте информационные окна об установке. Разрешения для виджетов подтверждаются в самом приложении. После установки откройте Orbit Menu через его кнопку в доке.

## Состав

| Ресурс | Назначение |
| --- | --- |
| [Orbit Folders](https://seelen.io/resources/yk4uoEd-RX6orNNHoGzw5g/orbit-folder) | Папки на рабочем столе |
| [Orbit Switcher](https://seelen.io/resources/AP_oCLQ-TbyPuigdQ2YCrA/orbit-switcher) | Тема переключателя окон Alt+Tab |
| [Orbit Pulse](https://seelen.io/resources/ev1UKSwlSZSp0Gq1iKHE_A/orbit-pulse) | Мониторинг системы |
| [Orbit Menu](https://seelen.io/resources/nH1xf8YxQQ2RKNl_5Ci3ww/orbit-menu) | Меню приложений |
| [Orbit Halo](https://seelen.io/resources/q4xJl4h1RVevsHc3GsQH4w/orbit-halo) | Подсветка активного окна |
| [Orbit Widgets](https://seelen.io/resources/VZlw2zM6QKqvKpYE426VQA/orbit-widgets) | Карточки рабочего стола |

Ресурсы загружаются из каталога Seelen на момент установки. Отдельная Orbit Theme в список не входит. В этой версии нет установки ExplorerBlurMica, Terminal, 7-Zip, скинов Aurora, переноса закреплений и правок реестра Windows. Ранее установленные программы и личные настройки сохраняются.

## Если раньше стояла Aurora

Перед загрузкой скрипт копирует существующие настройки, раскладку дока и верхнюю панель в отдельную папку `%LOCALAPPDATA%\Win10Workbench-Orbit\before-orbit-…`. Если активна Aurora Glass, он отключает её, чтобы кнопка Orbit Menu не скрывалась фильтром дока. Если отключён встроенный переключатель окон Seelen, он включается для Orbit Switcher. Для этих изменений Seelen перезапускается штатно. При ошибке перезапуска скрипт пытается вернуть настройки. Старые файлы Aurora сохраняются.

## Проверка

Для просмотра плана добавьте к команде `-Mode Preview`. Для проверки шести файлов и их активации в настройках используйте `-Mode Status`. При частичной установке повторите обычную команду. Уже загруженные файлы используются повторно. Для удаления или отключения отдельных ресурсов откройте `slu settings`.

Скрипт рассчитан на [Seelen UI 2.9.0](https://github.com/eythaann/Seelen-UI/releases/tag/v2.9.0). Установленные приложения автоматически не обновляются. При несовместимости обновите Seelen UI. Тест `Test-Orbit.ps1` запускается из исходников и имитирует работу приложений во временном каталоге. Реальный запуск на Windows пока не проверен.
