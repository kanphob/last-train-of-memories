# Shared Lab motion bank

150 user-supplied FBX takes are baked once at 15 Hz into compressed `LabMotion` resources (~4.82 MiB). Rotations use signed 16-bit quaternion components, normalized after decoding. Hip Y is a float32 ratio; target bone lengths and in-place XZ are preserved. The catalogue carries source paths/categories/SHA256; IDs include source subfolders to distinguish duplicate filenames. Game-ready authored clips keep their existing 30 Hz resources.

Rebuild: `godot --headless --path . --script tools/bake_lab_motions.gd`, with the ignored `assets/animations/source/` archive present. Runtime/export uses only this bank. Preview/caching/UI live under `src/lab/`. All 150 takes compile and are sampled for all four roster characters (600 combinations); see `tests/lab_archive_tests.gd`. This verifies data/pose integrity, not final animation contacts or clothing quality. Paired takes remain solo previews without props or partner staging.
