# School courtyard — modular exterior

Windows debug story scenes apply nine ZRSX texture sources through an instance-local pastel palette. Open **Debug → 5. Map Lab** to inspect the source archive catalog, preview image maps and view six converted school interiors. See [AddonPackages environment library](../../assets/world/addon_library/README.md) for conversion setup and limits.

For the WebGL/Compatibility export, the `CompatibilityLighting` child reduces ambient energy to 0.35 and sun energy to 0.65, uses Reinhardt exposure 0.8 and disables glow on an instance-local copy of the Environment. This prevents the Forward+ morning setup from washing out in the browser. Forward+ retains the authored settings below. The camera and scene layout are shared across platforms.

Open `school_courtyard.tscn` in the Godot editor to inspect the world. Run the game with **F5** to explore as the male player; the world deliberately has no camera of its own. The female NPC and bulletin board retain their original IDs and positions, so talking, board reading, spawning and late joining use the same authoritative gameplay paths.

This is an original, texture-free modular placeholder art pass: modern East Asian school silhouettes, cream/peach walls, blue-gray roof/glass, warm paving, sage vegetation and pink blossom canopies. It targets a readable stylized anime life-sim direction rather than photorealism. It is not presented as finished Rune Factory 5 production art.

## Scene structure

```text
SchoolCourtyard
├── Lighting
│   ├── MorningEnvironment (WorldEnvironment)
│   └── MorningSun (DirectionalLight3D)
├── Architecture
│   ├── SchoolBuilding (module, eight facade bays)
│   └── EntranceGate (module)
├── Grounds
│   ├── Ground / GroundCollision
│   ├── WarmPaving (MultiMesh)
│   └── PalePaving (MultiMesh)
├── Landscape (six CherryTree + six Planter modules)
├── Props (four Bench modules)
├── Boundary (low walls/fence and end stop)
├── Classmate (existing female NPC)
└── WelcomeNotice (interactive bulletin board module)
```

| Module in `modules/` | Role / pivot |
| --- | --- |
| `school_building.tscn` | Three-story exterior, canopy, doors, clock and school plaque; ground-level center pivot, facade faces +Z |
| `facade_bay.tscn` | Repeated 3.6 m wide classroom facade with instanced windows/frames and brick skirt |
| `cherry_tree.tscn` | Simplified trunk/branches, six low-poly blossom clusters; ground pivot and cylinder trunk collider |
| `bench.tscn` | Wooden slats, metal supports and box collider; ground-center pivot |
| `planter.tscn` | Raised planter, simple shrubs and box collider |
| `entrance_gate.tscn` | Pillars, caps and academy sign; ground-center pivot |
| `bulletin_board.tscn` | Roofed wood/green board, paper notices, readable title and existing `town_notice` interaction |

Layout uses meters and Y-up: school center `(0,0,-15)`, gate `(0,0,17.8)`, tree rows at X ±11.5 and Z -7/2/11. NPC remains `(-1.3,0,-1.5)`, and the board root remains `(2,1,-2)`. Ground is 40 × 40 m. The school, gate, planters, benches and tree trunks use simple primitive colliders; paving and window details have no collision.

Exterior modules are editable PackedScenes. Visual children can be replaced with consistently scaled GLB art while retaining module pivots, ground height and explicit interaction/collision roots. `HANEUL ACADEMY` is replaceable scene text. Low boundary walls define the edge of the courtyard.

## Playable school interiors

Open the Windows project with Godot 4.8, press **F5** and select **Main → Play Solo / Host Game** or **Debug → 2. Sandbox (Freewalk)**. Walk with **WASD** to the signed front door. In a closed single doorway, the character aligns a hand to the knob and opens the door. Double doors open while the character prepares to walk. The character physically crosses the threshold, the camera briefly fades and the character steps out on the other side.

```text
Courtyard ↔ Entrance lobby ↔ Hallway
                               ├─ Classroom
                               ├─ Gym
                               ├─ Cafeteria
                               └─ Lecture hall
```

Follow the green doorframes and Thai room signs. Inside a teaching room, turn around and use its hallway door. From the hallway use the lobby door, then the signed courtyard exit. Bring a second client through **Host Game / Join Game** on Windows and use `127.0.0.1` on the same PC.

`SchoolCampus` owns the route pairs, threshold transforms, entry ramp, and sign/hinge modules. `SchoolRoom` owns the walkable floor, perimeter walls, major blockers and warm local light. Align new room art to its imported origin before editing these bounds. The ground-floor hallway is the playable route. The other hallway level, gym stage, and furniture beyond selected large blockers are scenery. The lecture hall uses a simplified ramp for its tiered floor. Door hand IK targets the knob and retains the fingers from the supplied clip. A short recessed frame conceals the boundary between separately loaded interiors.

The six converted GLBs remain local under `assets/world/addon_library/local/`. Standard Windows gameplay enables the route when the host has all six files. A client with missing art can still use the host's shared floor/wall layout and sees a color blockout in the affected room. Web keeps the courtyard layout. The first entry into a room can briefly pause while Godot reads the GLB.

Run the end-to-end checks from the project directory:

```powershell
& '.\.tools\godot\Godot_v4.8-stable_win64_console.exe' --path . --script tests/school_traversal_tests.gd --log-file test-results/school-render.log
& '.\.tools\godot\Godot_v4.8-stable_win64_console.exe' --headless --path . --script tests/school_network_tests.gd --log-file test-results/school-network.log
```

## NPC Sandbox

**Debug → 2. Sandbox (Freewalk)** starts in the courtyard. Press **Tab** to open the editor. Choose Nanako, Mengmeng or the male student, then choose an area and a named spot. Use **วางที่จุดนี้** to place the actor, **ไปดูพื้นที่** to view its room, **ดู NPC** to focus the selected actor, or right-click visible walkable ground to place the selected actor directly. **เดินตามเส้นทาง** starts a local waypoint loop. **โพสค้าง** holds the selected pose and **โพสเมื่อเดินถึงแต่ละจุด** pauses at waypoints for a pose before walking again. Press **Tab** to resume the original WASD camera and movement.

The six interiors and courtyard have authored waypoint loops. Actors in other rooms continue their assigned loops. Use the area picker when moving an NPC between rooms. Changes last for the current offline Sandbox session.

## Morning lighting

| Setting | Value |
| --- | --- |
| Background | `morning_sky.gdshader`: soft blue gradient, warm-white drifting clouds, subtle sun halo |
| Sun rotation | X -43°, Y -28° |
| Sun color / energy | Warm `#fff0da` / 1.0 |
| Ambient source | Soft blue color `#d8e5ef`, energy 0.7 |
| Tone mapping | Filmic, exposure 0.9 |
| Shadows | One directional light; two splits, 65 m distance, blur 2.0, angular distance 0.55° |
| Bloom | Glow intensity 0.08, bloom 0.015, HDR threshold 1.4 |
| Sky radiance | 256-pixel realtime fast filtering; cubemap branch uses the cheap gradient only |

No photorealistic textures, volumetric clouds/fog, real-time GI, SSIL, extra shadow-casting lamps or vegetation transparency are used. `morning_sky.gdshader` uses three layers of smooth procedural noise for slowly drifting clouds (`cloud_speed=0.008`, `cloud_cover=0.55`). Radiance takes a cheap gradient-only branch, keeping the noise out of cube-map filtering. A polynomial hash avoids D3D12 precision seams seen with a large sin-based hash during the first visual test. This is a fixed morning palette, with no weather or day-cycle system.

`foliage_breeze.gdshader` provides a small top-weighted vertex sway for blossom clusters and shrubs (`breeze_strength=0.018`, `breeze_speed=0.8`). Mesh scale makes this a few centimeters of movement. Each mesh gets a 0.15 m extra culling margin. The material remains opaque/matte and trunks/colliders stay static. Breeze is cosmetic and client-local; there is no physical wind, cloth/hair simulation or effect replication.

## Realtime organization

The 477 paving tiles use two MultiMesh draws per pass; window panels/frames also use MultiMesh within replaceable facade bays. Repeated materials and primitive mesh sizes are reused. Colliders use boxes/cylinders rather than concave meshes. World motion is limited to the existing NPC presentation and small GPU sky/foliage shaders, with no new CPU simulation scripts or network traffic. VN dialogue uses the live gameplay viewport, preserving these effects without rendering a second scene.

The benchmark test reports a warmed overview FPS/draw-call sample on the installed machine. It is a smoke measurement, not proof of performance on every PC, ten rendered clients, or a populated town. Future production work should add final authored tree/building assets, LODs and profiling on target hardware.

## Rebuild, capture and test

```powershell
# Rebuild editable scenes; this requires a rendering backend (omit --headless):
& '.\.tools\godot\Godot_v4.8-stable_win64_console.exe' --path . --log-file test-results/courtyard-build.log --script tools/build_school_courtyard.gd

# Optional 1920x1080 still for art export/static events (current VN is live):
& '.\.tools\godot\Godot_v4.8-stable_win64_console.exe' --path . --log-file test-results/courtyard-capture.log --script tools/capture_courtyard.gd

# Then allow editor import of the updated background PNG.
# Functional tests can be headless; omit --headless for overview/entrance captures:
& '.\.tools\godot\Godot_v4.8-stable_win64_console.exe' --headless --path . --log-file test-results/courtyard-tests.log --script tests/courtyard_tests.gd
```

The build script refuses headless authoring because the dummy renderer does not retain MultiMesh buffers for scene serialization. Normal gameplay/testing can still run headlessly. Rebuilding overwrites generated scene files; preserve intentional hand edits separately or update the builder first. The generator and capture script are development tools, not runtime requirements.

`tests/courtyard_tests.gd` checks sky/cloud/breeze configuration, light/bloom, camera ownership, modules, floor access, collisions and interaction IDs. Rendered checks validate saved instance buffers, compare sky frames two seconds apart to verify motion, and capture overview/entrance/`morning_sky.png`. Dialogue tests confirm the same gameplay camera is live behind the portrait, with no still-image background, and that NPC animation continues while reading.
