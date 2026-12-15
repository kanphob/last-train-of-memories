# Custom Scene 03 heroine — rigging prototype

**Latest scope:** the user subsequently requested a new independent character rather than replacement/merging of the existing heroine. The rigged asset is now in [../custom_student/README.md](../custom_student/README.md), with a new armature/hair and its own clips. Scene 03 remains unchanged. The static files below retain the earlier rigging handoff and original sources; the replacement instructions are historical, not the current integration plan.

The user chose this character as the future Scene 03 heroine, then confirmed that only OBJ files are available and requested a **prototype for rigging first**. The current animated VRM remains active until this mesh has a working skeleton/skin, hair and school outfit. This folder does not claim an animated replacement is complete.

## Delivered files

- `source/`: four exact original OBJ/MTL copies, SHA256-verified. `.gdignore` keeps their unresolved VaM material aliases out of native imports. `source_manifest.json` records both geometries/hashes.
- `prepared/female_rest.obj`: neutral mesh from `femalecustom.obj`, with material references rewritten to the prepared MTL. Preferred bind/rigging source.
- `prepared/female_posed.obj`: the separately preserved `femalecustom_skinned.obj` variant. The word “skinned” in the filename does not supply any bone weights in OBJ.
- `prepared/female_materials.mtl` / `textures/`: resolved local FemaleBase diffuse skin textures. Originals are unchanged. Eyes/mouth/reflection texture roles that were not exported as files are explicitly listed in `preparation.json`; simple eye/mouth colors are placeholders.
- `female_rig_base.tscn`: a static mesh at a feet-origin pivot, in meters, with native PBR materials.
- `female_stylized_preview.tscn`: separate soft-toon skin preview using the game's shader.
- `exports/female_rig_base.glb`: self-contained static geometry/material handoff for a DCC rigging tool. Successfully exported and reimported. **No skeleton, skin weights, animations or expressions are present.**

Each source has **24,928 vertex/UV/normal records, 44,474 triangles and 29 material slots**. Neutral height is about **1.783 m**; the posed variant is about **1.820 m**. The mesh is the supplied geometry. No hair or clothing meshes were supplied. Skin uses the local FemaleBase diffuse textures; this does not reconstruct the full original VaM appearance. Missing alpha/reflection layers are kept as geometry but hidden to avoid opaque eyelash cards covering the eyes. Eyes/mouth use placeholder colors until their original maps are available. The head-focused preview is not final character art.

## Inspect / rebuild

Open `scenes/characters/custom_female_rig_preview.tscn` in Godot and press F6 for the technical head preview. Open the base scene in the 3D editor to inspect the complete mesh. The game still starts through `scenes/main.tscn`.

After the prepared OBJ/textures have imported:

```powershell
& '.\.tools\godot\Godot_v4.8-stable_win64_console.exe' --headless --path . --log-file test-results/custom-build.log --script tools/build_custom_female.gd
# Allow the editor to import the generated GLB before the round-trip test.
& '.\.tools\godot\Godot_v4.8-stable_win64_console.exe' --path . --log-file test-results/custom-obj-tests.log --script tests/custom_obj_tests.gd
```

## Rigging handoff

Use the neutral mesh/GLB as the bind source. Add a humanoid armature, skin weights and deformation checks for shoulders, hips, hands and face. Add the intended hair and school uniform and check clothing fit. Bake the required idle/walk/run/talking/cinematic clips onto that rig and export a GLB in meters with feet at the origin. OBJ alone cannot carry this rig data. Preserve the neutral/posed source variants separately rather than inferring a usable rig from the filename.

Then create a CharacterDefinition for the new rig and replace only `Scene03Stage/Female.definition`. Set the model's visual yaw for the project's -Z facing contract. The current offline Mixamo baker targets VRM humanoid metadata; a different GLB skeleton needs an explicit humanoid bone map or its own baked clips. Retest the 60-second scene, reverse kneeling, book/pearl attachments, arm clearance and multiplayer isolation before enabling the replacement. The detailed VN portrait is unchanged for now and will need an identity review alongside the final new character.

No rigging application or external dependency was installed. The prototype imports/renders and the static GLB round trip is tested; actual rigging, facial animation and animation retargeting of this mesh are not implemented.
