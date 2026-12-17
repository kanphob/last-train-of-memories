# Custom Student 01 portrait generation

## Nanako expression and pose set — 2026-12-17

The 24 waist-up PNG variants are in `expressions_v1/`. Its `README.md` lists the expressions and `expression_sheet_v1.png` previews the set. These sprites share a neutral master, restrained facial acting (about 30%) and standing poses that match each emotion. Debug Scene 03 uses eight expressions and the neutral fallback through `DebugContent.story()`.

## Pose variants — 2026-12-16

Built-in `image_gen.imagegen`, via the imagegen skill, one call per asset with `transparent_background=true`. Exact prompts and reference roles are preserved in `poses_v1_prompts.json`. References are the user's two pose collages (`../reference/portrait_poses_reference.png`, `portrait_poses_reference_extra.png`) and the existing neutral sprite for painted style/identity. No CLI/API fallback or external dependencies.

- `student_greeting_v1.png`: small open-palm greeting, gentle smile.
- `student_curious_v1.png`: hand at chin, thoughtful questioning expression.
- `student_mysterious_v1.png`: hands behind back, composed knowing smile.

All three are separate 1024 × 1536 RGBA sprites with verified transparent pixels. Black fringe/side ponytail, gray-beige plaid bow, opaque fully buttoned white blouse and navy skirt retain the same identity. The old neutral PNG remains as a fallback. These are generated interpretations, not pixel-identical renders of the 3D model; facial expressions/poses are painted rather than animated rigs.

`custom_student_preview.tres` selects greeting/curious/mysterious for its three NPC lines. PLAYER, narration and choices keep the existing plain-text presentation. F6 `scenes/characters/custom_student_dialogue.tscn` previews them over the live school courtyard; the original studio preview also supports E dialogue. See the character README and `tests/portrait_pose_tests.gd`.

## Original neutral sprite — 2026-12-15

Tool: built-in `image_gen.imagegen` through the imagegen skill; transparent_background=true. Generated 2026-12-15. No CLI/API fallback or new dependencies.

Reference: `../reference/portrait_identity.png`, copied from the user's latest supplied image. Output: `student_neutral_v1.png`, 1024 x 1536 RGBA; transparent corner/side pixels verified, and Godot detects ALPHA_BLEND. No baked dialogue UI/background. This sprite belongs to custom_student_01, not the earlier auburn-haired heroine.

Exact prompt:

Use case: stylized-concept. Asset type: transparent visual novel character sprite for a Godot school-life game. The supplied image is the character identity/wardrobe reference, not a background to reproduce. Generate a polished, high-quality Korean-inspired semi-realistic anime portrait of this same black-haired female student, keeping her recognizable face, straight black fringe bangs, black side ponytail, fair complexion, subtle makeup, gray-beige plaid neck bow, white long-sleeved collared blouse and navy pleated school skirt. Natural human proportions and a modest slender silhouette. The blouse must be fully buttoned, opaque and neatly fitted with comfortable fabric ease. Warm, composed and slightly mysterious expression, direct friendly gaze, one hand gently raised near her collar, natural hand anatomy. Show head to mid-thigh, straight-on standing portrait with a slight shoulder turn, the entire head/hair/ponytail and both hands within frame, breathing room around silhouette. Smooth painted facial detail, soft stylized PBR-like material shading, warm morning key light with gentle cool fill to blend with a pastel anime game. Detailed VN portrait quality but avoid photographic pores, oily skin or harsh bloom. Genuine transparent background with clean alpha edges; no school/background, no shadow plane, no text, no textbox, no border, no watermark. Maintain this reference identity; do not substitute the earlier auburn-haired heroine.
