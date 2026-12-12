# Plant Care

Кросплатформний застосунок-помічник для догляду за кімнатними рослинами (Flutter).
Каталог рослин із фото, інструкції з догляду та журнал виконаних процедур.

## Лабораторна робота №3
Базова структура застосунку та основні екрани за дизайном ЛР2 (без бізнес-логіки):
вхід, реєстрація, відновлення пароля, головна сторінка, профіль зі зміною пароля.

```
lib/
├── app/            маршрути
├── core/
│   ├── data/       hardcoded-дані
│   ├── theme/      кольори та тема Material 3
│   └── widgets/    перевикористовувані віджети
└── features/       auth, home, profile, shell
```

```bash
flutter pub get
flutter run
```

## Лабораторна робота №7: середовища та CI/CD

Дві конфігурації Android (Flutter Flavors, `android/app/build.gradle.kts`):

| flavor | applicationId | назва | версія | особливості |
|---|---|---|---|---|
| `dev` | `com.example.plant_care.dev` | Plant Care Dev | `1.0.0-dev` | іконка й стрічка DEV, логування BLoC, Crashlytics вимкнено |
| `prod` | `com.example.plant_care` | Plant Care | `1.0.0` | Crashlytics увімкнено |

Параметри коду вибираються за `appFlavor` у `lib/core/config/app_config.dart`.

```bash
flutter run --flavor dev
flutter run --flavor prod
flutter build apk --flavor prod --release
```

CI/CD: `.github/workflows/android.yml` (GitHub Actions). На push у `main` виконуються
`flutter analyze` і `flutter test`, збирається APK з flavor `dev`, зберігається як артефакт
і доставляється групі `testers` через Firebase App Distribution.
Секрети: `FIREBASE_SERVICE_ACCOUNT`, `ANDROID_DEBUG_KEYSTORE` (необов'язковий).
