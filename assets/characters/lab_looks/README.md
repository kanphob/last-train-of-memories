# Local Character Lab appearance packs

Open **Debug → Character Lab → ผิวและดวงตา / Appearance** with Nanako or Mengmeng selected. Skin, eyes, makeup and mouth are independent controls. **Original** restores that character's own textures. The makeup control can use the skin preset, use a DasBoot overlay, or hide the overlay. Each character retains its selections while the Lab is open.

The expanded **ปรับแต่งตัวละคร / Appearance** panel also offers 13 hairstyles, separate hair colors, three AT5 upper/lower eyelash sets and three garment choices. Hair and lashes attach to the current head. The blouse, skirt and socks bind to the existing humanoid skeleton. Original clothes and hair become visible again when Original is chosen. Imported hair uses a bounded local spring sway shader. It requires artist polish around the scalp and ears, and garments may intersect in extreme poses. These local choices are available for the two VaM-derived characters.

`tools/build_lab_wardrobe.py` converts the supplied source packs using Blender. Its generated `local/wardrobe.json` catalog retains the source package names and per-character models. The complete original body retained in the editable Blender files supplies the missing arm geometry for the short-sleeved blouse.

| Source | Local options |
| --- | --- |
| Riddler · Skin 2.3 | Skin 2 and Alt Brows, with face, torso and limb maps |
| Alter3go · Skin A1_3.1 | A1.2 with its matching skin and freckle decal |
| Riddler · Eyes 2 | 14 eye presets, with iris and sclera maps |
| DasBoot · Eyeshadow and Eyeliner 6 | Soft Black, Darker Eyes and Cheeks, Light Blue |
| VAMJFD · Full Mouth Texture Pack 1 | One mouth atlas for the internal mouth surfaces. The pack credits RenVR for the tongue decal. |

The four Riddler, DasBoot and VAMJFD packs list CC BY in their metadata. The Alter3go pack lists CC BY-NC-ND and includes a redistribution request. The source archives and extracted texture files stay local, outside Git and exported builds. The Lab reads image maps without running any VaM presets or plugins. MonsterShinkai Studio Poses and ZRSX Texture Library are archived sources for future pose and environment work.

The installer copies selected source image bytes unchanged and records the original archive member in `local/catalog.json`. When a look is selected, the Lab uses source face color, eye color and makeup up to 4096 px, and limits body and secondary maps to 2048 px in memory. The choices use the existing material UVs, so they are available on the two VaM-derived characters.

To install or restore the local catalog, put the `.var` files in `assets/library/var/source/` and run the following with the workspace's Python installation.

```powershell
& 'C:/Program Files/Blender Foundation/Blender 5.3/5.3/python/bin/python.exe' tools/import_lab_looks.py
& '.\.tools\godot\Godot_v4.8-stable_win64_console.exe' --path . --script tests/lab_look_tests.gd
```
