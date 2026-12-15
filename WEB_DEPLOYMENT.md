# Browser build and GitHub Pages

Target: <https://kanphob.github.io/last-train-of-memories/>. Publishing source: `main`, GitHub Actions workflow `.github/workflows/pages.yml`. GitHub repository Settings → Pages must use **GitHub Actions** as its source. The workflow builds and uploads the actual Godot export; a successful `deploy` job supplies the live URL.

## Scope

The browser runs the real third-person courtyard, interaction/dialogue, Scene 03 opening and connection-scoped pearl inventory through the same host gameplay rules as Windows. `TownSession.start_solo()` uses OfflineMultiplayerPeer, creates peer 1 and opens no UDP socket. Web menus offer solo courtyard/story and the new character's portrait conversation preview. Main gameplay still uses the existing male/female VRMs. The independent 3D custom student remains an editor art-review asset rather than being silently assigned to the story.

Browsers cannot use ENet/UDP. Online host/join remains available in the native Windows build. Browser co-op would require a separate WebSocket/WebRTC transport and a deployed multiplayer server/signaling service; GitHub Pages itself is static hosting. No such server is deployed here.

Web overrides use Compatibility/WebGL 2, GodotPhysics3D and single-thread templates. Windows retains Forward+ / Jolt / ENet. Bloom and other Forward+ effects are reduced or unavailable on WebGL. Noto Sans Thai is bundled under OFL. Click the game canvas to capture the mouse; Esc releases it. Use a desktop browser with a keyboard/mouse and WebGL 2. Touch UI is not implemented. Items/story completion still reset when the session/tab is closed; persistence is not added by hosting the game.

The VRM importer saves losslessly compressed scenes: cached male/female scenes drop from about 95/76 MiB to 11/10 MiB without reducing model/texture quality. Fresh clones use importer format 3. Older local import caches may need a forced reimport. The Compatibility-only lighting component prevents overexposure; it does not change the Forward+ art setup. Current main-game export is about 36.2 MiB PCK plus 30.5 MiB WASM before HTTP compression.

## Rebuild locally

Install Godot **4.8 stable** and Python **3.11+**, then from the repository root:

```powershell
git lfs install
git lfs pull
python tools/setup_web_export.py
godot --headless --editor --path . --import
godot --headless --path . --script tests/solo_tests.gd
New-Item -ItemType Directory -Path build/web -Force
godot --headless --path . --export-release Web build/web/index.html
python tools/verify_web_build.py
python -m http.server 8765 --bind 127.0.0.1 --directory build/web
```

Open <http://127.0.0.1:8765/>. Opening index.html as `file://` is unsupported. The bootstrap script downloads official export templates (about 1.3 GB once), validates the release SHA256 and extracts only web templates. `--engine` also installs the official Linux editor for CI. Build artifacts, tools, rollback files and local source archives are ignored by Git.

The build uses relative asset URLs so the project subpath works on Pages. Thread support/PWA isolation are disabled, so no custom COOP/COEP headers are required. Keep generated file names together and unchanged. The verification script checks HTML/WASM/PCK signatures, required files and a payload-size budget before upload.

See `THIRD_PARTY_ASSETS.md` for the owner's redistribution confirmation and source credits. No repository visibility or paid plan is changed by the build workflow.
