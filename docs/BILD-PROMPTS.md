# Bild-Prompts (Stimmungsbilder, keine Spiel-Assets)

> KI-Bilder dienen nur als Orientierung. Falls ein Bild ins Repo kommt (`docs/referenz/`), in `ENTSCHEIDUNGEN.md` unter "Assets und Herkunft" als **KI-generiert** eintragen. Nicht als Spiel-Asset verwenden.
>
> **Benutzung:**
> - Prompts sind englisch, weil Bildgeneratoren damit am besten funktionieren.
> - Zuerst **ohne HUD** generieren (Generatoren verhunzen Text und erfinden Kompass, Münzen, Fähigkeiten-Leisten). HUD-Block nur anhängen, wenn du die Oberfläche sehen willst.
> - Midjourney: Am Ende `--ar 16:9 --style raw --no` + die Wörter aus der "Avoid"-Zeile anhängen.
> - ChatGPT/Gemini/andere: Prompt komplett einfügen, die "Avoid"-Zeile mit.

## 1. Spielszene: Cleave (Wucht)

```
First-person POV screenshot from a realistic, gritty 3D melee action game. The camera is the eyes of a giant gladiator, 2.2 meters tall, looking slightly downward with a wide 95-degree field of view. The heads and bronze helmets of the surrounding enemies are clearly BELOW eye level: we look down onto them, which makes the gladiator feel huge and dominant.

Foreground: BOTH of the gladiator's hands grip the long leather-wrapped handle of a massive two-handed greatsword (a zweihander almost as long as a man), left hand near the pommel, right hand just below the crossguard. Bare, heavily muscled forearms covered in old pale scars and fresh cuts, simple leather wrist wraps, no armor on the arms. The blade is frozen mid-swing in a brutal horizontal cleave from right to left across the lower half of the frame, with heavy motion blur on the steel. The exact moment of impact: three enemy soldiers are hurled backwards off their feet, a wooden shield splinters, a thick arc of blood and sand sprays through the air, sparks burst where steel meets steel.

Enemies: 25 to 35 human soldiers of normal height in the king's colors, dark purple tunics and tarnished bronze helmets. Recruits with short swords and small round shields press in from the front and both sides. Two shield bearers with tall rectangular shields. On the left, a tight line of four spearmen with lowered spears charges straight toward the camera, one spear tip flashing with a bright golden glint. Behind the crowd, about 12 meters away on the sand, three court mages in dark purple robes hurl glowing blood-red orbs toward the viewer.

Environment: an oval Roman-style colosseum, sand floor churned and stained with blood, broken weapons and fallen bodies on the ground, two massive weathered stone pillars. In the arena wall, several small iron-barred gates and one enormous closed boss gate three times taller than the others, bound in iron and heavy chains. Above, an elevated royal box draped in purple and gold banners, where a pale, cold, crowned king sits on a throne with advisors whispering at his side. Packed stone stands with a roaring crowd, a few spectators throwing wine skins and grapes into the arena.

Lighting and mood: late afternoon sun, low and golden, long hard shadows, dust and sand particles hanging in the sunbeams, warm desaturated palette with deep crimson accents, high contrast, grim, brutal, heavy and weighty, realistic proportions and materials, cinematic, ultra-detailed, 16:9. No HUD, no UI, no text.

Avoid: one-handed sword, plate gauntlets, fantasy armor, glowing magic sword, third-person view, top-down view, isometric view, pixel art, cartoon style, minimap, compass, coins, gold counter, ability icons, health numbers.
```

## 2. Spielszene: Parade gegen die Phalanx

```
First-person POV screenshot from a realistic, gritty 3D melee action game. The camera is the eyes of a giant gladiator, 2.2 meters tall, with a wide 95-degree field of view, looking down onto the helmets of the enemies in front of him.

Foreground: BOTH hands grip the long leather-wrapped handle of a massive two-handed greatsword held diagonally across the center of the frame in a parry, blade angled up to the left. Bare, scarred, heavily muscled forearms with leather wrist wraps. At this exact moment five spear tips of a charging phalanx strike the flat of the blade at once: a huge burst of bright orange sparks, the blade bending slightly under the force, a shockwave of sand and dust blasting outward from the point of impact.

Enemies: a tight line of five spearmen in dark purple tunics and bronze helmets with small round shields, recoiling from the parry, stumbling backwards and dazed, one losing his helmet, their spears knocked upward. Behind them, more recruits with short swords and round shields rush in, and a shield bearer raises a tall rectangular shield. Far back on the sand, a court mage in a dark purple robe charges a glowing blood-red orb.

Environment: oval Roman-style colosseum, blood-stained sand, broken spears on the ground, weathered stone pillars, iron-barred gates in the arena wall and one enormous chained boss gate. In the background, the elevated royal box in purple and gold where a crowned king leans forward, angry. Packed stone stands with a roaring crowd on its feet.

Lighting and mood: late afternoon sun, golden rim light, long shadows, flying sand and dust, warm desaturated palette with crimson accents, high contrast, brutal and heavy, slight slow-motion feel, realistic proportions and materials, cinematic, ultra-detailed, 16:9. No HUD, no UI, no text.

Avoid: one-handed sword, plate gauntlets, fantasy armor, glowing magic sword, third-person view, top-down view, pixel art, cartoon style, minimap, compass, coins, ability icons.
```

## 3. Narben-Ansicht im Menü

```
Video game menu screen, realistic and gritty. Full-body 3D render of a huge, battle-worn gladiator, 2.2 meters tall, standing on a round stone pedestal in a torch-lit vaulted stone chamber beneath an arena, slightly turned so his front and one side are visible. Bare upper body, leather kilt and sandals, muscular and heavy. His body is a chronicle of defeats, covered in distinct scars, each type in its own place: many thin crisscrossing cut scars on both forearms and the backs of the hands; deep gash scars on both shoulders; round spear puncture scars on the chest and stomach; shiny burn scars on one side of the face and neck. Each scar is clearly readable. A few scars glow faintly red as if highlighted by the interface.

Interface: on the right side a minimal dark panel with a parchment texture and a thin gold border, showing a list of scars with small icons (sword, shield, spear, flame, giant fist) and a tooltip box pointing at one chest scar. At the top, a title in weathered serif capitals reading "HATRED".

Lighting and mood: warm flickering torchlight from the left, deep black shadows, dust in the air, desaturated warm palette with crimson accents, cinematic, ultra-detailed, 16:9.

Avoid: fantasy armor, cartoon style, pixel art, bright colors, modern clothing.
```

## Optional: HUD-Block (an Prompt 1 oder 2 anhängen, "No HUD" dann streichen)

```
Add a minimal, clean game HUD and nothing else: bottom left a red health bar whose last part is a darker red segment, above it a thinner crimson rage bar, below it a thin yellow stamina bar; top right a small golden laurel wreath icon that is half filled; top center the small text "WAVE 3" in weathered serif capitals; a very thin experience bar along the bottom edge of the screen; a tiny white dot as crosshair in the center. No compass, no minimap, no coins, no ability icons, no numbers.
```

## 4. Spielszene im Retro-3D-Stil (Favorit für den Stiltest)

> **Wichtigster Trick:** Generatoren liefern fast immer ein scharfes, hochaufgelöstes Bild, auch wenn "low resolution" im Prompt steht. Den echten Retro-Look bekommst du, wenn du das Ergebnis selbst nachbearbeitest: in einem Bildprogramm (z. B. GIMP oder Photopea) auf 480×270 verkleinern, dann ohne Glättung (Interpolation "Keine" / "Nächster Nachbar") wieder auf 1920×1080 vergrößern. Das ist genau das, was später der Godot-Shader im Spiel macht.
>
> Tipps: Wird das Bild 2D-Pixel-Art statt 3D, an den Anfang "low-poly 3D game render, PlayStation 1 graphics" setzen. Wird es zu modern und glatt, "1998 video game screenshot" ergänzen. Midjourney: `--ar 16:9 --style raw --no smooth, photorealistic, 2d pixel art, isometric, third person`.

```
First-person view screenshot from a late-1990s retro 3D action game with a PlayStation 1 era look, rendered at a low internal resolution of about 320x240 and upscaled with crisp, blocky pixels. Everything is a real-time 3D render with very low polygon counts: visible flat polygon facets, sharp angular silhouettes, jagged unsmoothed edges, no anti-aliasing. All textures are tiny, low-resolution and pixelated with nearest-neighbor filtering, slightly warped and wobbly on large surfaces (affine texture mapping), with subtle color dithering and a limited, slightly muddy color palette. Simple vertex lighting with hard, blocky shading, no soft shadows, no reflections. A light distance fog in dusty ochre softens the far side of the arena.

Camera: the eyes of a giant gladiator, 2.2 meters tall, wide field of view, looking slightly downward, so the blocky bronze helmets of the enemies are clearly below eye level and we look down onto their heads. He towers over everyone.

Foreground: both of the gladiator's blocky low-poly hands grip the long, leather-wrapped handle of a huge two-handed greatsword, left hand near the pommel, right hand just below the crossguard. Thick muscular forearms built from few polygons, with a pixelated skin texture showing pale scar lines and fresh red cuts, brown leather wrist wraps. The blade is a long flat slab with a grey pixel texture and dark notches, caught mid-swing in a horizontal cleave from right to left, leaving a chunky semi-transparent swing trail.

The impact moment: two enemy soldiers are knocked backwards off their feet in stiff, angular poses, a wooden shield breaks into a few large flat polygon shards, and a spray of blood made of chunky square pixel sprites flies through the air, mixed with a few bright yellow pixel sparks.

Enemies: about 20 to 30 low-poly human soldiers in the King's colors: dark purple tunics and blocky bronze helmets, simple faces painted onto the texture. Recruits with short swords and small round shields close in from the front and both sides. One shield bearer crouches behind a tall rectangular shield with a pixelated eagle emblem. On the left, a tight line of four spearmen with lowered spears charges straight toward the camera; the tip of one spear flashes with a bright golden pixel glint. About 12 meters back, three court mages in dark purple robes with angular hoods hold glowing blood-red orbs, rendered as bright pixelated sprites with a red glow.

Environment: an oval colosseum arena with a sand floor using a coarse tiled pixel texture, dark red blood stains as flat decals, broken spears and fallen low-poly bodies on the ground. Two thick eight-sided stone pillars with pixelated cracks. In the curved arena wall, several small iron-barred gates and one enormous closed gate three times taller than the others, crossed with heavy chains. High above, a royal box with flat purple and gold banners, where the King sits on a throne as a small low-poly figure with a pixelated golden crown. The packed stands are filled with a crowd made of flat 2D billboard sprites repeating in rows with raised arms; a few spectators throw small pixelated wine skins and bunches of grapes into the arena.

Lighting and mood: harsh late afternoon sun, warm orange and ochre tones with deep crimson accents, strong contrast, grim and brutal, nostalgic and violent at the same time, 16:9. No HUD, no UI, no text.

Avoid: smooth high-poly models, photorealism, realistic skin, soft shadows, ray tracing, depth of field, modern bloom, 2D pixel art illustration, isometric view, top-down view, third-person view, one-handed sword, plate gauntlets, cartoon style, minimap, compass, coins, ability icons.
```

### Optional: Retro-HUD-Block (an Prompt 4 anhängen, "No HUD" dann streichen)

```
Add a minimal retro HUD with a chunky pixel font and blocky bars, and nothing else: bottom left a red health bar whose last section is darker red, above it a thinner crimson rage bar, below it a thin yellow stamina bar; top right a small pixelated golden laurel wreath, half filled; top center "WAVE 3" in a blocky pixel font; a thin experience bar along the bottom edge; a single white pixel as crosshair in the center. No compass, no minimap, no coins, no ability icons, no numbers.
```

## 4b. Retro-3D bei Tag, überarbeitet (Stil-Begriffe vorne und hinten, kürzere Szene)

```
PSX style, PS1 graphics, 1998 video game screenshot, low poly 3D, low resolution 320x240 upscaled with hard pixels, pixelated low-res textures, no texture filtering, jagged aliased edges, color dithering, vertex lighting, distance fog, muddy limited color palette.

First-person view through the eyes of a giant gladiator who towers over everyone, looking slightly down onto the bronze helmets of his enemies in a sunlit sandy colosseum arena. Bottom of the frame: his two blocky, low-poly hands grip the leather-wrapped handle of a huge two-handed greatsword, scarred forearms with leather wrist wraps, the blade sweeping sideways through an enemy soldier, chunky pixel blood spray, a few yellow pixel sparks.

Enemies are low-poly soldiers in dark purple tunics and bronze helmets, simple pixel faces painted on. Recruits with round shields close in from both sides. On the left, a line of spearmen charges toward the camera with lowered spears, one spear tip flashing gold. In the hazy background, three hooded mages in purple robes hold glowing red orbs. Two eight-sided stone pillars, iron-barred gates in the arena wall, one giant closed gate with heavy chains. High above, a royal box with purple banners and a small crowned King. The stands are filled with a crowd of flat 2D sprites in repeating rows.

Late afternoon sun, warm ochre and dusty orange, deep crimson accents, light haze fog in the distance, gritty and brutal. Authentic late-90s console 3D graphics, rough and pixelated, 16:9. No HUD, no text.

Avoid: clean modern low poly, smooth shading, high resolution, sharp crisp render, voxels, cubes, Minecraft style, Roblox style, cartoon style, 2D pixel art illustration, photorealism, third-person view, top-down view, one-handed sword.
```

## 5. Retro-3D bei Nacht (Variante Tageszeit)

```
First-person screenshot from a lo-fi retro 3D action game with late-1990s console graphics, rendered at a very low resolution of about 480x270 and upscaled with hard nearest-neighbor pixels, so the whole image is visibly pixelated. Strong ordered Bayer dithering replaces smooth gradients, the color palette is reduced and desaturated, and a fine film grain covers everything. Low-poly models with small hand-painted pixel textures; faces and armor details are painted into the textures, not modeled.

Scene: a colosseum arena at night, lit only by burning torches on the arena wall and a ring of iron fire baskets on the sand. The far side of the arena disappears into deep black darkness and thick smoky fog; the area close to the viewer is clearly lit by warm orange firelight. Very high contrast: pitch-black shadows, harsh light, glowing highlights.

Camera: the eyes of a giant gladiator, 2.2 meters tall, looking slightly down onto the bronze helmets of the enemies. Foreground: both blocky hands grip the leather-wrapped handle of a huge two-handed greatsword; muscular forearms with pixel-texture scars and leather wraps catch the torchlight. The dark, notched blade reflects a hard orange glint.

Enemies emerge from the darkness: low-poly soldiers in dark purple tunics and bronze helmets, faces half in shadow, only their edges lit by fire. In front, a recruit raises a short sword; the edge of his blade flashes with a bright golden glint. On the left, a line of spearmen charges out of the fog with lowered spears, their spear tips glowing gold. In the dark background, three hooded mages are visible only through the blood-red glow of the orbs in their hands, which lights their faces from below. Pixelated blood splatter on the sand in the foreground.

Background: barely visible in the darkness, an enormous closed gate crossed with heavy chains. High above, the royal box lit by fire bowls, where the King sits as a dark silhouette whose golden crown catches the light. The stands are a black mass with only a few torch-lit faces and raised arms.

Mood: oppressive, brutal and eerie, deep blacks, warm orange firelight, gold and blood red as the only saturated colors, 16:9. No HUD, no UI, no text.

Avoid: daylight, bright clean lighting, smooth high-poly models, photorealism, sharp high-resolution render, voxel cubes, Minecraft style, cartoon style, 2D pixel art illustration, isometric view, third-person view, one-handed sword, minimap, compass, coins.
```
