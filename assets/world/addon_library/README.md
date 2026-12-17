# AddonPackages environment library

Open **Debug → 5. Map Lab** in Windows Godot. The scene selector opens the textured courtyard and six converted school interiors. Right-drag to look around, WASD to move the camera, Q/E to move vertically and Home to return to the starting shot. The package list searches all 374 source archives. Select a package to view its image texture entries, then select an image to preview it.

The converted static scenes come from DragonPhantom's SchoolEnv packs. They include the entrance, gym, classroom, cafeteria, hallway and lecture hall, with 208 decoded source textures across the six GLBs. Textures are capped at 2048 px during bundle conversion. Geometry, prefab transforms, material colors, UV tiling, transparency and normal texture references are converted. Morning lighting is supplied by Godot. The preview camera can fly through geometry. Windows gameplay uses the same GLBs with separate door locations, wall/floor colliders and local lighting. See [school traversal](../../../scenes/world/README.md#playable-school-interiors).

The ZRSX library contributes 264 copied image maps. Nine color maps are used as material sources for the Debug courtyard's paving, plaster, brick, concrete, soil, planters, benches and tree bark. A soft triplanar shader retains the existing pastel colors. The gameplay environment still uses its existing collisions and stable interactable IDs.

Source metadata and conversion receipts are distinct. `assets/library/var/addonpackages_catalog.json` indexes every archive and its available image entries. `local/scenes.json` records the six converted prefabs. Package indexing does not convert executable Unity/VaM scripts, physics, every morph or every additional bundle. Source previews read the user's original AddonPackages folder. Converted GLBs, maps and license receipts remain in the ignored `local/` directory for native review.

The SchoolEnv entrance, gym, classroom, cafeteria and hallway declare CC BY-ND in their source metadata. The lecture hall declares CC BY. ZRSX's Texture Library declares FC. The package author and declared license are displayed in Map Lab and preserved in the local receipts. The converted data is local content for the user's review.

The user approved installation of UnityPy 1.25.4 into `.tools/unitypy` for offline conversion. Runtime Godot does not load Python. The dependency and version are recorded in `tools/requirements_environment.txt`.

```powershell
$python = 'C:/Program Files/Blender Foundation/Blender 5.3/5.3/python/bin/python.exe'
& $python -m pip install --target .tools/unitypy -r tools/requirements_environment.txt
& $python tools/index_addon_packages.py
& $python tools/import_environment_textures.py
& $python tools/convert_unity_environment.py 'C:/Users/User/Downloads/VaM_Updater (1)/AddonPackages/DragonPhantom.[DP][Assset]SchoolEnv1-Entrance.2.var' --id school_entrance
& '.\.tools\godot\Godot_v4.8-stable_win64_console.exe' --path . --script tests/addon_library_tests.gd
```
