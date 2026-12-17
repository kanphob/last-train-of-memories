# VaM expression and pose sources

Character Lab offers all 82 skeletal poses converted from **Luminestrial · CutePosePack 3**, including mirrored variants, under the CutePosePack dropdown. Poses are static, use each model's own bone lengths, and can be combined with any available facial expression. The conversion reads saved bone rotations and hip height. Hand morphs, finger posing, VaM physics and plugin dependencies are outside the conversion.

The twelve **AshAuryn** facial expressions run on Nanako and Mengmeng, whose exported OBJ topology can be matched to the source deltas. Their original speech morph is also available during dialogue. The Lab strength defaults to 30%. Debug Scene 03 uses restrained facial acting and layers posture from selected CutePosePack poses through the chest, shoulders, neck and head.

| Source package | In-game morphs |
| --- | --- |
| `AshAuryn.AshAuryn_2022_expressions_promo_pack.5` | Gentle Smile, Angry, Hurt |
| `AshAuryn.AshAuryn_2022_Expressions_Pack_2_Big_Smiles.4` | Surprised |
| `AshAuryn.AshAuryn's_Creator_Tools_Smiles_Pack.4` | Smile Left |
| `AshAuryn.AshAuryn's_174_Asymmetry_Morphs_for_Mouth.3` | Lips Close Left |
| `AshAuryn.AshAuryn's_Assorted_Expression_Pack_with_75_Morphs.8` | Suspicious |
| `AshAuryn.Assorted_Expressions_Pack_2.5` | Annoyed, Sad, Curious |
| `AshAuryn.AshAuryn's_2022_Expression_Pack_3_Nauseous.3` | Worried |
| `AshAuryn.AshAuryn_Sexpressions_2_Point_0.5` | Eyes Closed |

The listed AshAuryn morph packs and Luminestrial's pose pack identify their license as **CC BY** in their `.var` metadata. The project adapts the source deltas to the two Godot meshes and adapts source poses to each humanoid skeleton. AshAuryn's MacGruber Life 13 Modified Breathing Driver is retained as a local source archive with its CC BY-SA metadata. Godot uses the project's own timed mouth motion. Source `.var` files are stored under the ignored `assets/library/var/source/` directory.
