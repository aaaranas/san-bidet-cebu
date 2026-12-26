# SanBidet Cebu

Find a toilet with a bidet in Cebu. Anyone can browse the map. Signed-in users
add and rate bidets, and a moderator approves each new one before it goes live.
One Flutter codebase ships as a **web app** (Vercel) and an **Android APK**,
with Supabase behind it.

## Features

### Who can do what

| Who | Can |
| --- | --- |
| Anyone | Browse the map and list, search and filter, find the nearest, get directions, read reviews, save places on the device, share a link |
| Signed in | Add a bidet, fix and resend one that was sent back, rate and review, mark reviews helpful, confirm "It is here and works", report a problem |
| Moderator | Approve, edit or send back submissions, check review comments, handle reports, take listings down, export map data |

### Explore

- **Map and list** show the same results. Pins that overlap are grouped.
- **Search** by place, floor or type.
- **Filters:** open now, free, step-free, no purchase needed, rated 4+, and type
  (spray hose, bidet seat, tabo).
- **Sort** by nearest, top rated or newest.
- **Find the nearest bidet** skips places known to be closed. Directions open in
  Google Maps, on foot.
- **Layers** offers eight backgrounds: streets, detailed (OpenStreetMap),
  satellite, hybrid, topographic, terrain, light and dark. The choice is
  remembered on the device.
- **5-minute walking range**, also in Layers, shades the area around each bidet,
  so the gaps show where the map needs more.
- **Offline:** the last list loaded stays on the device for when there is no
  signal. The map background still needs a connection.

### Adding a bidet

Use the current location or place a pin, then give the type, who can use it, any
fee, opening hours, amenities and an optional photo. The form points out bidets
already listed nearby. If a moderator sends it back, the reason appears under
**You**, where it can be fixed and resent.

### Ratings and community

- A rating scores cleanliness, water pressure, ease of access and privacy, with an
  optional comment. Scores count at once; comments wait for a moderator.
- **Community** shows the latest reviews, the top contributors and bidets nobody
  has rated yet.

### Moderation

**Review** has four tabs: Queue, Reports, Comments and Live. Possible duplicates
are flagged in the queue. The export (GeoJSON, KML or CSV) holds every bidet with
its status, including those waiting or sent back.

### Accounts

Sign in with email and password or with Google. Passwords can be reset by email.

## Try it without a backend

```bash
flutter run -d chrome -t tool/demo.dart
```

This uses an in-memory backend with made-up bidets. Add `?role=member` or
`?role=admin` to the address to start signed in.

## Setup

### 1. Database

**Run the migrations before deploying a new version of the app**: the app reads
columns and calls functions they create. Paste each file from
`supabase/migrations/` into the Supabase SQL editor, in order. All can be run
again safely.

| File | Adds |
| --- | --- |
| `0000_base.sql` | The `bidets` table, only if it does not exist |
| `0001_ratings_and_policies.sql` | Profiles, ratings, photo bucket, row level security |
| `0002_timestamptz.sql` | Timezone-aware `created_at` |
| `0003_reports_access_and_moderation.sql` | Access details, rejection reasons, reports |
| `0004_gis_hours_and_trust.sql` | PostGIS, opening hours, amenities, confirmations, tighter write rules |
| `0005_google_usernames.sql` | Public names for Google sign-ups that do not reveal their email |
| `0006_reviews.sql` | Written reviews, helpful votes, top contributors |

An earlier `0003` stopped with *"column b.id must appear in the GROUP BY
clause"* and undid itself. If you ran that one, run the current `0003` again.

Then make yourself a moderator:

```sql
update public.profiles set role = 'admin'
where id = (select id from auth.users where email = 'you@example.com');
```

### 2. Sign-in

In Supabase under **Authentication → URL Configuration**, set the site URL to
the web app's address and add these to the redirect allow list. Without them,
password resets and Google sign-in do not come back to the right place.

```
https://<your-domain>/**
ph.sanbidet.cebu://app/**
```

**Google.** Until this is done the button tells people to use their email.

1. In [Google Cloud](https://console.cloud.google.com/auth/clients), set up the
   consent screen, then create an OAuth client of type **Web application**. The
   Android app uses this one too.
2. Give it the redirect URI `https://<project-ref>.supabase.co/auth/v1/callback`.
3. In Supabase under **Authentication → Sign In / Providers → Google**, switch it
   on and paste the client ID and secret. The secret belongs only there.

### 3. Configuration

All optional, passed with `--dart-define`. On Vercel set the first three as
environment variables; [`build.sh`](build.sh) forwards them.

| Name | Default |
| --- | --- |
| `SUPABASE_URL`, `SUPABASE_ANON_KEY` | The current project |
| `WEB_ORIGIN` | On web, the address it is served from. On Android, `https://san-bidet-cebu-admin.vercel.app`; set it if your web app lives elsewhere, or shared links go there |
| `STREET_TILES`, `STREET_ATTRIBUTION` | Esri World Street Map |

The map needs no access token. Check the tile provider's terms before heavy or
commercial use.

## GIS

- Points are stored as latitude and longitude. A PostGIS index over them backs
  `bidets_near()`, which warns contributors about likely duplicates.
- The database rejects points outside Cebu province (`bidets_in_cebu`), as does
  the form.
- **QGIS:** connect to the database and load the `bidets_gis` view, which has a
  proper point geometry. Or use the GeoJSON or KML export in Review.
- Map backgrounds are defined in `lib/features/map/map_style.dart`.

## Architecture

```
lib/
  main.dart, app.dart    Start-up, and the root widget that owns all state
  core/                  Theme, routes, config, dependency scope
  data/                  Models, and repository interfaces + Supabase versions
  domain/                Pure logic: distance, clustering, filtering, sorting
  state/                 Session, bidets (with offline copy), saved, location
  services/              Location, directions and sharing, GIS export
  features/              One folder per screen
  widgets/               Shared pieces, including the water and motion effects
shaders/                 The water effects
supabase/migrations/     Schema and security rules
supabase/tests/          Checks of those rules
tool/demo.dart           The app on a fake backend
tool/brand/              Icon master and font builder
```

Screens depend on the repository **interfaces**, resolved from `AppScope`
(`context.repo`, `context.auth`, `context.store`…). That is what lets the tests
and the demo run without Supabase. Who may do what is enforced in the database;
the app only hides what would be refused.

### Accessibility

Tests check WCAG AA text contrast in light and dark, that every control has a
label and a 48 px target, and that screens still lay out at double text size.
State is never shown by colour alone, reduced motion is respected, and the list
offers everything the map does.

## Brand

- **Colour:** black, white and grey. Colour appears only where it says something
  (`AppPalette` in `lib/core/theme.dart`): green for open, amber for closing soon or
  waiting, red for closed, errors and deleting, gold for stars, blue for water, the
  chosen pin and your own position.
- **Type:** Red Hat Display for headings and figures, Red Hat Text for reading. Both
  ship in `assets/fonts`, built by `tool/brand/build_font.py`, which adds the peso
  sign they lack.
- **Name:** always the `Wordmark` widget.
- **Icon:** `tool/brand/mark.svg` is the master: a bidet from the side, whose jet of
  water makes it a b. The Android vector icons repeat its paths, and the PNG and ICO
  files are rendered from it.
- **Water:** the app's signature look, drawn by `shaders/pool.frag` and
  `shaders/orb.frag` through `lib/widgets/water.dart`. Springs are in
  `lib/widgets/motion.dart`. Both stop under the system's "reduce motion" setting.

## Building

### Web

```bash
flutter build web --release
```

Vercel runs `build.sh` and serves `build/web`. `--wasm` is **not** available:
`geolocator_web` still imports `dart:html`.

### Android

Build per ABI, or every device downloads the native code for all of them:

```bash
flutter build apk --release --split-per-abi
```

An arm64 APK is about 21 MB.

Current stable Flutter needs Gradle 9.3.1 or newer, which the wrapper pins. Use
JDK 17 or newer.

**After changing dependencies, run `flutter clean`.** The generated
`web_plugin_registrant.dart` is cached and keeps importing removed plugins.

### Release signing

Release builds fall back to debug keys when `android/key.properties` is
missing, and Gradle prints a warning. Such an APK is **not** distributable —
and if you ship one, you can never upgrade those installs with a properly
signed build.

```bash
keytool -genkey -v -keystore upload-keystore.jks \
  -storetype JKS -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

Copy `android/key.properties.example` to `android/key.properties` and fill it
in. Both the keystore and `key.properties` are gitignored.

CI ([`.github/workflows/android-release.yml`](.github/workflows/android-release.yml))
builds signed APKs on a `v*` tag from the `KEYSTORE_BASE64`,
`KEYSTORE_PASSWORD`, `KEY_PASSWORD` and `KEY_ALIAS` secrets. It also needs
`SUPABASE_URL` and `SUPABASE_ANON_KEY`: left unset, they reach the app empty
instead of using the defaults, and it cannot connect.

### Deep links

`/bidet/<id>` is a real URL on web and an Android App Link. To make links open
the app instead of the browser:

1. Set your production domain in `android:host` (now
   `san-bidet-cebu-admin.vercel.app`) in
   [`android/app/src/main/AndroidManifest.xml`](android/app/src/main/AndroidManifest.xml).
2. Get your signing fingerprint:
   `keytool -list -v -keystore upload-keystore.jks -alias upload`
3. Set `ANDROID_CERT_SHA256` in Vercel; `build.sh` writes
   `/.well-known/assetlinks.json` from it.

## Testing

```bash
flutter analyze
flutter test
supabase/tests/run.sh   # needs a local PostgreSQL with PostGIS
```

`test/app_test.dart` drives the whole app over the fakes in `test/fakes.dart`.
The SQL tests apply every migration twice, then try to break the rules as a
guest, a contributor and a moderator.

## Permissions

`android/app/src/main/AndroidManifest.xml` declares `INTERNET`,
`ACCESS_NETWORK_STATE`, `ACCESS_FINE_LOCATION` and `ACCESS_COARSE_LOCATION`.
**Do not remove these.** Without them a release build has no network access, or
cannot find the nearest bidet or use the current location when adding one.
