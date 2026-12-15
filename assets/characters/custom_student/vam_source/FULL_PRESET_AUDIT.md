# Full preset inspection — 2026-12-15

Inspected the user's `Saves/Person/full/1797305609.json` (85,191 bytes) and companion JPG. The JPG is a rendered preview. The JSON stores settings and external asset references; it is not a self-contained mesh/texture export.

Compared with `Saves/Person/appearance/1797300524.json` currently used by the offline character builder:

| Data | Finding |
| --- | --- |
| Clothing references | Identical: 11 Clothing entries, including blouse, ribbon, skirt, loafers, pantyhose, underlayers and four eye shadow/reflection overlays |
| Hair references | Identical: 10 Hair entries; these are groom components, not ten independent finished character models |
| Skin texture URLs | Identical: face/body/limbs diffuse, makeup decals, normal, specular and gloss maps |
| Stored components | 170 in the full preset versus 35 in the appearance preset |
| Morph entries | 43 versus 4, adding expressions, eyelid/brow/mouth and hand/phoneme values; base Nanako head/body values remain present |
| Simulation differences | Stronger saved hair wind / blouse, bow and skirt force vectors; this is a snapshot setting, not an animation export |

Checked **120 explicit asset targets** in local `AddonPackages/*.var` ZIP directories: 33 Clothing companion files (11 × VAM/VAJ/VAB), 30 Hair companions (10 × VAM/VAJ/VAB), 23 explicit texture URLs and 34 external morph companions (17 × VMI/VMB). **All 120 were present**. This verifies direct targets, not every transitive material/plugin dependency or VaM built-in resource. No package code/plugin was executed and no source file was modified.

The detailed JSON audit beside this report records each URI, entry size, presence and package-declared license. Runtime assets/rig/materials were not rebuilt in this inspection. Existing gameplay and rollback files are unchanged.

Useful next conversion work: original stockings and eye overlays (not included in the previous four-outer-garment build), source normal/gloss/specular settings, original groom rendering parameters and selected expression morphs. Godot still needs native geometry/material/morph conversion; a full preset alone does not reproduce VaM's skin/strand rendering or physics.

Follow-up: the independent character now uses the full preset, stockings, four eye overlays and source PBR maps. See ../README.md for the implemented conversion and remaining limits. The inspection above records the earlier audit stage.
