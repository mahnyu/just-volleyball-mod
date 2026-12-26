# VFX References & Anime Shader Research (Godot 4.7.1)

Curated shader libraries, zero-texture procedural VFX repos, and anime/game visual references for the **Just Volleyball Roguelike Mod** (`JVRLMod`). Direction prioritizes **Blue Lock** (ego auras, crimson/neon lightning, geometric spatial grids, high-contrast desaturation awakenings) and **Solo Leveling** (Shadow Monarch black-core violet flames, liquid-shadow smoke, luminous eye trails, monochrome/blood-red impact frames), anchored with **Haikyuu!!** kinetic weight and **Volleyball Legends** rarity readability.

> **Mod constraint (`override.cfg`, zero `.pck` edits):** Every recommendation below notes whether it can be embedded directly via inline GDScript `Shader.new()` + `ShaderMaterial` + procedural meshes (`QuadMesh`, `CylinderMesh`, `TorusMesh`, `RibbonTrailMesh`, `TubeTrailMesh`, `FastNoiseLite`) without bundling external `.tres`, `.tscn`, or texture files.

---

## 1. Free / Open-Source Godot 4 VFX Libraries & Shaders

### 1.1 GitHub Repositories (API-verified licenses & activity)

| Repo | License | Stars | Godot | Key VFX Contents | Inline `Shader.new()` Portability |
|---|---|---:|---|---|---|
| [kai777123/godot-4-free-vfx](https://github.com/kai777123/godot-4-free-vfx) | MIT | 1 | 4.4.1 / **4.7.2** / 4.8 | 13 zero-texture effects (GDScript + shaders only): explosion shockwave, branching lightning + laser, sword trails, hit spark, dark magic bolt, fire, ground crack, ice shards. Works on Forward+, Mobile, Compatibility. | **Direct** — zero textures, pure GDScript + GLSL. Best match for our mod constraint. |
| [haowg/GODOT-VFX-LIBRARY](https://github.com/haowg/GODOT-VFX-LIBRARY) | MIT | 367 | 4.5+ | 35+ particle effects (energy burst, shield break, combo rings, dash trails, lightning chain, fireball trails) & 17+ shaders (hit flash, burn/dissolve, heat distortion, radial blur, chromatic aberration, outline glow). | **High** — extract GLSL from shader files; swap sprite textures for procedural `NoiseTexture2D` / `GradientTexture2D`. |
| [celyk/GPUTrail](https://github.com/celyk/GPUTrail) | MIT | 317 | 4.x | GPU-accelerated ribbon trail plugin built over `GPUParticles3D`: custom width curves, color ramps, UV orientation, overlap clipping. | **Pattern reference** — adapt shader + particle approach or pair with built-in `RibbonTrailMesh` / `TubeTrailMesh`. |
| [francosae/maneki-vfx](https://github.com/francosae/maneki-vfx) | MIT | 137 | 4.x | 63 example 2D/3D effects & 12 styles compiling JSON descriptions into GLSL (meteor strike, ground slam shockwaves, lightning strikes, anime toon sword slashes, summoning/rune auras, light pillars). | **High** — inspect compiled GLSL output and inline into `Shader.new()`. |
| [ArseniyMirniy/Godot-4-Color-Correction-and-Screen-Effects](https://github.com/ArseniyMirniy/Godot-4-Color-Correction-and-Screen-Effects) | MIT | 248 | 4.3–**4.7** | Lightweight `CanvasLayer` + `ColorRect` post-processing (`Mini` and `Ultimate` visual shaders) for runtime-animated contrast, saturation, tint, vignette, and screen FX. | **Medium** — visual shader graph; rewrite key math nodes as compact inline `canvas_item` GLSL. |
| [dimensionalmios/godot-vfx-shaders-lite](https://github.com/dimensionalmios/godot-vfx-shaders-lite) | MIT | 0 | 4.3+ | 3 single-file, zero-texture, zero-script shaders: self-drawing magic circle (rotating rings + rune band + star), stylized waterfall, jagged branching lightning bolt. | **Direct** — literally copy shader string into `Shader.new()`. Ideal for court-floor domain sigils & lightning! |
| [caTTo1in/godot-six-layer-hitfeel](https://github.com/caTTo1in/godot-six-layer-hitfeel) | MIT | 1 | 4.3–**4.7** | Zero-asset 6-layer hit-feel architecture: hitstop, trauma² shake, pure-white flash shader (`hit_flash.gdshader`), elastic squash, cyan-gold chromatic dual-ring shockwave + star flare, 3-layer procedural WAV SFX. | **Direct** — pure GDScript + GLSL zero-asset architecture. |
| [thenobody0817/xpl-godot](https://github.com/thenobody0817/xpl-godot) | MIT | 0 | 4.x | 6 Unity XPL ports as plain `.gdshader` files (no textures): `chromatic_aberration.gdshader`, `color_adjust.gdshader`, `glitch_image_block.gdshader`, `glitch_rgb_split.gdshader`, `pixelize_quad.gdshader`, `vignette.gdshader`. | **Direct** — inline `xpl_common.gdshaderinc` helpers + shader code. |
| [shizu0817/godot-shockwave-shader](https://github.com/shizu0817/godot-shockwave-shader) | MIT | 2 | 4.x | Screen-space shockwave ring with `Center` (screen UV), `Size`, `Width`, `Intensity`, and `Chromatic Offset` parameters. | **Direct** — ideal for projecting `ball.global_position` via `cam.unproject_position()` into UV! |
| [wachtel1/Positioned-Shockwave-Godot-Shader](https://github.com/wachtel1/Positioned-Shockwave-Godot-Shader) | MIT | 8 | 3.x/4.x port | World-positioned shockwave distortion radiating from a target coordinate. | **High** — minor Godot 4 `hint_screen_texture` update if porting. |
| [yusuf-123-3/radial-blur-demo](https://github.com/yusuf-123-3/radial-blur-demo) | MIT | 4 | 4.x | Godot 4.x radial motion-blur post-process shader demo (pairs with [Radial Blur](https://godotshaders.com/shader/radial-blur-3/)). | **Direct** — inline `canvas_item` screen shader on a `ColorRect`. |
| [profesorshader/shader-speed-lines](https://github.com/profesorshader/shader-speed-lines) | MIT | 0 | 4.x | Anime-style speed lines shader supporting both linear and radial layouts, with optional distortion. | **Direct** — replace noise sampler with procedural hash/FBM or `FastNoiseLite`. |
| [profesorshader/shader-anime-style-fire-2d](https://github.com/profesorshader/shader-anime-style-fire-2d) | MIT | 0 | 4.x | Anime-style cel fire shader (great basis for Shadow Monarch / Blue Lock flame aura billboards). | **Direct** — adapt to 3D billboard `spatial` shader with custom black-core violet/crimson ramp. |
| [eldskald/godot4-cel-shader](https://github.com/eldskald/godot4-cel-shader) | MIT | 319 | 4.x | Complete cel shader with multi-light bands, specular control, Fresnel rim, 3D outlines, normal maps, AO, backlight. | **Medium** — reference for stepped Fresnel rim overlays on player/ball aura shells. |
| [albanogiovanni/godot-anime-sdf-shader](https://github.com/albanogiovanni/godot-anime-sdf-shader) | MIT | 23 | 4.x | Anime cel shader kit with world-space flattened lighting, rim glow, and Z-depth scaling dynamic outlines. | **Medium** — outline thickness-scaling math is directly useful for 3D aura shells. |
| [gdquest-demos/godot-shaders](https://github.com/gdquest-demos/godot-shaders) | Dual: **MIT** code / CC-BY-NC-SA 4.0 art | 4,278 | 3.x (4.3 port in progress) | Large catalog: 3D stylized fire, 3D shockwave, 3D dissolve, 3D outline, force field, advanced toon shader. | **High** — code is MIT; port Godot 3 uniforms/hints to Godot 4 `hint_screen_texture`. |
| [CaptainProton42/FlexibleToonShaderGD](https://github.com/CaptainProton42/FlexibleToonShaderGD) | MIT | 205 | 3.x/4.x | Parameterized toon cuts/bands, steepness, wrap, rim lighting, specular bands. | **Medium** — good lighting-math reference for cel-stepped ball/aura shells. |
| [EXPWorlds/Godot-Cel-Shader](https://github.com/EXPWorlds/Godot-Cel-Shader) | MIT | 247 | 3.x/4.x | Clean cel-shading pipeline with stepped shadows and rim highlights. | **Medium** — lightweight rim/band reference. |
| [zees-games/gs-trail](https://github.com/zees-games/gs-trail) | MIT | 2 | **4.7** | Godot 4.7 player ribbon-trail addon (ships no art). | **Reference** — Godot 4.7 ribbon API compatibility check. |
| [Kextex/Godot_4_Visual_Shader_Utilities](https://github.com/Kextex/Godot_4_Visual_Shader_Utilities) | MIT | 18 | 4.x | VFX utility building blocks for Godot 4 shader authoring (UV polar/spiral/erosion math). | **Reference** — reusable math patterns for inline shaders. |

### 1.2 Godot Shaders (`godotshaders.com`) — Verified Individual Snippets

> All links below returned HTTP 200. Check each shader page's license block before verbatim copying (typically MIT or CC0 on Godot Shaders).

| Category | Shader | URL | Inline `Shader.new()` Notes |
|---|---|---|---|
| **Speed Lines** | Speed lines | https://godotshaders.com/shader/speed-lines/ | Polar coordinates + noise falloff; swap texture for procedural hash or `NoiseTexture2D`. |
| **Speed Lines** | Anime Style Speedlines (w/ or w/o distortion) | https://godotshaders.com/shader/anime-style-speedlines-w-or-w-o-distortion/ | Linear + radial modes with optional screen distortion; ideal for `CanvasLayer` layer 92. |
| **Impact Frames** | Anime Style Impact Frames | https://godotshaders.com/shader/anime-style-impact-frames/ | High-contrast B&W / inverted radial flash on `CanvasItem` layer. |
| **Impact Frames** | Screen-Sampled B&W Manga Hit Impact Post-Process | https://godotshaders.com/shader/screen-sampled-black-and-white-manga-hit-impact-post-process-shader/ | Samples `SCREEN_TEXTURE` to threshold the live 3D match into crisp manga ink + radial bursts! |
| **Chromatic / Blur** | Radial Chromatic Aberration | https://godotshaders.com/shader/radial-chromatic-aberration/ | RGB split radially outward from a configurable UV point (pair with ball screen pos). |
| **Chromatic / Blur** | Radial Blur | https://godotshaders.com/shader/radial-blur-3/ | Screen-space zoom/motion blur for spike impact & dash/Overdrive bursts. |
| **Shockwave** | Shockwave Ring Shader (Expanding Ground Blast) | https://godotshaders.com/shader/shockwave-ring-shader/ | Spatial expanding ring that thins as radius grows — huge upgrade over solid `TorusMesh`. |
| **Shockwave** | Positioned Shockwave | https://godotshaders.com/shader/positioned-shockwave/ | World-anchored UV distortion ripple radiating outward from contact point. |
| **Wind / Trails** | Dynamic Wind Trail With Loops | https://godotshaders.com/shader/dynamic-wind-trail-with-loops/ | Built for `TubeTrailMesh` — looping cel wind ribbons with clean alpha taper. |
| **Aura** | Rage Aura Effect for 3D character | https://godotshaders.com/shader/rage-aura-effect-for-3d-character/ | Extrudes vertices along normals with scrolling noise for aggressive fiery anime shroud. |
| **Aura** | Pulse Aura for 3D Character | https://godotshaders.com/shader/pulse-aura-for-3d-character/ | Rhythmic pulsing Fresnel rim/shell for sustained buffs (*Rally Fever*, *Overdrive*). |
| **Lightning** | Lightning Arc Shader (Electric Arc Between Two Points) | https://godotshaders.com/shader/lightning-arc-shader/ | Procedural jagged arc + branches + end flares on a single `QuadMesh`! Zero textures. |
| **Fire** | Cartoon 3D Fire | https://godotshaders.com/shader/cartoon-3d-fire/ | Stylized cel fire with color ramp + outline + vertex wobble. |
| **Fire** | HYPER VFX Fire: Procedural Flame with Soft Burn-Out | https://godotshaders.com/shader/hyper-vfx-fire/ | Procedural flame erosion for dark-core Shadow Monarch & Meteor flames. |
| **Slash / Ribbon** | Slash Shader | https://godotshaders.com/shader/slash-shader/ | 3D arc mesh with UV noise distortion, flicker, multi-tone ramp, and dissolve wipe. |
| **Toon / Manga** | Manga Screentone Toon Shader | https://godotshaders.com/shader/manga-screentone-toon-shader/ | Halftone dots / crosshatch / ink silhouette for dramatic impact-frame moments. |
| **Void / Gravity** | Black Hole Extended | https://godotshaders.com/shader/black-hole-extended/ | Gravitational lensing + photon ring sphere — killer visual for *Zero-G Set* / *Nagi* void theme. |

### 1.3 Godot Asset Store & Engine Docs

| Resource | License | Godot | Notes |
|---|---|---|---|
| [Easy Impact Frames VFX (Vefects)](https://store.godotengine.org/asset/vefects/easy-impact-frames-vfx/) | Vefects Free EULA (commercial OK, no resale/repackaging) | **4.7+** | Native Godot 4.7+ B&W → inverted impact frame showcase with radial speed lines, lightning strike, flash, sparks, scorch marks, and screen distortion shockwaves. Study its shader/timing structure (do not redistribute pack files in mod). |
| [Godot 3D Particle Trails Docs](https://docs.godotengine.org/en/stable/tutorials/3d/particles/trails.html) | CC-BY 3.0 (Godot Docs) | 4.x | Official guide for native `GPUParticles3D` + `RibbonTrailMesh` / `TubeTrailMesh` GPU trails (Forward+ & Mobile). |

---

## 2. Anime & Action Reference Packs (Blue Lock × Solo Leveling Focus)

### 2.1 Verified Reference Articles & Talks

| Reference | Source | What to Study |
|---|---|---|
| [Maximizing the Strength of Anime for Solo Leveling](https://www.vfxvoice.com/maximizing-the-strength-of-anime-for-solo-leveling/) | VFX Voice (HTTP 200) | A-1 Pictures' hybrid 2D + CG + compositing pipeline: cel-inked silhouettes, layered volumetric purple/black Shadow Monarch smoke, mana displacement distortion, and dramatic manhwa-to-16:9 camera push-ins. |
| [The Evolution of Haikyuu's Exceptional Production: Refining Reality](https://blog.sakugabooru.com/2020/02/04/the-evolution-of-haikyuus-exceptional-production-refining-reality/) | Sakuga Blog (HTTP 200) | Production I.G's kinetic realism, anatomical smears, rapid parallax speed lines, and physical effects (floor friction dust, sweat arcs, net tension). |
| [Guilty Gear Xrd's Art Style: The X Factor Between 2D and 3D](https://gdcvault.com/play/1022302/GuiltyGearXrd-s-Art-Style-The) | GDC Vault, Junya C. Motomura (HTTP 200) | Stepped 2D-in-3D animation timing, aggressive silhouette shaping, crisp hard-edged shadows, and comic/anime impact staging inside a 3D engine. |
| [Real Time VFX — #anime tag](https://realtimevfx.com/tag/anime) | Real Time VFX (HTTP 200) | Ongoing community breakdowns of stylized anime slashes, dark flames, shockwaves, aura UV scrolling, and alpha-erosion shaders. |
| Volleyball Legends Wiki — [Styles](https://volleyball-legends.fandom.com/wiki/Styles) · [Okazu](https://volleyball-legends.fandom.com/wiki/Okazu) · [Timeskip Okazu](https://volleyball-legends.fandom.com/wiki/Timeskip_Okazu) · [Sanju](https://volleyball-legends.fandom.com/wiki/Sanju) | Fandom Wiki *(search-indexed; returned HTTP 403 to curl)* | Tiered rarity readability (Common → Rare → Legendary → Godly → Secret/Evo) and signature serve/spike VFX expectations for *Timeskip* variants. |

### 2.2 Visual Anatomy Breakdown

#### *Solo Leveling* Signature Elements (A-1 Pictures)
- **Shadow Monarch Palette:** Deep void black core (`#07040F`) wrapped in electric violet (`#7B2CFF`), neon magenta-purple (`#C84BFF`), and razor icy-blue highlights (`#5CE6FF`) — **never flat additive mush**. High-contrast *dark smoke underneath + bright rim on top* (`BLEND_MODE_MIX` dark wisps + `BLEND_MODE_ADD` edge lightning/core) makes the aura look thick and lethal even in a bright gym!
- **Luminous Eye Trails:** Thin, tapered glowing ribbon streaks (icy blue `#66E8FF`, crimson `#FF1E42`, or violet `#B44CFF`) trailing behind the player's head/eyes during sprints, jump approaches, and awakenings.
- **Lethal Impact Frames:** 1–2 frame screen inversion / hard luminance threshold (`#050508` ink + `#F5F7FF` stark white or `#FF1A3A` blood-red accent silhouette) synced with `hitstop_left` (`0.06–0.11s`) so every lethal spike registers like a dagger strike.
- **Viscous Rising Shadow Smoke & Embers:** Vertical noise-eroded ribbons + tiny upward-drifting violet/cyan embers around players and floor decals.
- **Dagger / Slash Crescents:** Curved tapered arc planes with razor-sharp inner flash, jagged dissolve wipe, and instant fade-out (`0.18–0.28s`).
- **Domain / "Arise" Floor Sigils:** Concentric crisp geometric rings + rotating rune/tick bands on the court plane beneath transformed players.

#### *Blue Lock* Signature Elements (Studio 8bit)
- **Ego Aura Color Archetypes:**
  - *Isagi (Spatial / Metavision):* Neon emerald green (`#1CFF7A`) + floating wireframe puzzle/shard geometry & cyan tactical grid lines (`#2EE8FF`).
  - *Rin (Flow / Destroyer):* Dark teal/abyssal blue (`#00A8B5` → `#042633`) swirling tendrils that invert into jagged ink silhouettes.
  - *Barou (King / Tyrant):* Crimson red (`#FF172E`) + black-rimmed branching lightning bolts.
  - *Bachira (Monster / Creative):* Acidic electric yellow (`#FFE51F`) + erratic looped motion ribbons.
  - *Nagi (Void / Genius Trap):* Monotone obsidian black (`#0B0B12`) + stark silver/white negative-space rim (`#E8F0FF`) + gravity pull rings.
- **Geometric / Tactical Vision Lines:** Perspective-warped fish-eye speed lines and faint floor grid pulses radiating from the focal player or ball contact point during *Zero-G Set* / *Conductor* / *Overdrive*.
- **Awakening Cut-In Beat:** Background momentarily desaturates (`saturation → 0.15`) + dark radial vignette tightens while only the ego aura / ball / slash stays at 100% neon saturation!

#### *Haikyuu!!* Kinetic Grounding (Production I.G)
- **Itomaki Radial Speed Lines:** Tapered black/white action lines radiating outward from the exact screen-projected contact point of a spike or block.
- **Physical Court Juice:** Expanding floor dust/pressure rings on jump-off and landing, net-level air-cone shockwaves on minus-tempo quicks, sweat/spark directional sprays biased along `ball.vel`.

#### Standard Anime Impact Timeline (Target 60 FPS)
```text
[Anticipation]    -0.12s to  0.00s : Player aura flares inward, eye trail ignites, faint FOV pull-in / darken
[Hitstop]          0.00s to  0.07s : ball.hitstop_left freezes contact; frame 1 pure-white/B&W impact threshold
[Invert / Flash]   0.02s to  0.06s : Duotone/inverted anime impact frame (accent color silhouette) + radial speed lines
[Release & Ring]   0.06s to  0.25s : Dual shockwave (thin crisp white ring + tinted chromatic ring) + slash crescent + camera shake
[Lingering Trail]  0.25s to  0.80s : Dissolving dark-core/neon ribbon trail, drifting embers, desaturation recovers smoothly
```

---

## 3. Per-Ability & Transformation Visual Blueprint Table

All recipes map directly onto existing `JVRLMod` hooks (`outline_override`, `outline_color`, `holo`, `holo_tint`, `Trail.color`, `Trail.length_seconds`, `hitstop_left`, `cam.h_offset`/`v_offset`) plus inline `Shader.new()` / procedural `MeshInstance3D` / `CanvasLayer` upgrades.

### 3.1 Active & Passive Abilities

| Ability | Tier | Inspiration Motif | Hex Palette (Core / Rim / Shadow) | Procedural Mesh / Shader Recipe | Timing & Camera Cues |
|---|---|---|---|---|---|
| **Meteor Spike** | Common *(Ball Overhaul)* | *Solo Leveling* falling comet + *Barou* strike | `#FFF2B2` / `#FF4A0A` / `#1A0406` | Flattened fiery cone shell around ball (`CylinderMesh` tapered + noise-eroded flame shader) + dark soot/ember trail + steep ground-crater shockwave ring on bounce (`on_powered_bounce`). | `hitstop_left` ≥ `0.05s`, crisp orange-white impact frame (2f), directional spark spray along `-ball.vel`, medium camera shake. |
| **Curve Spike** | Godly *(Active)* | *Blue Lock* Rin teal flow + Bachira loops | `#E0FFFF` / `#00F0FF` → `#D400FF` / `#071626` | Dual helical `TubeTrailMesh` / twisted ribbon strips spinning around the ball + cyan→magenta Fresnel gradient + 2 spiraling slash crescents at contact. | `0.05s` hitstop, curved radial speed-line spin offset, mild radial chromatic split (`0.008`), snappy camera whip. |
| **Zero-G Set** | Legendary *(Active)* | *Nagi* black-hole trap + *Blue Lock* Metavision grid | `#FFF6C2` / `#FFD54F` / `#09061A` | Subtle gravity-lensing sphere (`black-hole-extended`-style Fresnel + screen distortion) around ball + floating faint geometric floor/air grid ring + slow rising golden/violet dust motes. Keep `holo = 1.0`. | Brief subtle world desaturation (`sat 0.45`) during hang window, smooth FOV tighten (`-2°`), soft pulsing ring, snaps back to full color on hitter swing! |
| **Block Breaker** | Secret *(Active)* | *Solo Leveling* Shadow Monarch dagger thrust + *Barou* crimson lightning | `#FFFFFF` / `#FF1744` & `#9D2BFF` / `#06020E` | **Flagship anime moment:** Dark-core crimson/violet flame aura on hitter + jagged `Lightning Arc` quads shattering outward from contact point + dual expanding shockwave (sharp white ring + thick crimson ring) + dark smoke shards. | `hitstop_left` ≥ `0.09s`, full **B&W → Crimson/Violet inverted impact frame** (3f), strong radial speed lines + radial blur (`0.025`) + heavy shake (`0.15`), FOV punch (`-4°` → recover). |
| **Boom Jump** | Rare *(Active)* | *Haikyuu!!* Hinata leap + *Solo Leveling* sonic launch | `#E6FAFF` / `#38D9FF` / `#0C1B2A` | Concentric double ground blast ring under feet (`shockwave-ring-shader` style) + upward conical wind sheath + rising floor friction dust/spark column + vertical speed-line streaks on edges. | Instant upward burst (`0.00–0.22s`), upward camera v-offset kick, crisp cyan radial vignette flash. |
| **Sprint Burst** | Common *(Active)* | *Solo Leveling* stealth dash + *Haikyuu!!* speed hatch | `#D8FFE8` / `#4CFF8E` / `#081C14` | Luminous **eye-trail ribbon** behind player head (`2` thin additive quads/trails) + horizontal anime afterimage silhouettes (2–3 fading unshaded translucent ghost shells) + floor dash sparks. | Edge-only linear/radial speed lines tinted emerald/cyan while active; subtle FOV widen (`+2°`) for speed sensation. |
| **4th Touch** | Secret *(Active)* | *Solo Leveling* "Arise" shadow hand / rule-break glitch | `#FFF4CC` / `#FFB829` & `#FF1E42` / `#0C0410` | Brief **RGB glitch/split pulse** (`glitch_rgb_split` math) across screen + shattered golden/crimson rune ring expanding from the saved ball + dark-violet tether wisps snapping upward. | `0.06s` hitstop, inverted gold-on-obsidian flash (2f), sharp `4TH TOUCH!` skewed cut-in banner + medium shake. |
| **Overdrive** | Godly *(Active)* | *Solo Leveling* full mana release + *Blue Lock* Flow | `#FFFFFF` / `#B44CFF` & `#5CE6FF` / `#090314` | Persistent **layered player aura**: inner dark-violet noise-eroded flame shell (`MIX`) + outer electric-cyan/magenta Fresnel edge (`ADD`) + orbital branching lightning arcs + glowing eye trail + rotating floor sigil ring. | On trigger: 2f desaturate + high-contrast flash, radial speed lines + radial blur pulse, camera push pulse. While active: gentle chromatic edge tint (`0.003`). |
| **Rally Fever** | Uncommon *(Rally Chain)* | *Blue Lock* zone escalation + *Haikyuu!!* climax rally | `#FFF8D6` / `#FFCC29` → `#FF6D1A` / `#1E0B02` | Escalates per `cross_seq - 6`: team-wide pulsing gold floor sigil rings + rising flame embers on all teammates + net-crossing vertical wind-wall shockwaves + lengthening blazing ball ribbon. | Each net cross pulses subtle edge vignette + escalating ring radius; peak cross (≥10) flashes brief gold radial speed lines on spikes. |

### 3.2 Style Transformations

| Style Transformation | Tag Rule | Visual Archetype | Hex Palette | Persistent Character / Aura / Banner Visuals | Trigger Moment (Awakening Beat) |
|---|---|---|---|---|---|
| **Sky King** | `#Jump` / `#Spike` (×3) | *Haikyuu!!* Little Giant wings + *Solo Leveling* sky cyan-violet | `#FFFFFF` / `#D657FF` & `#45E6FF` / `#0C041B` | Swept stylized geometric wing-arc ribbons behind shoulders during jump + high-altitude cyan/violet halo ring + luminous eye trails during jump approach. | 3f white→violet/cyan impact frame, towering vertical light pillar (`CylinderMesh` fading alpha) + upward feathers/shards burst. |
| **Iron Pillar** | `#Block` (×3) | *Haikyuu!!* Date Tech Iron Wall + *Solo Leveling* knight armor aura | `#FFF4CC` / `#FFBF24` / `#16120B` | Heavy interlocking hexagonal/shield-plane aura ring orbiting waist/floor + metallic gold Fresnel outline shell + thick ground-anchor slab ripples on jump-block. | Heavy bass-like shake (`0.14`), golden fortress sigil slams onto the court floor, sharp vertical dust/spark curtain across net line. |
| **Conductor** | `#Set` (×3) | *Blue Lock* Isagi Metavision + *Oikawa* precision | `#E6FFF5` / `#2BFF9A` & `#FFD43B` / `#071A16` | Rotating geometric tactical compass/grid sigil under player (`magic_circle_lite`-style shader) + subtle cyan/emerald arc lines pulsing on every clean set. | Clean grid-ripple wave radiates across the entire court floor, crisp neon-green desaturation beat + `CONDUCTOR'S TEMPO!` banner. |
| **Guardian** | `#Defense` (×3) | *Blue Lock* Aiku/defense shield + *Solo Leveling* icy ward | `#E8FBFF` / `#2FD4FF` & `#FFE270` / `#061522` | Translucent domed Fresnel ward shimmer on dives + crisp circular teal water-ripple rings on floor saves + clean upward cyan pop-up ribbon. | Dome-shatter radial pulse around player, bright teal/gold wave cleanses vignette, low-jitter tight recovery shake. |
| **Server Specialist** | `#Serve` (×3) | *Timeskip Oikawa* Rainbow Serve + *Barou* railgun | `#FFFFFF` / `#38E8FF` → `#FF3B9A` / `#0C071A` | Iridescent spinning prism ring behind serving ball (`Curve`/railgun coil rings lined up along serve vector) + twin ground skid arcs during toss approach. | Coiled energy rings snap sequentially into the ball on contact, narrow horizontal lens-streak flash + sharp radial blur. |
| **Triple Threat** | `#Squad` (×3) | *Solo Leveling* Shadow Army sync + *Blue Lock* chemical reaction | `#FFE6EA` / `#FF2A4A` & `#FFB829` / `#0B030F` | Synchronized dark-crimson/gold **shadow tethers** (`Lightning Arc` / ribbon beams) momentarily linking all 3 teammates on awaken + matching pulsing floor sigils on all 3 players. | Simultaneous 3-pillar light eruption across all teammates, desaturate background with 3 crimson/gold silhouettes glowing, `TRIPLE THREAT!` cut-in. |
| **Timeskip Ace** | Evolved / Secret *(design doc v0.7)* | *Solo Leveling* full Shadow Monarch + *Volleyball Legends* Timeskip Secret | `#FFFFFF` / `#9A2BFF` & `#00F0FF` / `#05020B` | Permanent **black-core violet shadow flame cloak** (2-pass dark smoke + neon cyan/violet rim) + persistent icy-blue eye trails + dark monarch crown/halo ring above jump apex + jagged orbiting violet lightning bolts. | Full 4f monochrome → obsidian/violet/cyan inverted impact frame + expanding court-wide dark shockwave + giant vertical shadow pillar + lingering black embers. |

---

## 4. Top 5 Highest-Impact Upgrades for `vfx_manager.gd`

Ranked by **visual punch per line of inline GDScript** under our zero-`.pck` `override.cfg` constraint. None require external textures or `.tscn` files.

1. **Inline Screen-Space Impact Post-Process (`CanvasLayer` + `Shader.new()`)**
   - **Replaces/upgrades:** Flat radial `_flash_rect` (`GradientTexture2D`) in `_build_screen_layers()`.
   - **What it adds:** One lightweight full-screen `ColorRect` with `hint_screen_texture` driving four toggleable uniforms in a single pass:
     - `impact_strength` — hard monochrome B&W / duotone color-invert **impact frame** (1–3 frames synced to `hitstop_left`!).
     - `speedline_strength` + `speedline_center` — polar **radial speed lines** centered on `cam.unproject_position(ball.global_position)`.
     - `chromatic_strength` + `radial_blur` — outward RGB split & spike motion blur.
     - `desaturate` — *Blue Lock* / *Solo Leveling* awakening beat dimming the gym while keeping VFX punchy.
   - **Reference basis:** [Anime Style Impact Frames](https://godotshaders.com/shader/anime-style-impact-frames/), [Screen-Sampled B&W Manga Hit Impact](https://godotshaders.com/shader/screen-sampled-black-and-white-manga-hit-impact-post-process-shader/), [shizu0817/godot-shockwave-shader](https://github.com/shizu0817/godot-shockwave-shader), [caTTo1in/godot-six-layer-hitfeel](https://github.com/caTTo1in/godot-six-layer-hitfeel).

2. **Two-Pass *Solo Leveling* Shadow-Flame Player Aura & Domain Floor Sigil**
   - **Replaces/upgrades:** Single flat additive `TorusMesh` ring in `player_aura()`.
   - **What it adds:**
     - **Domain Floor Sigil:** Flat `PlaneMesh` quad with an inline procedural shader (inspired by [dimensionalmios/godot-vfx-shaders-lite](https://github.com/dimensionalmios/godot-vfx-shaders-lite) `magic_circle_lite.gdshader`) rendering rotating crisp geometric rings, tick/rune band, and pulsing inner core.
     - **Two-Pass Aura Billboard/Cylinder:** Inner dark-core smoky flame (`BLEND_MODE_MIX`, `#07040F` → deep violet/crimson) paired with an outer bright Fresnel rim shell (`BLEND_MODE_ADD`, `#C84BFF` / `#5CE6FF` / `#FF1744`). Solves the #1 reason additive VFX wash out in bright gyms!
   - **Reference basis:** [VFX Voice — Solo Leveling](https://www.vfxvoice.com/maximizing-the-strength-of-anime-for-solo-leveling/), [Rage Aura Effect for 3D character](https://godotshaders.com/shader/rage-aura-effect-for-3d-character/), [Pulse Aura for 3D Character](https://godotshaders.com/shader/pulse-aura-for-3d-character/).

3. **Procedural Shader Shockwaves, Slash Crescents & Lightning Arc Quads**
   - **Replaces/upgrades:** Solid `TorusMesh` in `_shockwave()` and tiny `BoxMesh` cubes in `_sparks()`.
   - **What it adds:**
     - **Dual Shockwave:** Thin razor-white inner ring + noise-eroded tinted outer ring (`PlaneMesh` billboard or floor-oriented quad with expanding SDF ring shader that thins smoothly to zero).
     - **3D Slash Crescent:** Curved arc strip (`ArrayMesh` or clipped torus segment) with scrolling erosion gradient aligned perpendicular to `ball.vel` on spikes.
     - **Branching Lightning Arc:** Camera-facing `QuadMesh` running an inline procedural jagged-bolt shader (for *Block Breaker*, *Overdrive*, *Triple Threat* team-link tethers, and *Barou*-style spikes).
   - **Reference basis:** [Shockwave Ring Shader](https://godotshaders.com/shader/shockwave-ring-shader/), [Lightning Arc Shader](https://godotshaders.com/shader/lightning-arc-shader/), [Slash Shader](https://godotshaders.com/shader/slash-shader/), [kai777123/godot-4-free-vfx](https://github.com/kai777123/godot-4-free-vfx).

4. **Luminous Eye Trails & Stretched Velocity Sparks**
   - **Replaces/upgrades:** Unoriented tumbling `BoxMesh` sparks in `_sparks()`.
   - **What it adds:**
     - **Eye / Head Trail:** Lightweight 6–10 segment dynamic `ImmediateMesh` / ribbon strip trailing behind the active player's head offset (`local_player.global_position + Vector3(0, 1.6, 0)`), colored by active buff/style (icy blue `#5CE6FF` for *Overdrive/Timeskip*, neon green `#1CFF7A` for *Conductor*, crimson `#FF1744` for *Block Breaker*).
     - **Velocity-Aligned Needle Sparks:** Swap `BoxMesh(0.07, 0.07, 0.07)` for thin elongated needle quads (`PARTICLE_FLAG_ALIGN_Y_TO_VELOCITY` or `QuadMesh` stretched along travel axis) so sparks read as sharp anime streaks instead of confetti cubes.
   - **Reference basis:** [Solo Leveling VFX breakdown](https://www.vfxvoice.com/maximizing-the-strength-of-anime-for-solo-leveling/), [Godot 3D Particle Trails Docs](https://docs.godotengine.org/en/stable/tutorials/3d/particles/trails.html).

5. **Dynamic FOV Punch, Directional Hit Shake & Contact-Point Timing**
   - **Replaces/upgrades:** Random uniform `h_offset`/`v_offset` shake only in `shake()` / `_tick_shake()`.
   - **What it adds:**
     - **Temporary FOV Punch:** Save base `cam.fov`, snap `-3°` to `-5°` on *Block Breaker* / *Style Transform* hitstop, spring back with `TRANS_BACK` / `EASE_OUT` (only if `camera_rig` doesn't overwrite every frame; else keep offset kick).
     - **Directional Shake:** Bias first 2 frames of shake along the screen-projected `ball.vel` vector before decaying into damped noise (feels far heavier than pure random jitter).
     - **Anticipation → Hitstop → Invert Beat:** Add a tiny `0.04s` inward contraction/darken on active triggers before the outward burst so *Solo Leveling* / *Blue Lock* moments feel explosive rather than flat.
   - **Reference basis:** [caTTo1in/godot-six-layer-hitfeel](https://github.com/caTTo1in/godot-six-layer-hitfeel), [Guilty Gear Xrd GDC Talk](https://gdcvault.com/play/1022302/GuiltyGearXrd-s-Art-Style-The).
