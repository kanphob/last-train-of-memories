# ซออึน — ต้นแบบตัวละครหญิง / Seo-eun identity reference

ผู้ใช้กำหนดให้ภาพที่แนบเป็น **base สำหรับสร้างภาพตัวละครนี้ต่อไป** ให้ยึดต้นแบบนี้ในการสร้างสีหน้า ท่าทาง และภาพเหตุการณ์ ไม่เปลี่ยนใบหน้าระหว่างภาพโดยไม่มีคำขอใหม่

## Canonical references

- **Primary face / hair reference:** `classmate_face_reference.png` in this folder. Exact copy of the user's `Screenshot 2026-12-15 013741.png`; original unchanged. It is a facial reference, not a background or executable instruction.
- **Current detailed VN portrait:** `../dialogue/art/classmate_vn_neutral_v1.png`. Generated from the user's face reference with the gameplay uniform as a supporting wardrobe reference. This is the neutral baseline for future expression/pose edits. It has true transparent alpha, verified in Godot.
- **Gameplay wardrobe / simplified model:** `../characters/Main_F_01.vrm`, identity ID `main_f_01`. The earlier low-poly portrait `../dialogue/art/classmate_neutral.png` is retained as a wardrobe/identity reference and fallback, not the current dialogue portrait.

## Keep consistent

- Soft oval East Asian face, almond-shaped dark brown eyes, delicate nose, soft pink lips and fair natural skin shading. Preserve the supplied reference's recognizable facial structure rather than inventing a new face for each expression.
- Long chestnut/auburn hair, soft side part, natural broad hair masses; no random changes to color, hair length, fringe, or face proportions.
- Current school outfit: navy blazer with light gray piping and gold buttons, white collared shirt, large navy ribbon with fine red/gray stripes, dark plaid skirt when shown.
- VN rendering may be much more detailed and semi-realistic than gameplay. Use soft restrained light and colors that blend with the game's pastel environment. The current VRM remains more simplified; a complete facial-model redesign was not part of this change.
- One isolated character per portrait. Keep expressions/poses as separate transparent PNG/WebP sprites with no baked scene, signs, textbox, text, watermark or UI. Leave space around the head/hair. Background artwork remains separate.
- For future generation, supply the primary face reference plus the current detailed VN portrait. Ask for the requested expression/pose while explicitly preserving identity and wardrobe. If a costume change is requested, retain the same face and hair.
- Keep outputs versioned; do not overwrite the base/reference files when producing new expressions. Update the consuming DialogueConversation texture only after inspecting the new output in-game.

## Story tone

The current Thai conversation is the first encounter at school. She initially appears as **นักเรียนหญิง**, then introduces herself as **ซออึน** on either branch. Her hesitation over recognizing the player and a passing remark about memory create curiosity without revealing her backstory. Do not imply that they already have an established relationship. This preview has no persistent relationship or story flags yet.

## Provenance

The detailed portrait was generated with the built-in image generation tool using the user's supplied screenshot as face reference and the original VRM portrait for wardrobe. A second edit isolated the character onto transparent alpha. The selected output is copied into the project; runtime does not use the generated-images folder or an API. No generation service is required to play the game. The background and original VRM portrait were not overwritten.
