# GoalBooze

Party drinking game for football match nights. Every player is randomly assigned athletes from the starting lineups — goal, red card, substitution: time to drink.

---

## Rules

| Event | Rule |
|-------|------|
| Goal | 2 sips |
| Red card | 5 sips |
| Substitution | You take over the substituted-in player |
| Goalkeeper concedes | 1 sip |
| Assignment | Everyone gets 1 athlete per team per match |

---

## Tech stack

| Component | Technology |
|-----------|------------|
| Frontend | Flutter (Dart) — Android & web |
| State management | Riverpod |
| Routing | go_router |
| Backend | Go 1.26 + chi v5 |
| Database | SQLite (modernc.org/sqlite) |
| Fixtures & squads | [football-data.org](https://www.football-data.org), [OpenLigaDB](https://www.openligadb.de) (fixtures only) |
| Live lineups | Google Gemini (free tier) → Anthropic Claude fallback, both with web search |

---

## How lineups are resolved

Clubs publish their starting eleven only ~90 minutes before kickoff, and no free API delivers them earlier. GoalBooze resolves a lineup in this order:

1. **Permanent cache** — once fetched, a match lineup is stored and never re-fetched.
2. **AI provider chain** — **Gemini** (free tier, tried first to save tokens) then **Claude** as fallback, each using web search to find the official lineup. Configure either, both, or neither.
3. **Squad fallback** — a random eleven from the cached season squad.
4. **By hand** — type in the players. Needed for leagues without squad data (2. Bundesliga, DFB Pokal) until about an hour before kickoff.

The AI providers are only asked within one hour of kickoff. Before that no official lineup exists, and a guessed one would be cached permanently.

Set `LINEUP_MOCK=true` to serve deterministic lineups without any external API calls (useful for local development).

---

## Local development

### Prerequisites

- Go 1.26+
- Flutter 3.x

### Run the backend

```bash
cd backend
cp .env.example .env
# Optional: add API keys to .env (see below)
go run ./cmd/server
```

The backend runs on `http://localhost:8080`.

### Run the frontend

```bash
# In the browser (recommended)
flutter run -d chrome

# As a desktop app (Linux/macOS/Windows)
flutter run -d linux
```

In the browser the frontend connects to `http://localhost:8080`; for other backends use `flutter run --dart-define=API_BASE_URL=https://your-domain.com`. The mobile and desktop apps start without a server, see [Playing without a server](#playing-without-a-server).

> On WSL2, `flutter run -d chrome` may render a blank page (the in-WSL browser has no WebGL). Use `flutter run -d web-server --web-port=5000` and open the URL in your Windows browser instead.

### Project structure

```
├── backend/
│   ├── cmd/server/       # Entry point
│   ├── config/           # Configuration & league definitions
│   ├── internal/
│   │   ├── client/       # football-data.org and OpenLigaDB clients
│   │   ├── handler/      # HTTP handlers
│   │   ├── model/        # Data models
│   │   ├── repository/   # SQLite persistence
│   │   └── service/      # Business logic + AI lineup providers
│   └── .env.example
├── lib/
│   ├── model/            # Dart models
│   ├── provider/         # Riverpod providers
│   ├── router/           # App navigation
│   ├── screen/           # Screens
│   ├── service/          # API service
│   ├── util/             # Formatting, error messages, share text
│   └── widget/           # Reusable widgets
├── android/              # Android app
└── assets/
```

---

## Configuration

All backend configuration is via environment variables (see [`backend/.env.example`](backend/.env.example)).

### football-data.org (recommended)

Register a free key at [football-data.org/client/register](https://www.football-data.org/client/register).
Without a key, the app serves a few built-in test fixtures.

```env
FOOTBALL_DATA_API_KEY=your-key
```

### Gemini (recommended — tried first)

Enables AI-powered live lineups via Google Gemini's free tier with built-in Google Search grounding. Tried before Claude to save tokens. Get a key at [aistudio.google.com](https://aistudio.google.com).

```env
GEMINI_API_KEY=...
GEMINI_MODEL=gemini-2.5-flash-lite   # default
```

The default is deliberate: `gemini-2.5-flash` was shut down on 2026-12-01, and the newer Flash models do not include Google Search in the free tier.

### Anthropic / Claude (optional fallback)

Used only if Gemini is unconfigured or fails. Claude searches for the official lineup ~90 minutes before kickoff and returns it structured; the result is cached permanently. The cost is mostly web search ($10 per 1000 searches, at most 3 per lineup).

```env
ANTHROPIC_API_KEY=sk-ant-...
ANTHROPIC_MODEL=claude-haiku-5-5   # default
```

### Other

```env
LINEUP_MOCK=true                # serve mock lineups, no external API calls
CORS_ALLOWED_ORIGINS=https://your-domain.com   # empty = *
PORT=8080
```

---

## Supported leagues

| League | Code | Source | Squads |
|--------|------|--------|--------|
| 1. Bundesliga | BL1 | football-data.org | yes |
| 2. Bundesliga | BL2 | OpenLigaDB | no |
| Champions League | CL | football-data.org | yes |
| DFB Pokal | DFB | OpenLigaDB | no |

Add more leagues in `backend/config/config.go`.

---

## Game modes

- **From the schedule** — pick upcoming matches from a league; lineups are resolved via the provider chain above.
- **Manual** — create a match yourself: enter both team names and at least one player per team. No external data needed; everyone still gets one home and one away athlete assigned.

---

## Playing without a server

The mobile and desktop apps run on the device alone until you connect a server under the gear icon.

| | Without a server (default) | With a server |
|---|---|---|
| Draw and history | On the device | On the server, shared with everyone using it |
| Fixtures | Directly from OpenLigaDB; the last loaded ones also work offline | Via the server |
| Athletes | Typed in; remembered per team and suggested next time | Squads and AI lineups |
| Manual matches | Fully offline | Via the server |

The two histories stay separate. The local one is deleted together with the app. The web version always uses a server.

---

## Android app

Needs the Android SDK and a JDK 17 or newer (Android Studio ships one; if `java` is not on your `PATH`, set `JAVA_HOME` to its `jbr` folder).

```bash
flutter build apk --release --dart-define=API_BASE_URL=https://your-domain.com
```

The APK ends up in `build/app/outputs/flutter-apk/app-release.apk`. `API_BASE_URL` is only the preset in the optional server form, where the address and the login for HTTP Basic Auth are entered. Release builds accept HTTPS only. No password is built into the APK.

**Local backend in the emulator:** run a debug build and enter `http://10.0.2.2:8080` as the address.

**Signing:** release builds are signed with the key from `android/key.properties` (not in git):

```properties
storeFile=/absolute/path/to/release.jks
storePassword=...
keyAlias=goalbooze
keyPassword=...
```

Without that file the local debug key is used. Android only installs updates signed with the same key, so back up the keystore and its password. Raise `version` in `pubspec.yaml` for every release.

---

## Deployment (Docker)

```bash
cd backend
docker build -t goalbooze-backend .
docker run -p 8080:8080 \
  -e FOOTBALL_DATA_API_KEY=... \
  -e GEMINI_API_KEY=... \
  -e CORS_ALLOWED_ORIGINS=https://your-domain.com \
  -v $(pwd)/data:/data \
  goalbooze-backend
```

Flutter web build for production:

```bash
flutter build web --dart-define=API_BASE_URL=https://your-domain.com
```

---

## Background

The idea was born watching the Saturday Bundesliga conference — who gets which player, and when do you have to drink? The tedious manual prep (looking up lineups, generating random numbers, keeping track) was the motivation for this app.

---

## License

[MIT](LICENSE)
