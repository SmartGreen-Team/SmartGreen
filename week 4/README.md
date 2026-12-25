# Week 4 — Login, Dashboard, Control (M1–M3)

> **Проект:** SmartGreen — Умная теплица (APEC PetroTechnic)  
> **Презентация защиты (10 слайдов, 16:9):** [SmartGreen_Week4_Presentation.pdf](SmartGreen_Week4_Presentation.pdf)  
> **Живое приложение (Web / iPhone PWA):** [https://smartgreen-team.github.io/SmartGreen/](https://smartgreen-team.github.io/SmartGreen/)  
> **Репозиторий:** [SmartGreen-Team/SmartGreen](https://github.com/SmartGreen-Team/SmartGreen)

---

## Что реализовано на 4-й неделе (M1–M3)

| # | Критерий | Макс. балл | Что сделано |
|---|---|:---:|---|
| **4.1** | **M1 Login** | **20** | Реализован `AuthService` (`lib/services/auth_service.dart`): вход, выход (`Sign Out`), явная красная ошибка при неверном пароле (*«Wrong key!»*), регистрация нового аккаунта и **строгая изоляция по `ownerId`** — второй аккаунт (`dana.serik@dacha.kz`) физически не видит теплицу Алекса (`smartgreen_1`). |
| **4.2** | **M2 Dashboard** | **25** | Экран `HomeScreen` показывает 5 живых параметров из Firestore (температура, влажность воздуха, влажность почвы, освещённость, запас воды), точное время последнего обновления (`Updated HH:mm:ss`) и статус-баннер. Значения обновляются сами в реальном времени через `.snapshots()` без перезагрузки. |
| **4.3** | **M3 Control** | **25** | Экран `ControlScreen` управляет 3 устройствами (`Irrigation Pump`, `Roof Ventilation`, `Grow Lights`), режимами `Manual / Automatic` и кнопкой `Water now · 10 L`. Изменения записываются в Firestore (`devices/{id}` и журнал `events/`) быстрее 1 секунды с визуальным подтверждением (`ON/OFF`, `Saved to DB`, `SnackBar`). |
| **4.4** | **Match with Figma** | **10** | Полностью применена официальная палитра Style Guide из Week 2 (`#1E4330`, `#2FA555`, `#FFE05A`, `#8DC63F`, `#EEF5EE`): тёмно-зелёная карточка температуры с жёлтыми цифрами, экран ошибки `Wrong key!`, прогресс-бар бака воды, карточка `Let nature meet smart.`. |
| **4.5** | **Answers to questions** | **10** | Подготовлены простые и чёткие ответы на контрольные вопросы защиты. |
| **4.6** | **Deadline & teamwork** | **10** | Работа сдана в срок, модули распределены между участницами команды. |

---

## Тестовые аккаунты для проверки M1 (Изоляция пользователей)

| Аккаунт | Email | Что видит после входа |
|---|---|---|
| **Владелец теплицы (Account 1)** | `alex.morgan@dacha.kz` | Видит свою теплицу `smartgreen_1` (*Atyrau Dacha Greenhouse*), живые датчики и управление 3 устройствами. |
| **Второй пользователь (Account 2)** | `dana.serik@dacha.kz` | Запрос `greenhouses.where('ownerId', isEqualTo: 'dana_serik')` возвращает `0` документов ➔ открывается экран `NoGreenhouseScreen`. Теплица Алекса полностью скрыта! |

*(Пароли не хранятся в открытом виде в коде и репозитории — проверяются через Firebase Authentication и хеш в `AuthService`.)*

---

## Ответы на контрольные вопросы Week 4

1. **Как приложение узнаёт, что значение изменилось в базе данных?**  
   В файле `lib/services/greenhouse_service.dart` мы подписаны на документ `readings/current` через метод `.snapshots()`. Firestore держит постоянное соединение (WebSocket) и сам присылает обновления в поток, а `StreamBuilder` на экране `HomeScreen` сразу перерисовывает цифры без перезапуска приложения.

2. **Что произойдёт, если два пользователя нажмут одну и ту же кнопку одновременно?**  
   В Cloud Firestore действует принцип **last-write-wins** (последняя запись побеждает), и оба устройства подписаны на поток `devices/{deviceId}.snapshots()`. Поэтому финальное состояние из базы за долю секунды синхронизируется на оба телефона, а оба нажатия сохранятся в коллекцию `events` с указанием `userId` и времени `createdAt`.

3. **Где проверяется логин и пароль?**  
   Логин и пароль проверяются в отдельном сервисе слоя данных — `lib/services/auth_service.dart` (метод `signIn()`). Там поддерживается Firebase Authentication и проверка хеша пароля по коллекции `users/` в Firestore, после чего `GreenhouseService.bindUser()` загружает только ту теплицу, у которой `ownerId` совпадает с ID вошедшего пользователя.

---

## Вклад команды по модулям Week 4

- **Райхан (M1 Authentication):** проверена работа Firebase Authentication (Email/Password) для аккаунтов `alex.morgan@dacha.kz` и `dana.serik@dacha.kz`, ошибка входа при неверном пароле (*Wrong key!*) и изоляция второго пользователя по `ownerId`.
- **Асылай (M2 Dashboard & M3 Control):** проверено живое обновление 5 датчиков на экране `HomeScreen` через поток `readings/current.snapshots()` и переключение всех 3 устройств на `ControlScreen` с сохранением в `devices/` и `events/` за `< 1` сек.
- **Диана (UI/UX & Figma Match):** проверено соответствие всех экранов Style Guide из Week 2, обновлены презентация и документация.
- **Молдир (Repo & Architecture):** настроена организация `SmartGreen-Team`, проверена работа Firestore и подготовка к автоматике (Week 5).
