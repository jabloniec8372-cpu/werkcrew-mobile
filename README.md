# WERKcrew Mobile — field app

A mobile-first Flutter field interface using Material 3. Assignments, calendars,
user switching, non-sick exceptions, and directives remain deterministic local
demo data. One deliberately narrow atom is real: Anna Fischer's **Sick Today**
action can write `UNAVAILABLE_TODAY_REPORTED` to the canonical durable M2 API.

## Architecture

- `lib/domain/` contains the UI-facing field models.
- `lib/data/field_repository.dart` is the data-source boundary.
- `lib/data/demo_field_repository.dart` is the in-memory demo implementation.
- `lib/data/m2_unavailable_today_client.dart` is the narrow canonical M2 adapter.
- `tool/prepare_demo_fixture.py` prepares the dedicated durable fixture.
- `lib/state/` coordinates repository operations and presentation state.
- `lib/presentation/` contains the focused screens and shared widgets.

A future full data source should implement `FieldRepository` outside the UI. This
slice defines only the existing unavailable-today contract. It does not invent
authentication, reads, polling, planning rules, or other backend decisions. The
required worker header is the backend's controlled identity placeholder and is
not represented as production authentication.

Most interaction state is in memory and resets when the app restarts. The demo
user switch is explicitly labeled as a preview convenience. A backend-connected
Sick Today success is shown only after an exact `APPLIED` response or valid
idempotent replay. Photo upload is a labeled placeholder only.

## Included demo behavior

- My Calendar day and week views for Anna Fischer, Stefan Müller, and Peter Berger.
- Company Calendar access for the owner demo user, Stefan Müller.
- Worker-reported early leave with a future same-day availability projection.
- Owner-originated Be at Base, Release After Current Job, and Call Customer directives.
- Delivery acknowledgement semantics and visible event/source attribution.

Calendar entries are display state, not a scheduling engine. Release and early
leave actions only apply the explicit human-originated fact; they do not create
replacement workers, routes, plans, or inferred future availability.

## Prepare the fixed Anna fixture

The canonical fixture is deliberately fixed to business date `2026-09-14`,
worker `anna-fischer`, and PlanDay `demo-anna-2026-09-14`. Set `WERKCREW_AI_ROOT` to the backend checkout if it is not at `../werkcrew`. It uses a
dedicated ignored database inside this workspace and normal M2 repository APIs.
Stop the backend before resetting it.

```powershell
python .\tool\prepare_demo_fixture.py --reset
```

Start the [werkcrew](https://github.com/jabloniec8372-cpu/werkcrew) backend (cloned next to this repo) against that exact database in a separate terminal:

```powershell
$env:PYTHONPATH = "..\werkcrew\src"
$env:WERKCREW_DB_PATH = "$PWD\.demo-db\werkcrew-demo.db"
python -m uvicorn werkcrew_ai.api.app:app --port 8010
```

## Run Flutter Web locally

The current backend has no CORS middleware. For this local demo setup,
Flutter launches a disposable Chrome debug profile with web security disabled.
Use that browser only for this localhost demo and close it afterward. No backend
CORS policy is changed.

```powershell
flutter run -d chrome --dart-define=WERKCREW_BACKEND_BASE_URL=http://127.0.0.1:8010 --web-browser-flag=--disable-web-security
```

After submitting Sick Today, inspect the canonical persisted result:

```powershell
python .\tool\prepare_demo_fixture.py --verify
```

## Verify

```shell
dart format .
flutter analyze
flutter test
```
