# HealthBridge BD: handoff (23 December 2026)

BUBT capstone prototype. Backend `v15`, the web app and the Android APK were built from the same code.

## Live addresses

| What | Address |
|---|---|
| API | https://hb-api-app.jollyhill-1f1908e1.koreacentral.azurecontainerapps.io |
| Health check | https://hb-api-app.jollyhill-1f1908e1.koreacentral.azurecontainerapps.io/health |
| API docs | https://hb-api-app.jollyhill-1f1908e1.koreacentral.azurecontainerapps.io/docs |
| Web app | Not hosted yet. Add the address here after the step below. |

Azure: app `hb-api-app`, resource group `hb-88d81c20`, image `hbacr88d81c20.azurecr.io/healthbridge-api:v15`.

## Build files

| File | Path |
|---|---|
| Web app | `mobile/build/web` (upload the whole folder) |
| Android APK | `mobile/build/app/outputs/flutter-apk/app-release.apk` (78.0 MB, built 23 December 2026 at 01:24, SHA-256 `dc2a56da8341…fb15cd`) |

The APK is signed with the debug key. That is fine for installing it by hand, but not for the Play Store.

## Checks

| Check | Result |
|---|---|
| `pytest` (in `backend`) | 285 passed |
| `flutter analyze` (in `mobile`) | No issues found |
| `flutter test` (in `mobile`) | 112 passed |
| Upgrade from `v13` to `v14` | Rehearsed on a throwaway PostGIS database, then run on the live one |
| Web app in Chrome | Patient, doctor, pharmacy and admin pages opened against a local `v14` in Bengali and English, light and dark. A new doctor signed up, was approved by an admin and then appeared first in the patient list |
| Admin and pharmacy pages of `v15` | Approve, reject with a reason, change password and stock `+` / `-` worked in Chrome against a local `v15` |
| Web app against the live `v15` | Map, road route, pharmacy stock and medicine search worked |

Not tested: the new APK running. It builds and passes the signature check, but the emulator crashes on the
build PC, so the app has not been opened. Open it on a real phone before the viva. Also not tested: signing in to the live server with this build, the admin pages with real data, the camera scanner in a browser, and AI replies from Gemini.

## Put the web app online

Run one of these from the repository root, `F:\SDP_4`. Each asks you to sign in the first time.

**Netlify**

```powershell
npx netlify-cli deploy --prod --no-build --dir mobile/build/web
```

Without the command line: open https://app.netlify.com/drop and drag the `mobile/build/web` folder onto the page.

**Vercel**

```powershell
npx vercel deploy mobile/build/web --prod
```

**Cloudflare Pages**

```powershell
npx wrangler pages project create healthbridge-bd --production-branch main
npx wrangler pages deploy mobile/build/web --project-name healthbridge-bd --branch main
```

The API already accepts `*.netlify.app`, `*.vercel.app`, `*.pages.dev` and `localhost`. For your own domain, add it to `CORS_ORIGINS`. This replaces the whole value, so keep every address you still need:

```powershell
az containerapp update -n hb-api-app -g hb-88d81c20 --set-env-vars "CORS_ORIGINS=http://localhost:3000,https://your-domain.example"
```

**Backup without hosting** (the laptop still needs internet for the API and maps):

```powershell
python -m http.server 8080 -d mobile/build/web
```

Then open http://localhost:8080.

## On the day of the viva

1. **The server is set to stay awake** (one copy always running since 22 December 2026). Still open the health
   address before you start and check that it says `{"status":"ok"}`. This uses Azure credit, so switch it off after
   the viva. The server then sleeps when idle, and waking it takes 12 to 52 seconds:

   ```powershell
   az containerapp update -n hb-api-app -g hb-88d81c20 --min-replicas 0
   ```

2. **Sign in once in the browser you will present with**, and allow location when asked.
3. **The chat gives fixed safety text, not AI replies**, because `GEMINI_API_KEY` is not set on Azure. The app labels these replies "Fixed safety text".
4. Use a window at least 900 px wide to get the sidebar. Narrower windows show the phone layout.
5. Medicine alarms with the app closed work only in the Android app. In a browser they ring while the page is open.

## Build again

The APK build prints long Kotlin messages such as "this and base files have different roots". They only affect the build
cache. The build is good if it ends with `Built build\app\outputs\flutter-apk\app-release.apk`.

```powershell
cd F:\SDP_4\mobile
flutter build web --release --dart-define=API_BASE_URL=https://hb-api-app.jollyhill-1f1908e1.koreacentral.azurecontainerapps.io
flutter build apk --release --dart-define=API_BASE_URL=https://hb-api-app.jollyhill-1f1908e1.koreacentral.azurecontainerapps.io
```

Backend (Docker Desktop must be running; use a new version number each time):

```powershell
cd F:\SDP_4
az acr login -n hbacr88d81c20
docker build -t hbacr88d81c20.azurecr.io/healthbridge-api:v16 -f backend/Dockerfile .
docker push hbacr88d81c20.azurecr.io/healthbridge-api:v16
az containerapp update -n hb-api-app -g hb-88d81c20 --image hbacr88d81c20.azurecr.io/healthbridge-api:v16
```

The database upgrade runs by itself when the server starts.

## Go back to v14

`v14` uses the same database version, so this is enough. Saving pharmacy stock fails in `v14`; `v15` fixed it.

```powershell
az containerapp update -n hb-api-app -g hb-88d81c20 --image hbacr88d81c20.azurecr.io/healthbridge-api:v14
```

## Go back to v13

`v13` will not start on the upgraded database by itself, because it tries to run its own upgrade first. These
commands (PowerShell) start `v13` without that step. No data is lost; the new doctor fields stay in the database unused.

```powershell
$r = "hbacr88d81c20.azurecr.io/healthbridge-api"
"FROM ${r}:v13", 'CMD ["uvicorn","app.main:app","--host","0.0.0.0","--port","8000"]' | docker build -t "${r}:v13-rollback" -
az acr login -n hbacr88d81c20
docker push "${r}:v13-rollback"
az containerapp update -n hb-api-app -g hb-88d81c20 --image "${r}:v13-rollback"
```

Starting `v13` this way was tested on a throwaway database, not on Azure. Approved doctors would no longer appear in the
patient list.
