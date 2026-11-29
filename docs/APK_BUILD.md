# Android APK build

Build a release APK with the Azure API endpoint supplied at build time:

```powershell
cd mobile
flutter build apk --release --dart-define=API_BASE_URL=https://<your-azure-app-url>
```

Do not put the API endpoint or any credentials in source files or `.env` files.
