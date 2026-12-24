# CLIC campus events app

The Flutter app reads public events from the Django API. Staff sign in with a
staff account; JWTs are stored using platform-secure storage. Students and
visitors can browse without signing in.

## Run locally

From this directory:

```powershell
flutter pub get
flutter analyze
flutter test
```

Start Django on the same machine using the instructions in
[`../README.md`](../README.md). Then run the app with an API base URL ending in
`/api/`:

```powershell
flutter run --dart-define=API_BASE_URL=http://127.0.0.1:8000/api/
```

For Flutter web, use the default CORS origin configured in the backend example:

```powershell
flutter run -d chrome --web-port=8765 --dart-define=API_BASE_URL=http://127.0.0.1:8000/api/
```

If your IDE assigns a different localhost port, add the local-only
`CORS_ALLOWED_ORIGIN_REGEXES` value from the backend README to `.env`, then
restart Django.

For an Android emulator, use the emulator's host bridge:

```powershell
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/
```

For a physical device, use the development machine's LAN address and bind
Django to `0.0.0.0`. Add the address to Django's `ALLOWED_HOSTS` and the app's
origin to `CORS_ALLOWED_ORIGINS`. iOS devices should use HTTPS; do not enable
global App Transport Security exceptions for production.

## API and deployment

Set `API_BASE_URL` at build/run time; it is not a secret. Use an HTTPS API URL
for release builds:

```powershell
flutter build appbundle --dart-define=API_BASE_URL=https://api.example.edu/api/
```

Registration URLs are opened externally by the app. The backend currently
stores poster and registration URLs; it does not upload media or record event
registrations.

The deployment host and production application identifier/signing configuration
have not yet been selected. Configure those before producing a store-ready
release.
