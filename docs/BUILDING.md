# Building and publishing

## Automatic (GitHub Actions)

`.github/workflows/build.yml` runs on every push to `main` or
`claude/beautiful-ramanujan-y0wvpv`, and on demand (Actions → Build & deploy →
Run workflow):

1. Downloads Godot 4.3 and its export templates (cached between runs).
2. Runs the test suite. A failing test stops the build.
3. Exports the **Web** build and deploys it to GitHub Pages:
   `https://beggin-r-coder.github.io/tetris-but-better/`
4. Exports a signed **Android APK**. It is uploaded as a workflow artifact and
   attached to the **`test-build`** pre-release (replaced on every run).

### One-time setup (repository owner)

1. **Point Pages at the game.** Settings → Pages → *Build and deployment*.
   Use either option:
   - Source **Deploy from a branch** → Branch **`gh-pages`**, folder
     **`/ (root)`**. The workflow pushes the web build to that branch.
   - Source **GitHub Actions**.

   If Pages points at the code branch instead, GitHub renders the README as a
   documentation site, not the game.
2. **Optional, recommended: a stable signing key.** Without one, each CI run
   signs with a new throwaway key. Android then refuses to install a new build
   over the old one, so you have to uninstall first. To fix that, create a key
   once:

   ```bash
   keytool -genkeypair -keystore gravityshift.keystore -alias gravityshift -keyalg RSA -keysize 2048 -validity 10000
   ```

   ```bash
   base64 -w0 gravityshift.keystore
   ```

   Then add three repository secrets (Settings → Secrets and variables →
   Actions):
   - `ANDROID_KEYSTORE_BASE64`: the base64 output
   - `ANDROID_KEYSTORE_ALIAS`: `gravityshift`
   - `ANDROID_KEYSTORE_PASSWORD`: the password you chose

   Keep the keystore file somewhere safe and **never commit it**. For a Play
   Store release, use Play App Signing with a separate upload key.

## Manual (local)

Requirements:
- Godot 4.3 with export templates installed
- For Android: a JDK 17+ and an Android SDK with `build-tools`. Only
  `apksigner` and `zipalign` are used, because the export uses the prebuilt
  template, not Gradle.

### Web

```bash
godot --headless --path . --export-release "Web" build/web/index.html
```

```bash
python3 -m http.server 8000 --directory build/web
```

Open http://localhost:8000. The build is **single-threaded**, so it needs no
special COOP/COEP headers and runs on any static host.

### Android

Set the SDK, JDK and debug keystore paths in the editor settings
(Editor → Editor Settings → Export → Android). Then:

```bash
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH=/path/to/gravityshift.keystore
```

```bash
export GODOT_ANDROID_KEYSTORE_RELEASE_USER=gravityshift
```

```bash
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=yourpassword
```

```bash
godot --headless --path . --export-release "Android" build/android/gravity-shift.apk
```

Install on a connected phone with USB debugging enabled:

```bash
adb install -r build/android/gravity-shift.apk
```

## Export settings (export_presets.cfg)

| | Android | Web |
|---|---|---|
| Output | `build/android/gravity-shift.apk` | `build/web/index.html` |
| Package / variant | `com.dashpanda.gravityshift`, v0.1.0 (code 1) | no threads, no GDExtension |
| Architectures | arm64-v8a, armeabi-v7a | wasm32 |
| Notable | Portrait, immersive, VIBRATE permission, adaptive icon | Canvas fills the window. Switches between portrait and landscape layouts with the window shape |

`tests/`, `tools/` and `docs/` are excluded from both exports. Launcher icons
are generated from `assets/icons/icon.svg` by `tools/make_icons.gd`.

## Platform notes

- **Landscape layout (web and desktop):** `SceneManager` watches the window
  shape. A wide window (more than 5% wider than tall) switches the base
  resolution to 1280×720 and the scenes rearrange:
  - Gameplay puts the board in the middle at full height, with score, hold and
    mode on the left and next pieces and the gravity meter on the right.
  - Non-touch screens show a keyboard legend instead of the touch pad.
  - The home screen splits into two columns. Sub-screens and settings use a
    centred column. Overlays shrink to fit.
  - Resizing switches layouts live, mid-game.
  - The Android build is portrait-locked and always uses the portrait layout.

- **Android back button:** pauses or resumes in game, returns to the menu from
  the results screen, goes from a menu screen to home, and exits from home.
  Godot's default quit-on-back is turned off.
- **Web:** audio starts after the first click or keypress (browser autoplay
  rules). Saves go to the browser's IndexedDB, so clearing site data resets
  progress. Audio bus effects (the pause muffle) may not apply in Godot's web
  sample-playback mode.
