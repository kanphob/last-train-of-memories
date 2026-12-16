# Browser build and GitHub Pages

## Current local Character Lab and face-priority build — 2026-12-16

Main/Debug includes the four-character Lab, all 150 compact archived takes, Nanako's selected VAR look and Mengmeng's separate supplied appearance. Debug Courtyard contains Nanako plus a labelled, idle Mengmeng art showcase. Character definitions and compressed native scenes have named filenames; raw GLB/legacy wrapper duplicates and VAR/DCC inputs are excluded. The old wrappers are retained locally for rollback context.

Final local payload: **91,313,372 bytes PCK (87.08 MiB)** and **32,012,415 bytes WASM** before HTTP compression. The Web texture compiler gives both named students **2048px face base/makeup**, **768px face normals**, **384px face specular/gloss and mouth/tongue**, **384px other color maps** and **256px other detail maps**. Underlayer maps remain 384/256px because they sit beneath opaque clothes. It skips unused old source maps and omits Mengmeng's duplicate underlayer copies; her packed materials use the identical Nanako source images. Windows imports the original **4096px face base/makeup losslessly** and other maps at 2K. Source images are unchanged. The 100 MiB guard remains enabled. Source OBJ/MTL, VAR/VAB, Blender files and source FBX are not required by the exported game.

Windows/native, localhost three-process ENet and browser smoke checks are recorded in `tests/TEST_RESULTS.md`. This is a local build/checkpoint; it has not been pushed or deployed to Pages. Browser play remains solo; native ENet remains the co-op transport. Rebuilds and source limitations are in [Character Lab](CHARACTER_LAB.md).

`tests/web_character_art_tests.gd` checks the actual compiled ImageTexture resources after export; the Pages workflow runs it after the unchanged pack-size gate. The workflow update has not yet run on GitHub because this checkpoint is local.


Current Main/Debug, custom-student and facial update is verified locally but **not yet published**. The pending upload was cancelled at the user's request to accumulate larger progress before pushing. The public site still runs commit `989f9bb`; test the current local export at <http://127.0.0.1:8765/> while the local server is running.

Target: <https://kanphob.github.io/last-train-of-memories/>. Publishing source: `main`, GitHub Actions workflow `.github/workflows/pages.yml`. GitHub repository Settings → Pages must use **GitHub Actions** as its source. The workflow builds and uploads the actual Godot export; a successful `deploy` job supplies the live URL.

## Scope

Conversation cameras use a smooth 1.70 m / 30° close shot for the speaker, with a wide shot for choices/narration. Debug's Nanako keeps brown irises and uses source garments without an added chest panel. Four subtle facial targets and the original VRM mouth targets animate only the active 3D speaker; static VN portraits remain separate. The local measured combined PCK is **98,950,772 bytes (94.37 MiB)**, plus **32,012,415 bytes WASM** before HTTP compression.

The browser offers **Main** and **Debug** tabs. Main runs the normal courtyard and original VRM cast. Debug exposes the Scene 03 prototype, new-character courtyard/E conversation, 3-pose portrait preview, animation/hair Character Lab and experimental inventory/diagnostics. Debug uses the actual `custom_student_01` 3D rig as classmate and story heroine, with matching black-haired portraits; the protagonist stays male. Planned farming/school/housing are explicitly marked unimplemented. Leave a session to choose another mode.

`TownSession.start_solo()` uses OfflineMultiplayerPeer, creates peer 1 and opens no UDP socket. Story and pearl inventory follow the same host rules as Windows. For native co-op, the host's mode is synchronized before each joiner's world/cast is created, including late joiners. Use matching builds for all peers.

Browsers cannot use ENet/UDP. Online host/join remains available in the native Windows build. Browser co-op would require a separate WebSocket/WebRTC transport and a deployed multiplayer server/signaling service; GitHub Pages itself is static hosting. No such server is deployed here.

Web overrides use Compatibility/WebGL 2, GodotPhysics3D and single-thread templates. Windows retains Forward+ / Jolt / ENet. Bloom and other Forward+ effects are reduced or unavailable on WebGL. Noto Sans Thai is bundled under OFL. Click the game canvas to capture the mouse; Esc releases it. Use a desktop browser with a keyboard/mouse and WebGL 2. Touch UI is not implemented. Items/story completion still reset when the session/tab is closed; persistence is not added by hosting the game.

The VRM importer saves losslessly compressed scenes: cached male/female scenes drop from about 95/76 MiB to 11/10 MiB without reducing model/texture quality. Fresh clones use importer format 3. Older local import caches may need a forced reimport. The Compatibility-only lighting component prevents overexposure; it does not change the Forward+ art setup. The earlier main-only export was about 36.2 MiB PCK. The new combined Main/Debug export also contains the custom character and lab; actual measured sizes are recorded with the latest test results. WASM remains about 30.5 MiB before HTTP compression. A Web-only compiler plugin remaps reduced-size 3D character maps, preserving native/source quality and full-size VN art.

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
