# Asset provenance and distribution

## Named Nanako and Mengmeng integration — local sources

The user-selected `Dnaddr.Nanako_v2_P_26_6_30.1.var` and `Dnaddr.Mengmeng_P_25_5_26.1.var` are retained in the ignored local VAR library. Their metadata declares **CC BY-NC-SA**; credited package author is **Dnaddr**. Runtime conversion reconstructs their scalp guides and uses source skin/makeup settings. It does not execute package plugins. Mengmeng's user-supplied appearance `1797365316.json` selects YameteOuji blouse/bow/choker/skirt/sneakers, VirtaArtieMitchel stockings and paledriver eye overlays. Both appearances select the two covered undergarment meshes from `YameteOuji.Under_BraPanty_SetA01_P.2.var` (**CC BY**, creator YameteOuji, <https://yameteouji.wixsite.com/store>). Exact package licenses, entry names and copied-file SHA256 receipts are in each character's `vam_source/manifest.json`; those declarations remain distinct rather than relicensing everything as project code. Existing source assets and attributions remain below. These inputs do not grant additional redistribution rights to unrelated VRM assets.

Code and assets have separate rights. This repository does not grant a blanket license to third-party art, models or animation sources.

## VRM gameplay characters

`assets/characters/Main_M_01.vrm` and `Main_F_01.vrm` retain their original embedded VRM 1 metadata, including author credit **pixiv VRoid Project** and license URL <https://vrm.dev/licenses/1.0/>. Their embedded defaults prohibit redistribution/modification. On 2026-12-16, the project owner explicitly confirmed they have permission to redistribute these models and authorized their use in this repository and web build. Distribution here relies on that owner's permission statement; the assistant has not independently verified a separate license document. Preserve the original metadata/credit. This statement is not a grant of onward redistribution rights to other users. The owner may add the separate permission document to this file later.

## Custom Student 01

The independent custom character uses owner-supplied OBJ geometry, a newly authored Student rig/hair, retargeted owner-supplied animation clips, and source wardrobe/skin materials from local VaM packages. Its source receipts and package-declared licenses are in `assets/characters/custom_student/vam_source/manifest.json`. Changes include rigging, source-material conversion, fitted wardrobe, narrower nonsexual student proportions and new volume/spring hair.

- Dnaddr / `Nanako_v2_P_26_6_30`: **CC BY-NC-SA** (skin/makeup source metadata). Noncommercial/share-alike obligations remain applicable to derived assets; no blanket commercial clearance is claimed.
- YameteOuji: blouse, plaid bow, loafers and stockings — **CC BY**. Creator links are retained in the manifest: <https://www.yameteouji.com/>.
- paledriver: eye reflection/shadow — **CC BY**, <https://www.patreon.com/paledriver>.
- maru01: source school skirt set — **CC BY**.

These license labels are retained as declared by the supplied packages; specific versions/legal terms must be checked before a separate commercial release. Raw VAR archives, source VAB/VAJ files and original OBJ/DCC source archives remain local. The custom runtime model uses Git LFS and ships in the Web Debug mode with reduced 3D texture resolution; Main retains the original cast. Generated VN sprites are separate PNGs; exact prompts and user references are recorded beside the sprites.

## Animation and environment sources

FBX source archives supplied by the owner remain local. Baked motion libraries are included for gameplay. The modular courtyard, sky and placeholder props are project-authored. Windows can load the local DragonPhantom school conversions under `assets/world/addon_library/local/`. The source VARs, texture library, local archive index and GLBs are excluded from Git and GitHub Pages. See the [environment library receipts](assets/world/addon_library/README.md).

## Fonts

Noto Sans Thai from the official Google Fonts repository, Copyright The Noto Project Authors. **SIL Open Font License 1.1**, included verbatim in `assets/fonts/OFL.txt`. Source: <https://github.com/google/fonts/tree/main/ofl/notosansthai>. Used for browser Thai text without depending on installed system fonts.

## Engine

Godot Engine is MIT licensed: <https://godotengine.org/license/>. Engine binaries/templates are downloaded from the official release, verified with release SHA256 digests, and kept outside Git in `.tools/`.
