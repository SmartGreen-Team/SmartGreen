# Week 5 — Automation, Alerts, History, Settings & No Internet (M4–M8)

> **Проект:** SmartGreen — Умная теплица (APEC PetroTechnic)  
> **Презентация защиты (10 слайдов, 16:9):** [SmartGreen_Week5_Presentation.pdf](SmartGreen_Week5_Presentation.pdf)  
> **Живое приложение:** [https://smartgreen-team.github.io/SmartGreen/](https://smartgreen-team.github.io/SmartGreen/)

---

## Что реализовано на 5-й неделе (M4–M8, 100 баллов)

| # | Критерий | Макс. балл | Что сделано |
|---|---|:---:|---|
| **5.1** | **M4 Modes** | **20** | В `GreenhouseService._evaluateAutomationRules()` работает движок автоматических правил: в режиме `Automatic` падение почвы ниже порога (`minSoilMoisture`) само включает `irrigation`, перегрев выше `maxTemp` открывает `ventilation`, а падение света ниже `minLight` включает `lighting` (с гистерезисом обратного выключения). |
| **5.2** | **M5 Alerts** | **15** | Движок `_evaluateLiveAlerts()` отслеживает выход любого параметра за норму, сохраняет алерт в Firestore `alerts/` и показывает **глобальный баннер поверх любого экрана** — нажатие сразу открывает `AlertDetailScreen` с кнопкой быстрого действия. |
| **5.3** | **M6 History** | **20** | В `HistoryScreen` отрисованы **2 полноценных графика** (`Air Temperature` и `Soil Moisture`) с читаемыми осями, единицами измерения, пунктирной линией порога, подсветкой выброса **45.2 °C / 22%** и переключателем периода **`Day / Week`**. |
| **5.4** | **M7 Settings** | **10** | В `SettingsScreen` задаются пороги (температура, почва, влажность, свет), расписание полива и единицы (`°C/°F`, `L/gal`). Некорректные значения (например **`-50%`**) **отклоняются с дружелюбной ошибкой** (*«That would freeze the tomatoes!»*), а валидные сразу применяются к автоматике M4 без перезапуска. |
| **5.5** | **M8 No internet** | **15** | Создан `ConnectivityService` (`lib/services/connectivity_service.dart`): каждые 4 секунды проверяет связь с Firestore. При потере интернета приложение **не падает**, показывает жёлтый баннер `No connection to greenhouse`, меняет статус на `OFFLINE (CACHED)` и **само восстанавливается**, когда интернет возвращается. |
| **5.6** | **Answers to questions** | **10** | Подготовлены простые ответы на вопросы защиты. |
| **5.7** | **Deadline & teamwork** | **10** | Сдано в срок, вклад распределён между всеми 4 участницами. |

---

## Ответы на контрольные вопросы Week 5

1. **Где в коде проверяется автоматическое правило?**  
   В файле **`lib/services/greenhouse_service.dart`** в методе **`_evaluateAutomationRules()`**. Он вызывается автоматически каждый раз, когда меняется `readings/current`, `settings/main` или режим `Manual / Automatic`.

2. **Что произойдёт, если пользователь введёт порог `-50%`?**  
   В **`lib/screens/settings_screen.dart`** (метод `_validateAndSave()`) стоит строгая проверка диапазонов: влажность `0–100%`, температура `5–50 °C`. Значение `-50%` отклоняется, появляется понятная красная карточка ошибки (*«That would freeze the tomatoes!»*), а прежние безопасные настройки остаются нетронутыми.

3. **Как приложение понимает, что интернет вернулся?**  
   Сервис **`lib/services/connectivity_service.dart`** каждые 4 секунды делает лёгкую проверку доступности Firestore (`checkNow()`). Когда сеть восстанавливается, поток `onStatusChanged` выдаёт `true`, баннер «No connection» сам исчезает, показывается зелёное уведомление *«Connection restored!»*, и Firestore `.snapshots()` автоматически возобновляет живую синхронизацию.
