# 提示词

> 每张图一条完整提示词，整段复制给 imagegen 即可。风格与验收见 [style-guide.md](style-guide.md)，素材清单见 [asset-list.md](asset-list.md)。

## 0. 用法

- 提示词用英文写（imagegen 对英文的遵从度更稳），说明用中文。
- 每张图先出 2–4 张候选，挑一张最好的，按 style-guide 4.4 裁切缩放，存成清单里的 id。
- **人物外貌段（第 1 节）在所有出现该人物的提示词里一字不改地复用。** 改了外貌，就必须同时改所有用到它的提示词，并重出这些图。
- 下文每条提示词都由固定段拼成：风格段、无字段、构图段（场景或头像），加上这张图自己的内容。固定段原文也在第 1 节，便于核对。
- 不要往提示词里加任何游戏名、在世画家的名字。
- 出来的图里有任何像字的东西，就重出，不要修图补救（style-guide 9.1-1）。

## 1. 固定段

### 1.1 风格段 STYLE

```
Thick impasto oil painting on rough canvas. Coarse, clearly visible brushstrokes and palette-knife marks, paint texture readable at full size. Expressionist distortion of form and colour. Dirty, dense shadows that mix deep green, violet and brown instead of black; muted earthy midtones of mud grey, moss grey and ochre; only one or two small areas of harsh, glaring colour. Gritty, melancholic, quietly absurd mood. Not photorealistic, not anime, not cel-shaded, not 3D render, not watercolour, no smooth digital airbrush, no clean line art.
```

### 1.2 无字段 NOTEXT

```
Absolutely no text anywhere in the image: no letters, no Chinese characters, no numbers, no symbols, no runes, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no logos, no signature, no watermark. Every sign, paper, stone, board and coin is completely blank. No border, no frame, no user interface, no panels.
```

### 1.3 场景构图段 SCENE

```
Wide landscape composition, eye-level view, as if standing at the roadside. Keep every figure, every face, the brightest light and every key object inside the left 55% of the image. The right 40% of the image must be a quiet, darker, low-detail area (sky, ground, wall, water or shadow) with no faces and no bright light, because an interface panel will cover it. Leave about 8% calm empty margin at the top and at the bottom. Figures are small in the frame, under 40% of the image height, recognisable by body shape, clothing colour and the objects they carry.
```

### 1.4 头像构图段 PORTRAIT

```
Head-and-shoulders oil portrait, vertical format. Three-quarter view, the face turned toward the left side of the frame. Top of the head about 8% below the top edge, eyes at about 38% of the image height, cropped at the chest; the lower part of the canvas continues the clothing. Strong hard light from one side only (the left), the other side of the face sinking into the background. Opaque, mottled, dark painted background with no environment and no objects. Calm, serious, slightly guarded expression; mouth closed; no smile, no tears, no pose.
```

### 1.5 四个主要人物（固定外貌）

**你（主角）**：小传没写外貌和性别，这里定为四十出头的男人。理由见报告。主色灰蓝。

```
a gaunt man in his early forties, of medium height, with a long narrow face, hollow cheeks, heavy-lidded tired eyes that look slightly away, a few days of grey-flecked stubble, shoulder-length black hair streaked with grey tied loosely at the nape, a thin mouth turned down at the corners, his head tilted a little as if listening; he wears a faded indigo quilted short jacket over a dirty brown long cotton robe, a frayed grey-blue scarf wound twice around his neck, and a rolled bedding pack strapped across his back
```

**瓦妮**：佣兵，前排，最壮，三十来岁。主色锈红。

```
a big, broad-shouldered woman in her thirties, the tallest and heaviest of the group, with a square jaw, sun-darkened weathered skin, a nose that was once broken, a thin old scar cutting through her left eyebrow, and short, roughly hacked dark brown hair; she wears a rust-red quilted padded coat under a scuffed dark leather jerkin, thick cloth wraps on both forearms, a heavy broad single-edged chopping blade in a plain wooden sheath on her left hip, and a leather coin purse with two separate pouches tied to her belt
```

**埃德蒙修士**：治伤，身板薄，五十岁上下，北边修院长大，账打成绳结。主色灰青。

```
a thin, tall, slightly stooped man of about fifty, with a long narrow pale face, a high bony nose, deep-set pale grey eyes, a shaved head with grey stubble growing back, grey stubble on his jaw and hollow cheeks; he wears a coarse undyed grey-brown wool habit with the hood down on his shoulders and a plain rope belt, a long black cord tied with many small knots wound around his left wrist and forearm, and a small worn stone mortar in a cloth pouch at his side; his fingertips are stained green-brown by herbs
```

**小柯**：十四岁扒手，最单薄，会捅，怀里藏着秤砣。主色芥黄。

```
a small, skinny fourteen-year-old boy, the smallest and thinnest of the group, with a sharp narrow face, hollow cheeks, large wary dark eyes, messy unevenly cut black hair falling over his forehead and a small chipped front tooth; he wears a dirty mustard-yellow patched jacket far too big for him, its oversized sleeves hanging past his hands, a rope for a belt, bare shins and worn straw sandals, with a short thin awl-like blade tucked in the rope belt; one hand is pressed flat against his chest, where something is hidden
```

### 1.6 其他人物（P1 头像和个别场景用）

**疤脸**：「脸上有道疤，说话前先数人。」老秤养大的孩子，占着渡船。

```
a heavyset man in his mid-thirties with a long pale scar running from his right temple down across his cheek to the jaw, close-cropped dark hair, wind-burned skin and small watchful eyes that seem to be counting the people in front of him; he wears a dark tar-stained oilcloth coat over a sleeveless boatman's tunic, has thick bare forearms, and holds a heavy iron sledgehammer
```

**驿站老板娘**

```
a sturdy woman in her late forties with a round face, ruddy cheeks and shrewd eyes, her hair pinned up under a dark head cloth, sleeves tied back with a cord, a stained apron over a dull brown dress
```

**老秤**：驿路上替人作证的老头，死在驿站后屋。

```
a very old, very thin man with a sparse white beard, sunken cheeks, deeply lined skin and half-closed cloudy eyes, wearing a worn grey padded robe
```

**阿满**：老秤的妹妹，北岸替人作证。

```
an old woman in her seventies with a long face and deep lines like her late brother, white hair in a tight bun under a pale head cloth, a straight back, a plain dark robe, and a calm, hard, attentive gaze
```

**麻七**：十年前和主角一起作假证，如今是疤脸的刀手。

```
a wiry man in his forties with a pockmarked face, a sly half-grin missing one canine tooth, greasy hair tied back with a rag, wearing a dark tar-stained oilcloth coat with a short knife at his belt
```

## 2. P0

### 2.1 `title_bg` 标题

原图 1536×1024，**裁切偏下**：上去 40、下去 120。左上大片暗天留给游戏名，右侧留给菜单。

```
Thick impasto oil painting on rough canvas. Coarse, clearly visible brushstrokes and palette-knife marks, paint texture readable at full size. Expressionist distortion of form and colour. Dirty, dense shadows that mix deep green, violet and brown instead of black; muted earthy midtones of mud grey, moss grey and ochre; only one or two small areas of harsh, glaring colour. Gritty, melancholic, quietly absurd mood. Not photorealistic, not anime, not cel-shaded, not 3D render, not watercolour, no smooth digital airbrush, no clean line art.

Absolutely no text anywhere in the image: no letters, no Chinese characters, no numbers, no symbols, no runes, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no logos, no signature, no watermark. Every sign, paper, stone, board and coin is completely blank. No border, no frame, no user interface, no panels.

Wide landscape composition, eye-level view, as if standing at the roadside. Keep every figure, every face, the brightest light and every key object inside the left 55% of the image. The right 40% of the image must be a quiet, darker, low-detail area (sky, ground, wall, water or shadow) with no faces and no bright light, because an interface panel will cover it. Leave about 8% calm empty margin at the top and at the bottom. Figures are small in the frame, under 40% of the image height, recognisable by body shape, clothing colour and the objects they carry.

Title image. Dusk on a wide, slow, grey-green river plain. A muddy road runs from the lower-left foreground toward the river in the middle distance, where a single heavy flat ferry boat waits at a wooden jetty. Four small travellers walk away from the viewer along the road, seen from behind, in the lower-left third of the image, small in the frame:
- a gaunt man in his early forties, of medium height, with a long narrow face, hollow cheeks, heavy-lidded tired eyes that look slightly away, a few days of grey-flecked stubble, shoulder-length black hair streaked with grey tied loosely at the nape, a thin mouth turned down at the corners, his head tilted a little as if listening; he wears a faded indigo quilted short jacket over a dirty brown long cotton robe, a frayed grey-blue scarf wound twice around his neck, and a rolled bedding pack strapped across his back
- a big, broad-shouldered woman in her thirties, the tallest and heaviest of the group, with a square jaw, sun-darkened weathered skin, a nose that was once broken, a thin old scar cutting through her left eyebrow, and short, roughly hacked dark brown hair; she wears a rust-red quilted padded coat under a scuffed dark leather jerkin, thick cloth wraps on both forearms, a heavy broad single-edged chopping blade in a plain wooden sheath on her left hip, and a leather coin purse with two separate pouches tied to her belt
- a thin, tall, slightly stooped man of about fifty, with a long narrow pale face, a high bony nose, deep-set pale grey eyes, a shaved head with grey stubble growing back, grey stubble on his jaw and hollow cheeks; he wears a coarse undyed grey-brown wool habit with the hood down on his shoulders and a plain rope belt, a long black cord tied with many small knots wound around his left wrist and forearm, and a small worn stone mortar in a cloth pouch at his side; his fingertips are stained green-brown by herbs
- a small, skinny fourteen-year-old boy, the smallest and thinnest of the group, with a sharp narrow face, hollow cheeks, large wary dark eyes, messy unevenly cut black hair falling over his forehead and a small chipped front tooth; he wears a dirty mustard-yellow patched jacket far too big for him, its oversized sleeves hanging past his hands, a rope for a belt, bare shins and worn straw sandals, with a short thin awl-like blade tucked in the rope belt; one hand is pressed flat against his chest, where something is hidden
Above them, the upper-left 40% is a heavy, dark, bruised sky of violet, green-grey and brown clouds with little detail, kept calm and empty. One glaring accent: a thin hard line of fire-orange sunset low on the horizon, at the left half only. The right 40% of the image is dark empty riverbank and dim sky, low detail.
```

### 2.2 `scene_inn` 驿站

原图 1536×1024，居中裁切。

```
Thick impasto oil painting on rough canvas. Coarse, clearly visible brushstrokes and palette-knife marks, paint texture readable at full size. Expressionist distortion of form and colour. Dirty, dense shadows that mix deep green, violet and brown instead of black; muted earthy midtones of mud grey, moss grey and ochre; only one or two small areas of harsh, glaring colour. Gritty, melancholic, quietly absurd mood. Not photorealistic, not anime, not cel-shaded, not 3D render, not watercolour, no smooth digital airbrush, no clean line art.

Absolutely no text anywhere in the image: no letters, no Chinese characters, no numbers, no symbols, no runes, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no logos, no signature, no watermark. Every sign, paper, stone, board and coin is completely blank. No border, no frame, no user interface, no panels.

Wide landscape composition, eye-level view, as if standing at the roadside. Keep every figure, every face, the brightest light and every key object inside the left 55% of the image. The right 40% of the image must be a quiet, darker, low-detail area (sky, ground, wall, water or shadow) with no faces and no bright light, because an interface panel will cover it. Leave about 8% calm empty margin at the top and at the bottom. Figures are small in the frame, under 40% of the image height, recognisable by body shape, clothing colour and the objects they carry.

Interior of an old roadside post-house on a grey overcast morning. On the left, a rough earthen wall covered with dozens of small blank white paper slips nailed up in uneven rows, some curling and yellowed, every one of them completely blank. In front of the wall stands the innkeeper, pressing a nail into one blank slip with her thumb: a sturdy woman in her late forties with a round face, ruddy cheeks and shrewd eyes, her hair pinned up under a dark head cloth, sleeves tied back with a cord, a stained apron over a dull brown dress. A single oil lamp burns on a heavy wooden table at left-center, the one glaring fire-orange accent in the room; the blank slips nearest the lamp catch a bone-white highlight. Through an open doorway at left, a wooden signboard hangs outside, painted only with a crude simple picture of a pillow and nothing else. Cold grey daylight from the doorway, dirty green-brown shadows in the corners. The right 40% of the image is a dim plain timber wall, a bench and shadowed earthen floor, low detail.
```

### 2.3 `scene_road` 路上与泥沟

原图 1536×1024，居中裁切。不画人物，好让午后歇脚和泥沟伏击共用。

```
Thick impasto oil painting on rough canvas. Coarse, clearly visible brushstrokes and palette-knife marks, paint texture readable at full size. Expressionist distortion of form and colour. Dirty, dense shadows that mix deep green, violet and brown instead of black; muted earthy midtones of mud grey, moss grey and ochre; only one or two small areas of harsh, glaring colour. Gritty, melancholic, quietly absurd mood. Not photorealistic, not anime, not cel-shaded, not 3D render, not watercolour, no smooth digital airbrush, no clean line art.

Absolutely no text anywhere in the image: no letters, no Chinese characters, no numbers, no symbols, no runes, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no logos, no signature, no watermark. Every sign, paper, stone, board and coin is completely blank. No border, no frame, no user interface, no panels.

Wide landscape composition, eye-level view, as if standing at the roadside. Keep every figure, every face, the brightest light and every key object inside the left 55% of the image. The right 40% of the image must be a quiet, darker, low-detail area (sky, ground, wall, water or shadow) with no faces and no bright light, because an interface panel will cover it. Leave about 8% calm empty margin at the top and at the bottom. Figures are small in the frame, under 40% of the image height, recognisable by body shape, clothing colour and the objects they carry.

A muddy sunken gully road between low eroded earth banks under a heavy overcast sky, no people. At left-center the road forks; at the fork stands a leaning wooden signpost with three arms, every board completely blank and bleached bone-white, the one glaring highlight of the image. Deep cart ruts and puddles reflecting the grey sky, dead brown reeds, tangled roots hanging from the banks, a cold wind bending the grass. Dirty dense shadows of green, violet and brown under the banks, where someone could hide. The right 40% of the image is the muddy road receding into a dull grey-brown bank and mist, low detail.
```

### 2.4 `scene_campfire` 篝火

原图 1536×1024，居中裁切。两夜共用。**建议最先出这一张**来定风格。

```
Thick impasto oil painting on rough canvas. Coarse, clearly visible brushstrokes and palette-knife marks, paint texture readable at full size. Expressionist distortion of form and colour. Dirty, dense shadows that mix deep green, violet and brown instead of black; muted earthy midtones of mud grey, moss grey and ochre; only one or two small areas of harsh, glaring colour. Gritty, melancholic, quietly absurd mood. Not photorealistic, not anime, not cel-shaded, not 3D render, not watercolour, no smooth digital airbrush, no clean line art.

Absolutely no text anywhere in the image: no letters, no Chinese characters, no numbers, no symbols, no runes, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no logos, no signature, no watermark. Every sign, paper, stone, board and coin is completely blank. No border, no frame, no user interface, no panels.

Wide landscape composition, eye-level view, as if standing at the roadside. Keep every figure, every face, the brightest light and every key object inside the left 55% of the image. The right 40% of the image must be a quiet, darker, low-detail area (sky, ground, wall, water or shadow) with no faces and no bright light, because an interface panel will cover it. Leave about 8% calm empty margin at the top and at the bottom. Figures are small in the frame, under 40% of the image height, recognisable by body shape, clothing colour and the objects they carry.

Night in open country. A small campfire burns on bare ground at left-center, the only light source in the image, a glaring fire-orange core with sparks. Four travellers sit around the fire, small in the frame, lit hard from below, their backs and far sides sinking into darkness:
- a gaunt man in his early forties, of medium height, with a long narrow face, hollow cheeks, heavy-lidded tired eyes that look slightly away, a few days of grey-flecked stubble, shoulder-length black hair streaked with grey tied loosely at the nape, a thin mouth turned down at the corners, his head tilted a little as if listening; he wears a faded indigo quilted short jacket over a dirty brown long cotton robe, a frayed grey-blue scarf wound twice around his neck, and a rolled bedding pack strapped across his back, sitting on the near side, seen partly from behind
- a big, broad-shouldered woman in her thirties, the tallest and heaviest of the group, with a square jaw, sun-darkened weathered skin, a nose that was once broken, a thin old scar cutting through her left eyebrow, and short, roughly hacked dark brown hair; she wears a rust-red quilted padded coat under a scuffed dark leather jerkin, thick cloth wraps on both forearms, a heavy broad single-edged chopping blade in a plain wooden sheath on her left hip, and a leather coin purse with two separate pouches tied to her belt, sitting closest to the darkness with the blade across her knees
- a thin, tall, slightly stooped man of about fifty, with a long narrow pale face, a high bony nose, deep-set pale grey eyes, a shaved head with grey stubble growing back, grey stubble on his jaw and hollow cheeks; he wears a coarse undyed grey-brown wool habit with the hood down on his shoulders and a plain rope belt, a long black cord tied with many small knots wound around his left wrist and forearm, and a small worn stone mortar in a cloth pouch at his side; his fingertips are stained green-brown by herbs, sitting upright, working the knots of his cord
- a small, skinny fourteen-year-old boy, the smallest and thinnest of the group, with a sharp narrow face, hollow cheeks, large wary dark eyes, messy unevenly cut black hair falling over his forehead and a small chipped front tooth; he wears a dirty mustard-yellow patched jacket far too big for him, its oversized sleeves hanging past his hands, a rope for a belt, bare shins and worn straw sandals, with a short thin awl-like blade tucked in the rope belt; one hand is pressed flat against his chest, where something is hidden, curled up between the big woman and the fire
Their faces are only a few rough strokes, recognisable by body shape, clothing colour and objects. Around them a deep dirty darkness of green, violet and brown, faint silhouettes of scrub and a single boulder. The right 40% of the image is almost dark: only faint ground, a few drifting embers and night sky, low detail.
```

### 2.5 `scene_slope` 石坡

原图 1536×1024，居中裁切。

```
Thick impasto oil painting on rough canvas. Coarse, clearly visible brushstrokes and palette-knife marks, paint texture readable at full size. Expressionist distortion of form and colour. Dirty, dense shadows that mix deep green, violet and brown instead of black; muted earthy midtones of mud grey, moss grey and ochre; only one or two small areas of harsh, glaring colour. Gritty, melancholic, quietly absurd mood. Not photorealistic, not anime, not cel-shaded, not 3D render, not watercolour, no smooth digital airbrush, no clean line art.

Absolutely no text anywhere in the image: no letters, no Chinese characters, no numbers, no symbols, no runes, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no logos, no signature, no watermark. Every sign, paper, stone, board and coin is completely blank. No border, no frame, no user interface, no panels.

Wide landscape composition, eye-level view, as if standing at the roadside. Keep every figure, every face, the brightest light and every key object inside the left 55% of the image. The right 40% of the image must be a quiet, darker, low-detail area (sky, ground, wall, water or shadow) with no faces and no bright light, because an interface panel will cover it. Leave about 8% calm empty margin at the top and at the bottom. Figures are small in the frame, under 40% of the image height, recognisable by body shape, clothing colour and the objects they carry.

A bleak hillside on an overcast afternoon. A narrow stony path climbs from the lower-left toward the upper-left. Along the slope stands a row of weathered upright grave stones of different heights, their faces worn completely smooth and blank, no carving of any kind; the nearest stone catches a bone-white highlight. At the very top of the slope, small dark silhouettes of three archers stand against a sickly pale yellow-green strip of sky. Halfway up, a tiny figure of a woman in a dark head cloth kneels before one of the blank stones. Sparse dry grass, scattered rocks, wind. The right 40% of the image is bare grey slope falling away into fog, low detail.
```

### 2.6 `scene_ferry` 渡口

原图 1536×1024，居中裁切。

```
Thick impasto oil painting on rough canvas. Coarse, clearly visible brushstrokes and palette-knife marks, paint texture readable at full size. Expressionist distortion of form and colour. Dirty, dense shadows that mix deep green, violet and brown instead of black; muted earthy midtones of mud grey, moss grey and ochre; only one or two small areas of harsh, glaring colour. Gritty, melancholic, quietly absurd mood. Not photorealistic, not anime, not cel-shaded, not 3D render, not watercolour, no smooth digital airbrush, no clean line art.

Absolutely no text anywhere in the image: no letters, no Chinese characters, no numbers, no symbols, no runes, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no logos, no signature, no watermark. Every sign, paper, stone, board and coin is completely blank. No border, no frame, no user interface, no panels.

Wide landscape composition, eye-level view, as if standing at the roadside. Keep every figure, every face, the brightest light and every key object inside the left 55% of the image. The right 40% of the image must be a quiet, darker, low-detail area (sky, ground, wall, water or shadow) with no faces and no bright light, because an interface panel will cover it. Leave about 8% calm empty margin at the top and at the bottom. Figures are small in the frame, under 40% of the image height, recognisable by body shape, clothing colour and the objects they carry.

Dusk at a wide, slow, grey-green river. On the left, a rough wooden jetty with one heavy flat-bottomed ferry boat moored by thick ropes. Standing on the boat, facing the viewer, a hammer hanging from one hand: a heavyset man in his mid-thirties with a long pale scar running from his right temple down across his cheek to the jaw, close-cropped dark hair, wind-burned skin and small watchful eyes that seem to be counting the people in front of him; he wears a dark tar-stained oilcloth coat over a sleeveless boatman's tunic, has thick bare forearms, and holds a heavy iron sledgehammer. Two or three dark, heavy boatmen with hook poles stand behind him. The low sun is behind the boat, backlighting the figures: glaring cold-cyan and fire-orange reflections break on the water at left-center. On the far bank, faint tiny silhouettes of people waiting. Mud, rope, tar-black wood. The right 40% of the image is open dark water and the far bank in shadow, low detail.
```

### 2.7 `scene_end_shore` 结尾·北岸

原图 1536×1024，居中裁切。所有过了河的结尾共用；程序按结局叠色。

```
Thick impasto oil painting on rough canvas. Coarse, clearly visible brushstrokes and palette-knife marks, paint texture readable at full size. Expressionist distortion of form and colour. Dirty, dense shadows that mix deep green, violet and brown instead of black; muted earthy midtones of mud grey, moss grey and ochre; only one or two small areas of harsh, glaring colour. Gritty, melancholic, quietly absurd mood. Not photorealistic, not anime, not cel-shaded, not 3D render, not watercolour, no smooth digital airbrush, no clean line art.

Absolutely no text anywhere in the image: no letters, no Chinese characters, no numbers, no symbols, no runes, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no logos, no signature, no watermark. Every sign, paper, stone, board and coin is completely blank. No border, no frame, no user interface, no panels.

Wide landscape composition, eye-level view, as if standing at the roadside. Keep every figure, every face, the brightest light and every key object inside the left 55% of the image. The right 40% of the image must be a quiet, darker, low-detail area (sky, ground, wall, water or shadow) with no faces and no bright light, because an interface panel will cover it. Leave about 8% calm empty margin at the top and at the bottom. Figures are small in the frame, under 40% of the image height, recognisable by body shape, clothing colour and the objects they carry.

Early morning on the north bank of a wide river, cold pale light. At left, a muddy landing where a heavy flat ferry boat has just pulled in, ropes slack in the water. On the bank stands an old woman, waiting, hands folded, seen at a small size: an old woman in her seventies with a long face and deep lines like her late brother, white hair in a tight bun under a pale head cloth, a straight back, a plain dark robe, and a calm, hard, attentive gaze. Behind her, a low dry-stone wall and, on a distant hill, the dark shape of a monastery with a plain arched gate, no inscriptions. Cold cyan light on the water and on the wet mud, a single bone-white highlight on the old woman's head cloth. Thin mist over the river. The right 40% of the image is river mist and pale water, low detail.
```

### 2.8 `portrait_you` 你

原图 1024×1536，按 style-guide 4.4 裁成 1024×1280 再缩到 768×960。

```
Thick impasto oil painting on rough canvas. Coarse, clearly visible brushstrokes and palette-knife marks, paint texture readable at full size. Expressionist distortion of form and colour. Dirty, dense shadows that mix deep green, violet and brown instead of black; muted earthy midtones of mud grey, moss grey and ochre; only one or two small areas of harsh, glaring colour. Gritty, melancholic, quietly absurd mood. Not photorealistic, not anime, not cel-shaded, not 3D render, not watercolour, no smooth digital airbrush, no clean line art.

Absolutely no text anywhere in the image: no letters, no Chinese characters, no numbers, no symbols, no runes, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no logos, no signature, no watermark. Every sign, paper, stone, board and coin is completely blank. No border, no frame, no user interface, no panels.

Head-and-shoulders oil portrait, vertical format. Three-quarter view, the face turned toward the left side of the frame. Top of the head about 8% below the top edge, eyes at about 38% of the image height, cropped at the chest; the lower part of the canvas continues the clothing. Strong hard light from one side only (the left), the other side of the face sinking into the background. Opaque, mottled, dark painted background with no environment and no objects. Calm, serious, slightly guarded expression; mouth closed; no smile, no tears, no pose.

Subject: a gaunt man in his early forties, of medium height, with a long narrow face, hollow cheeks, heavy-lidded tired eyes that look slightly away, a few days of grey-flecked stubble, shoulder-length black hair streaked with grey tied loosely at the nape, a thin mouth turned down at the corners, his head tilted a little as if listening; he wears a faded indigo quilted short jacket over a dirty brown long cotton robe, a frayed grey-blue scarf wound twice around his neck, and a rolled bedding pack strapped across his back
Visible in frame: the frayed grey-blue scarf around his neck and the strap of the bedding pack over one shoulder.
Light: hard cold grey-blue light from the left, with a faint touch of fire-orange on the cheekbone. Background: dark slate blue-grey, mottled with green and violet.
```

### 2.9 `portrait_vani` 瓦妮

```
Thick impasto oil painting on rough canvas. Coarse, clearly visible brushstrokes and palette-knife marks, paint texture readable at full size. Expressionist distortion of form and colour. Dirty, dense shadows that mix deep green, violet and brown instead of black; muted earthy midtones of mud grey, moss grey and ochre; only one or two small areas of harsh, glaring colour. Gritty, melancholic, quietly absurd mood. Not photorealistic, not anime, not cel-shaded, not 3D render, not watercolour, no smooth digital airbrush, no clean line art.

Absolutely no text anywhere in the image: no letters, no Chinese characters, no numbers, no symbols, no runes, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no logos, no signature, no watermark. Every sign, paper, stone, board and coin is completely blank. No border, no frame, no user interface, no panels.

Head-and-shoulders oil portrait, vertical format. Three-quarter view, the face turned toward the left side of the frame. Top of the head about 8% below the top edge, eyes at about 38% of the image height, cropped at the chest; the lower part of the canvas continues the clothing. Strong hard light from one side only (the left), the other side of the face sinking into the background. Opaque, mottled, dark painted background with no environment and no objects. Calm, serious, slightly guarded expression; mouth closed; no smile, no tears, no pose.

Subject: a big, broad-shouldered woman in her thirties, the tallest and heaviest of the group, with a square jaw, sun-darkened weathered skin, a nose that was once broken, a thin old scar cutting through her left eyebrow, and short, roughly hacked dark brown hair; she wears a rust-red quilted padded coat under a scuffed dark leather jerkin, thick cloth wraps on both forearms, a heavy broad single-edged chopping blade in a plain wooden sheath on her left hip, and a leather coin purse with two separate pouches tied to her belt
Visible in frame: the scar through her left eyebrow, the broken nose, the leather jerkin over the rust-red coat, and the wooden hilt of her blade rising at the lower edge of the frame.
Light: hard fire-orange light from the left. Background: dark rust brown, mottled with deep red and green-black.
```

### 2.10 `portrait_monk` 埃德蒙修士

```
Thick impasto oil painting on rough canvas. Coarse, clearly visible brushstrokes and palette-knife marks, paint texture readable at full size. Expressionist distortion of form and colour. Dirty, dense shadows that mix deep green, violet and brown instead of black; muted earthy midtones of mud grey, moss grey and ochre; only one or two small areas of harsh, glaring colour. Gritty, melancholic, quietly absurd mood. Not photorealistic, not anime, not cel-shaded, not 3D render, not watercolour, no smooth digital airbrush, no clean line art.

Absolutely no text anywhere in the image: no letters, no Chinese characters, no numbers, no symbols, no runes, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no logos, no signature, no watermark. Every sign, paper, stone, board and coin is completely blank. No border, no frame, no user interface, no panels.

Head-and-shoulders oil portrait, vertical format. Three-quarter view, the face turned toward the left side of the frame. Top of the head about 8% below the top edge, eyes at about 38% of the image height, cropped at the chest; the lower part of the canvas continues the clothing. Strong hard light from one side only (the left), the other side of the face sinking into the background. Opaque, mottled, dark painted background with no environment and no objects. Calm, serious, slightly guarded expression; mouth closed; no smile, no tears, no pose.

Subject: a thin, tall, slightly stooped man of about fifty, with a long narrow pale face, a high bony nose, deep-set pale grey eyes, a shaved head with grey stubble growing back, grey stubble on his jaw and hollow cheeks; he wears a coarse undyed grey-brown wool habit with the hood down on his shoulders and a plain rope belt, a long black cord tied with many small knots wound around his left wrist and forearm, and a small worn stone mortar in a cloth pouch at his side; his fingertips are stained green-brown by herbs
Visible in frame: his left hand raised near his chest, so the knotted black cord wound around the wrist is clearly visible.
Light: hard pale grey-green light from the left, cold. Background: dark teal-grey, mottled with brown and violet.
```

### 2.11 `portrait_kid` 小柯

```
Thick impasto oil painting on rough canvas. Coarse, clearly visible brushstrokes and palette-knife marks, paint texture readable at full size. Expressionist distortion of form and colour. Dirty, dense shadows that mix deep green, violet and brown instead of black; muted earthy midtones of mud grey, moss grey and ochre; only one or two small areas of harsh, glaring colour. Gritty, melancholic, quietly absurd mood. Not photorealistic, not anime, not cel-shaded, not 3D render, not watercolour, no smooth digital airbrush, no clean line art.

Absolutely no text anywhere in the image: no letters, no Chinese characters, no numbers, no symbols, no runes, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no logos, no signature, no watermark. Every sign, paper, stone, board and coin is completely blank. No border, no frame, no user interface, no panels.

Head-and-shoulders oil portrait, vertical format. Three-quarter view, the face turned toward the left side of the frame. Top of the head about 8% below the top edge, eyes at about 38% of the image height, cropped at the chest; the lower part of the canvas continues the clothing. Strong hard light from one side only (the left), the other side of the face sinking into the background. Opaque, mottled, dark painted background with no environment and no objects. Calm, serious, slightly guarded expression; mouth closed; no smile, no tears, no pose.

Subject: a small, skinny fourteen-year-old boy, the smallest and thinnest of the group, with a sharp narrow face, hollow cheeks, large wary dark eyes, messy unevenly cut black hair falling over his forehead and a small chipped front tooth; he wears a dirty mustard-yellow patched jacket far too big for him, its oversized sleeves hanging past his hands, a rope for a belt, bare shins and worn straw sandals, with a short thin awl-like blade tucked in the rope belt; one hand is pressed flat against his chest, where something is hidden
Visible in frame: one hand, half hidden in an oversized mustard-yellow sleeve, pressed flat against his chest at the lower edge of the frame.
Light: hard sickly mustard-yellow light from the left. Background: dark olive brown, mottled with green-black and violet.
```

### 2.12 `ui_panel_bg` 对白长条底

原图 1024×1536，缩放裁到 750×1080。必须很暗、很平，盖上文字后仍然好读。

```
Thick impasto oil painting on rough canvas. Coarse, clearly visible brushstrokes and palette-knife marks, paint texture readable at full size. Expressionist distortion of form and colour. Dirty, dense shadows that mix deep green, violet and brown instead of black; muted earthy midtones of mud grey, moss grey and ochre; only one or two small areas of harsh, glaring colour. Gritty, melancholic, quietly absurd mood. Not photorealistic, not anime, not cel-shaded, not 3D render, not watercolour, no smooth digital airbrush, no clean line art.

Absolutely no text anywhere in the image: no letters, no Chinese characters, no numbers, no symbols, no runes, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no logos, no signature, no watermark. Every sign, paper, stone, board and coin is completely blank. No border, no frame, no user interface, no panels.

A vertical abstract texture, not a picture of anything. Dark, almost black, thick oil paint laid on rough canvas with broad vertical palette-knife and brush strokes. Colours: charcoal violet-black #1B1A1F with faint dirty green #2A2E2B and brown #3B2E2A worked into it. Very low contrast, evenly dark across the whole image, no bright spots, no shapes, no figures, no objects, no vignette, no frame.
```

## 3. P1

### 3.1 `scene_backroom` 序·老秤床前

原图 1536×1024，居中裁切。

```
Thick impasto oil painting on rough canvas. Coarse, clearly visible brushstrokes and palette-knife marks, paint texture readable at full size. Expressionist distortion of form and colour. Dirty, dense shadows that mix deep green, violet and brown instead of black; muted earthy midtones of mud grey, moss grey and ochre; only one or two small areas of harsh, glaring colour. Gritty, melancholic, quietly absurd mood. Not photorealistic, not anime, not cel-shaded, not 3D render, not watercolour, no smooth digital airbrush, no clean line art.

Absolutely no text anywhere in the image: no letters, no Chinese characters, no numbers, no symbols, no runes, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no logos, no signature, no watermark. Every sign, paper, stone, board and coin is completely blank. No border, no frame, no user interface, no panels.

Wide landscape composition, eye-level view, as if standing at the roadside. Keep every figure, every face, the brightest light and every key object inside the left 55% of the image. The right 40% of the image must be a quiet, darker, low-detail area (sky, ground, wall, water or shadow) with no faces and no bright light, because an interface panel will cover it. Leave about 8% calm empty margin at the top and at the bottom. Figures are small in the frame, under 40% of the image height, recognisable by body shape, clothing colour and the objects they carry.

Night, the cramped back room of a roadside post-house. On the left, a dying old man lies on a low wooden bed under a grey quilt: a very old, very thin man with a sparse white beard, sunken cheeks, deeply lined skin and half-closed cloudy eyes, wearing a worn grey padded robe. A wooden steelyard balance with a completely blank beam leans against the wall beside the bed; its weight is missing. A single oil lamp on a stool beside the bed is the only light, glaring fire-orange. Four people lean in around the bed in the lamplight, small in the frame, faces only rough strokes:
- a gaunt man in his early forties, of medium height, with a long narrow face, hollow cheeks, heavy-lidded tired eyes that look slightly away, a few days of grey-flecked stubble, shoulder-length black hair streaked with grey tied loosely at the nape, a thin mouth turned down at the corners, his head tilted a little as if listening; he wears a faded indigo quilted short jacket over a dirty brown long cotton robe, a frayed grey-blue scarf wound twice around his neck, and a rolled bedding pack strapped across his back, bending down with his ear to the old man's mouth
- a big, broad-shouldered woman in her thirties, the tallest and heaviest of the group, with a square jaw, sun-darkened weathered skin, a nose that was once broken, a thin old scar cutting through her left eyebrow, and short, roughly hacked dark brown hair; she wears a rust-red quilted padded coat under a scuffed dark leather jerkin, thick cloth wraps on both forearms, a heavy broad single-edged chopping blade in a plain wooden sheath on her left hip, and a leather coin purse with two separate pouches tied to her belt
- a thin, tall, slightly stooped man of about fifty, with a long narrow pale face, a high bony nose, deep-set pale grey eyes, a shaved head with grey stubble growing back, grey stubble on his jaw and hollow cheeks; he wears a coarse undyed grey-brown wool habit with the hood down on his shoulders and a plain rope belt, a long black cord tied with many small knots wound around his left wrist and forearm, and a small worn stone mortar in a cloth pouch at his side; his fingertips are stained green-brown by herbs
- a small, skinny fourteen-year-old boy, the smallest and thinnest of the group, with a sharp narrow face, hollow cheeks, large wary dark eyes, messy unevenly cut black hair falling over his forehead and a small chipped front tooth; he wears a dirty mustard-yellow patched jacket far too big for him, its oversized sleeves hanging past his hands, a rope for a belt, bare shins and worn straw sandals, with a short thin awl-like blade tucked in the rope belt; one hand is pressed flat against his chest, where something is hidden, standing half behind the others near the door
Heavy dirty shadows of brown, green and violet fill the room. The right 40% of the image is a dark timber wall and a closed door in shadow, low detail.
```

### 3.2 `scene_morning` 第一天清晨

```
Thick impasto oil painting on rough canvas. Coarse, clearly visible brushstrokes and palette-knife marks, paint texture readable at full size. Expressionist distortion of form and colour. Dirty, dense shadows that mix deep green, violet and brown instead of black; muted earthy midtones of mud grey, moss grey and ochre; only one or two small areas of harsh, glaring colour. Gritty, melancholic, quietly absurd mood. Not photorealistic, not anime, not cel-shaded, not 3D render, not watercolour, no smooth digital airbrush, no clean line art.

Absolutely no text anywhere in the image: no letters, no Chinese characters, no numbers, no symbols, no runes, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no logos, no signature, no watermark. Every sign, paper, stone, board and coin is completely blank. No border, no frame, no user interface, no panels.

Wide landscape composition, eye-level view, as if standing at the roadside. Keep every figure, every face, the brightest light and every key object inside the left 55% of the image. The right 40% of the image must be a quiet, darker, low-detail area (sky, ground, wall, water or shadow) with no faces and no bright light, because an interface panel will cover it. Leave about 8% calm empty margin at the top and at the bottom. Figures are small in the frame, under 40% of the image height, recognisable by body shape, clothing colour and the objects they carry.

Dawn at the edge of a muddy country road, cold grey-cyan light, frost on dead grass. At left-center, a travelling peddler has set down a wooden back-frame loaded with cloth bundles, small clay pots and coils of rope; he squats beside it holding out one small pot. No writing on any bundle or pot. A thin column of smoke rises from last night's dead fire. One glaring accent: the first cold light on the wet road. The right 40% of the image is the empty road and grey fields fading into mist, low detail.
```

### 3.3 `scene_campfire_rock` 第二夜

```
Thick impasto oil painting on rough canvas. Coarse, clearly visible brushstrokes and palette-knife marks, paint texture readable at full size. Expressionist distortion of form and colour. Dirty, dense shadows that mix deep green, violet and brown instead of black; muted earthy midtones of mud grey, moss grey and ochre; only one or two small areas of harsh, glaring colour. Gritty, melancholic, quietly absurd mood. Not photorealistic, not anime, not cel-shaded, not 3D render, not watercolour, no smooth digital airbrush, no clean line art.

Absolutely no text anywhere in the image: no letters, no Chinese characters, no numbers, no symbols, no runes, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no logos, no signature, no watermark. Every sign, paper, stone, board and coin is completely blank. No border, no frame, no user interface, no panels.

Wide landscape composition, eye-level view, as if standing at the roadside. Keep every figure, every face, the brightest light and every key object inside the left 55% of the image. The right 40% of the image must be a quiet, darker, low-detail area (sky, ground, wall, water or shadow) with no faces and no bright light, because an interface panel will cover it. Leave about 8% calm empty margin at the top and at the bottom. Figures are small in the frame, under 40% of the image height, recognisable by body shape, clothing colour and the objects they carry.

Night. A campfire built in the shelter of a huge dark boulder at left, the fire's glaring fire-orange light thrown up across the rough rock face. Four travellers sit close to the fire, small in the frame, faces only rough strokes:
- a gaunt man in his early forties, of medium height, with a long narrow face, hollow cheeks, heavy-lidded tired eyes that look slightly away, a few days of grey-flecked stubble, shoulder-length black hair streaked with grey tied loosely at the nape, a thin mouth turned down at the corners, his head tilted a little as if listening; he wears a faded indigo quilted short jacket over a dirty brown long cotton robe, a frayed grey-blue scarf wound twice around his neck, and a rolled bedding pack strapped across his back
- a big, broad-shouldered woman in her thirties, the tallest and heaviest of the group, with a square jaw, sun-darkened weathered skin, a nose that was once broken, a thin old scar cutting through her left eyebrow, and short, roughly hacked dark brown hair; she wears a rust-red quilted padded coat under a scuffed dark leather jerkin, thick cloth wraps on both forearms, a heavy broad single-edged chopping blade in a plain wooden sheath on her left hip, and a leather coin purse with two separate pouches tied to her belt
- a thin, tall, slightly stooped man of about fifty, with a long narrow pale face, a high bony nose, deep-set pale grey eyes, a shaved head with grey stubble growing back, grey stubble on his jaw and hollow cheeks; he wears a coarse undyed grey-brown wool habit with the hood down on his shoulders and a plain rope belt, a long black cord tied with many small knots wound around his left wrist and forearm, and a small worn stone mortar in a cloth pouch at his side; his fingertips are stained green-brown by herbs
- a small, skinny fourteen-year-old boy, the smallest and thinnest of the group, with a sharp narrow face, hollow cheeks, large wary dark eyes, messy unevenly cut black hair falling over his forehead and a small chipped front tooth; he wears a dirty mustard-yellow patched jacket far too big for him, its oversized sleeves hanging past his hands, a rope for a belt, bare shins and worn straw sandals, with a short thin awl-like blade tucked in the rope belt; one hand is pressed flat against his chest, where something is hidden
One of them stands a little apart at the edge of the firelight, as if about to take another aside. Beyond the boulder, a deep dirty darkness of green, violet and brown. The right 40% of the image is dark ground and night sky, low detail.
```

### 3.4 `scene_soup` 汤摊

```
Thick impasto oil painting on rough canvas. Coarse, clearly visible brushstrokes and palette-knife marks, paint texture readable at full size. Expressionist distortion of form and colour. Dirty, dense shadows that mix deep green, violet and brown instead of black; muted earthy midtones of mud grey, moss grey and ochre; only one or two small areas of harsh, glaring colour. Gritty, melancholic, quietly absurd mood. Not photorealistic, not anime, not cel-shaded, not 3D render, not watercolour, no smooth digital airbrush, no clean line art.

Absolutely no text anywhere in the image: no letters, no Chinese characters, no numbers, no symbols, no runes, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no logos, no signature, no watermark. Every sign, paper, stone, board and coin is completely blank. No border, no frame, no user interface, no panels.

Wide landscape composition, eye-level view, as if standing at the roadside. Keep every figure, every face, the brightest light and every key object inside the left 55% of the image. The right 40% of the image must be a quiet, darker, low-detail area (sky, ground, wall, water or shadow) with no faces and no bright light, because an interface panel will cover it. Leave about 8% calm empty margin at the top and at the bottom. Figures are small in the frame, under 40% of the image height, recognisable by body shape, clothing colour and the objects they carry.

Early morning on a riverbank near a ferry landing. At left-center, a ramshackle soup stall: a blackened iron pot on a clay stove, thick white steam, a few rough wooden bowls, a bench where two or three waiting travellers in dull layered clothes sit hunched with bowls. A tall stall pole with a blank cloth hanging from it, completely blank. Glaring accent: the orange glow under the pot. Cold cyan light on the river behind. The right 40% of the image is the misty river and the far bank, low detail.
```

### 3.5 `scene_end_night` 结尾·没过河

```
Thick impasto oil painting on rough canvas. Coarse, clearly visible brushstrokes and palette-knife marks, paint texture readable at full size. Expressionist distortion of form and colour. Dirty, dense shadows that mix deep green, violet and brown instead of black; muted earthy midtones of mud grey, moss grey and ochre; only one or two small areas of harsh, glaring colour. Gritty, melancholic, quietly absurd mood. Not photorealistic, not anime, not cel-shaded, not 3D render, not watercolour, no smooth digital airbrush, no clean line art.

Absolutely no text anywhere in the image: no letters, no Chinese characters, no numbers, no symbols, no runes, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no logos, no signature, no watermark. Every sign, paper, stone, board and coin is completely blank. No border, no frame, no user interface, no panels.

Wide landscape composition, eye-level view, as if standing at the roadside. Keep every figure, every face, the brightest light and every key object inside the left 55% of the image. The right 40% of the image must be a quiet, darker, low-detail area (sky, ground, wall, water or shadow) with no faces and no bright light, because an interface panel will cover it. Leave about 8% calm empty margin at the top and at the bottom. Figures are small in the frame, under 40% of the image height, recognisable by body shape, clothing colour and the objects they carry.

Night at a wide river, seen from the south bank. On the near bank at left, an empty wooden jetty and a moored ferry boat, dark and still, nobody on it. Across the water, on the far bank, a scattering of tiny warm oil-lamp lights, small glaring fire-orange points, reflected as broken streaks on the black water. The rest is deep dirty darkness of green, violet and brown, cold and quiet. The right 40% of the image is black water and night sky, low detail.
```

### 3.6 `scene_end_deck` 结尾·疤脸死了

```
Thick impasto oil painting on rough canvas. Coarse, clearly visible brushstrokes and palette-knife marks, paint texture readable at full size. Expressionist distortion of form and colour. Dirty, dense shadows that mix deep green, violet and brown instead of black; muted earthy midtones of mud grey, moss grey and ochre; only one or two small areas of harsh, glaring colour. Gritty, melancholic, quietly absurd mood. Not photorealistic, not anime, not cel-shaded, not 3D render, not watercolour, no smooth digital airbrush, no clean line art.

Absolutely no text anywhere in the image: no letters, no Chinese characters, no numbers, no symbols, no runes, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no logos, no signature, no watermark. Every sign, paper, stone, board and coin is completely blank. No border, no frame, no user interface, no panels.

Wide landscape composition, eye-level view, as if standing at the roadside. Keep every figure, every face, the brightest light and every key object inside the left 55% of the image. The right 40% of the image must be a quiet, darker, low-detail area (sky, ground, wall, water or shadow) with no faces and no bright light, because an interface panel will cover it. Leave about 8% calm empty margin at the top and at the bottom. Figures are small in the frame, under 40% of the image height, recognisable by body shape, clothing colour and the objects they carry.

Grey dusk, a heavy flat ferry boat moored at a wooden jetty at left. On its deck, seen from a distance, a heavyset man lies still on his back, small in the frame, his face not visible; an iron sledgehammer lies apart from him on the planks. A dark stain on the wet wood, not graphic. No other people. One glaring accent: a cold-cyan gleam on the water beside the boat. The right 40% of the image is dark open water and fog, low detail.
```

### 3.7 `portrait_scar` 疤脸

```
Thick impasto oil painting on rough canvas. Coarse, clearly visible brushstrokes and palette-knife marks, paint texture readable at full size. Expressionist distortion of form and colour. Dirty, dense shadows that mix deep green, violet and brown instead of black; muted earthy midtones of mud grey, moss grey and ochre; only one or two small areas of harsh, glaring colour. Gritty, melancholic, quietly absurd mood. Not photorealistic, not anime, not cel-shaded, not 3D render, not watercolour, no smooth digital airbrush, no clean line art.

Absolutely no text anywhere in the image: no letters, no Chinese characters, no numbers, no symbols, no runes, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no logos, no signature, no watermark. Every sign, paper, stone, board and coin is completely blank. No border, no frame, no user interface, no panels.

Head-and-shoulders oil portrait, vertical format. Three-quarter view, the face turned toward the left side of the frame. Top of the head about 8% below the top edge, eyes at about 38% of the image height, cropped at the chest; the lower part of the canvas continues the clothing. Strong hard light from one side only (the left), the other side of the face sinking into the background. Opaque, mottled, dark painted background with no environment and no objects. Calm, serious, slightly guarded expression; mouth closed; no smile, no tears, no pose.

Subject: a heavyset man in his mid-thirties with a long pale scar running from his right temple down across his cheek to the jaw, close-cropped dark hair, wind-burned skin and small watchful eyes that seem to be counting the people in front of him; he wears a dark tar-stained oilcloth coat over a sleeveless boatman's tunic, has thick bare forearms, and holds a heavy iron sledgehammer
Light: hard cold-cyan light from the left, like light off water. Background: dark tar-black green, mottled with brown.
```

### 3.8 `portrait_innkeeper` 驿站老板娘

```
Thick impasto oil painting on rough canvas. Coarse, clearly visible brushstrokes and palette-knife marks, paint texture readable at full size. Expressionist distortion of form and colour. Dirty, dense shadows that mix deep green, violet and brown instead of black; muted earthy midtones of mud grey, moss grey and ochre; only one or two small areas of harsh, glaring colour. Gritty, melancholic, quietly absurd mood. Not photorealistic, not anime, not cel-shaded, not 3D render, not watercolour, no smooth digital airbrush, no clean line art.

Absolutely no text anywhere in the image: no letters, no Chinese characters, no numbers, no symbols, no runes, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no logos, no signature, no watermark. Every sign, paper, stone, board and coin is completely blank. No border, no frame, no user interface, no panels.

Head-and-shoulders oil portrait, vertical format. Three-quarter view, the face turned toward the left side of the frame. Top of the head about 8% below the top edge, eyes at about 38% of the image height, cropped at the chest; the lower part of the canvas continues the clothing. Strong hard light from one side only (the left), the other side of the face sinking into the background. Opaque, mottled, dark painted background with no environment and no objects. Calm, serious, slightly guarded expression; mouth closed; no smile, no tears, no pose.

Subject: a sturdy woman in her late forties with a round face, ruddy cheeks and shrewd eyes, her hair pinned up under a dark head cloth, sleeves tied back with a cord, a stained apron over a dull brown dress
Light: warm fire-orange lamplight from the left. Background: dark earthen brown, mottled with green.
```

### 3.9 `portrait_laocheng` 老秤

```
Thick impasto oil painting on rough canvas. Coarse, clearly visible brushstrokes and palette-knife marks, paint texture readable at full size. Expressionist distortion of form and colour. Dirty, dense shadows that mix deep green, violet and brown instead of black; muted earthy midtones of mud grey, moss grey and ochre; only one or two small areas of harsh, glaring colour. Gritty, melancholic, quietly absurd mood. Not photorealistic, not anime, not cel-shaded, not 3D render, not watercolour, no smooth digital airbrush, no clean line art.

Absolutely no text anywhere in the image: no letters, no Chinese characters, no numbers, no symbols, no runes, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no logos, no signature, no watermark. Every sign, paper, stone, board and coin is completely blank. No border, no frame, no user interface, no panels.

Head-and-shoulders oil portrait, vertical format. Three-quarter view, the face turned toward the left side of the frame. Top of the head about 8% below the top edge, eyes at about 38% of the image height, cropped at the chest; the lower part of the canvas continues the clothing. Strong hard light from one side only (the left), the other side of the face sinking into the background. Opaque, mottled, dark painted background with no environment and no objects. Calm, serious, slightly guarded expression; mouth closed; no smile, no tears, no pose.

Subject: a very old, very thin man with a sparse white beard, sunken cheeks, deeply lined skin and half-closed cloudy eyes, wearing a worn grey padded robe
Light: weak fire-orange lamplight from the left, low and dying. Background: very dark brown-violet, mottled.
```

### 3.10 `portrait_aman` 阿满

```
Thick impasto oil painting on rough canvas. Coarse, clearly visible brushstrokes and palette-knife marks, paint texture readable at full size. Expressionist distortion of form and colour. Dirty, dense shadows that mix deep green, violet and brown instead of black; muted earthy midtones of mud grey, moss grey and ochre; only one or two small areas of harsh, glaring colour. Gritty, melancholic, quietly absurd mood. Not photorealistic, not anime, not cel-shaded, not 3D render, not watercolour, no smooth digital airbrush, no clean line art.

Absolutely no text anywhere in the image: no letters, no Chinese characters, no numbers, no symbols, no runes, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no logos, no signature, no watermark. Every sign, paper, stone, board and coin is completely blank. No border, no frame, no user interface, no panels.

Head-and-shoulders oil portrait, vertical format. Three-quarter view, the face turned toward the left side of the frame. Top of the head about 8% below the top edge, eyes at about 38% of the image height, cropped at the chest; the lower part of the canvas continues the clothing. Strong hard light from one side only (the left), the other side of the face sinking into the background. Opaque, mottled, dark painted background with no environment and no objects. Calm, serious, slightly guarded expression; mouth closed; no smile, no tears, no pose.

Subject: an old woman in her seventies with a long face and deep lines like her late brother, white hair in a tight bun under a pale head cloth, a straight back, a plain dark robe, and a calm, hard, attentive gaze
Light: hard cold pale morning light from the left. Background: dark grey-green, mottled with cold blue.
```

### 3.11 `portrait_maqi` 麻七

```
Thick impasto oil painting on rough canvas. Coarse, clearly visible brushstrokes and palette-knife marks, paint texture readable at full size. Expressionist distortion of form and colour. Dirty, dense shadows that mix deep green, violet and brown instead of black; muted earthy midtones of mud grey, moss grey and ochre; only one or two small areas of harsh, glaring colour. Gritty, melancholic, quietly absurd mood. Not photorealistic, not anime, not cel-shaded, not 3D render, not watercolour, no smooth digital airbrush, no clean line art.

Absolutely no text anywhere in the image: no letters, no Chinese characters, no numbers, no symbols, no runes, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no logos, no signature, no watermark. Every sign, paper, stone, board and coin is completely blank. No border, no frame, no user interface, no panels.

Head-and-shoulders oil portrait, vertical format. Three-quarter view, the face turned toward the left side of the frame. Top of the head about 8% below the top edge, eyes at about 38% of the image height, cropped at the chest; the lower part of the canvas continues the clothing. Strong hard light from one side only (the left), the other side of the face sinking into the background. Opaque, mottled, dark painted background with no environment and no objects. Calm, serious, slightly guarded expression; mouth closed; no smile, no tears, no pose.

Subject: a wiry man in his forties with a pockmarked face, a sly half-grin missing one canine tooth, greasy hair tied back with a rag, wearing a dark tar-stained oilcloth coat with a short knife at his belt
Light: dirty sickly yellow-green light from the left. Background: dark muddy brown-green, mottled.
```

### 3.12 `ui_brush_divider` 分隔线

原图 1536×1024，裁出笔触，缩到 660×24，透明。

```
Thick impasto oil painting on rough canvas. Coarse, clearly visible brushstrokes and palette-knife marks, paint texture readable at full size. Expressionist distortion of form and colour. Dirty, dense shadows that mix deep green, violet and brown instead of black; muted earthy midtones of mud grey, moss grey and ochre; only one or two small areas of harsh, glaring colour. Gritty, melancholic, quietly absurd mood. Not photorealistic, not anime, not cel-shaded, not 3D render, not watercolour, no smooth digital airbrush, no clean line art.

Absolutely no text anywhere in the image: no letters, no Chinese characters, no numbers, no symbols, no runes, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no logos, no signature, no watermark. Every sign, paper, stone, board and coin is completely blank. No border, no frame, no user interface, no panels.

A single horizontal dry-brush stroke of muted brown oil paint #846742, long and thin, ragged at both ends, with visible bristle marks, centered on a flat plain background (transparent if possible, otherwise flat #808080 grey). Nothing else in the image.
```

### 3.13 `ui_option_mark` 选项短划

原图 1024×1024，缩到 48×48，透明。

```
Thick impasto oil painting on rough canvas. Coarse, clearly visible brushstrokes and palette-knife marks, paint texture readable at full size. Expressionist distortion of form and colour. Dirty, dense shadows that mix deep green, violet and brown instead of black; muted earthy midtones of mud grey, moss grey and ochre; only one or two small areas of harsh, glaring colour. Gritty, melancholic, quietly absurd mood. Not photorealistic, not anime, not cel-shaded, not 3D render, not watercolour, no smooth digital airbrush, no clean line art.

Absolutely no text anywhere in the image: no letters, no Chinese characters, no numbers, no symbols, no runes, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no logos, no signature, no watermark. Every sign, paper, stone, board and coin is completely blank. No border, no frame, no user interface, no panels.

A single short thick vertical dab of glaring fire-orange oil paint #E8A33D, applied with a palette knife, ragged edges, centered on a flat plain background (transparent if possible, otherwise flat #808080 grey). Nothing else in the image.
```

### 3.14 `ui_card_bg` 卡片底

原图 1536×1024，裁中间一条，缩到 660×200。

```
Thick impasto oil painting on rough canvas. Coarse, clearly visible brushstrokes and palette-knife marks, paint texture readable at full size. Expressionist distortion of form and colour. Dirty, dense shadows that mix deep green, violet and brown instead of black; muted earthy midtones of mud grey, moss grey and ochre; only one or two small areas of harsh, glaring colour. Gritty, melancholic, quietly absurd mood. Not photorealistic, not anime, not cel-shaded, not 3D render, not watercolour, no smooth digital airbrush, no clean line art.

Absolutely no text anywhere in the image: no letters, no Chinese characters, no numbers, no symbols, no runes, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no logos, no signature, no watermark. Every sign, paper, stone, board and coin is completely blank. No border, no frame, no user interface, no panels.

An abstract horizontal texture, not a picture of anything. Dark warm brown-black oil paint #221F1E on rough canvas, broad horizontal brush strokes, faint scraped lighter brown streaks, evenly dark and low contrast across the whole image, no shapes, no objects, no frame.
```

### 3.15 `icon_coin` 铜子

原图 1024×1024，缩到 128×128，透明。

```
Thick impasto oil painting on rough canvas. Coarse, clearly visible brushstrokes and palette-knife marks, paint texture readable at full size. Expressionist distortion of form and colour. Dirty, dense shadows that mix deep green, violet and brown instead of black; muted earthy midtones of mud grey, moss grey and ochre; only one or two small areas of harsh, glaring colour. Gritty, melancholic, quietly absurd mood. Not photorealistic, not anime, not cel-shaded, not 3D render, not watercolour, no smooth digital airbrush, no clean line art.

Absolutely no text anywhere in the image: no letters, no Chinese characters, no numbers, no symbols, no runes, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no logos, no signature, no watermark. Every sign, paper, stone, board and coin is completely blank. No border, no frame, no user interface, no panels.

A single old worn copper coin, a round disc with a square hole in the middle, seen slightly from above, its faces completely smooth and blank, dull green-brown patina with one warm highlight on the rim. Centered on a flat plain background (transparent if possible, otherwise flat #808080 grey). Nothing else in the image.
```

### 3.16 `icon_knot` 绳结账

```
Thick impasto oil painting on rough canvas. Coarse, clearly visible brushstrokes and palette-knife marks, paint texture readable at full size. Expressionist distortion of form and colour. Dirty, dense shadows that mix deep green, violet and brown instead of black; muted earthy midtones of mud grey, moss grey and ochre; only one or two small areas of harsh, glaring colour. Gritty, melancholic, quietly absurd mood. Not photorealistic, not anime, not cel-shaded, not 3D render, not watercolour, no smooth digital airbrush, no clean line art.

Absolutely no text anywhere in the image: no letters, no Chinese characters, no numbers, no symbols, no runes, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no logos, no signature, no watermark. Every sign, paper, stone, board and coin is completely blank. No border, no frame, no user interface, no panels.

A short length of black cord tied with a row of small knots of different sizes, loosely curled in an S shape, rough fibres visible, a cold grey-green highlight along it. Centered on a flat plain background (transparent if possible, otherwise flat #808080 grey). Nothing else in the image.
```

### 3.17 `icon_weight` 秤砣

```
Thick impasto oil painting on rough canvas. Coarse, clearly visible brushstrokes and palette-knife marks, paint texture readable at full size. Expressionist distortion of form and colour. Dirty, dense shadows that mix deep green, violet and brown instead of black; muted earthy midtones of mud grey, moss grey and ochre; only one or two small areas of harsh, glaring colour. Gritty, melancholic, quietly absurd mood. Not photorealistic, not anime, not cel-shaded, not 3D render, not watercolour, no smooth digital airbrush, no clean line art.

Absolutely no text anywhere in the image: no letters, no Chinese characters, no numbers, no symbols, no runes, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no logos, no signature, no watermark. Every sign, paper, stone, board and coin is completely blank. No border, no frame, no user interface, no panels.

A single old iron steelyard weight, a heavy rounded bell shape with a small loop on top, one corner of its base visibly chipped off, its surface completely blank with no marks or carvings, dark rusty iron with one warm fire-orange highlight. Centered on a flat plain background (transparent if possible, otherwise flat #808080 grey). Nothing else in the image.
```

### 3.18 `icon_pact` 约定

```
Thick impasto oil painting on rough canvas. Coarse, clearly visible brushstrokes and palette-knife marks, paint texture readable at full size. Expressionist distortion of form and colour. Dirty, dense shadows that mix deep green, violet and brown instead of black; muted earthy midtones of mud grey, moss grey and ochre; only one or two small areas of harsh, glaring colour. Gritty, melancholic, quietly absurd mood. Not photorealistic, not anime, not cel-shaded, not 3D render, not watercolour, no smooth digital airbrush, no clean line art.

Absolutely no text anywhere in the image: no letters, no Chinese characters, no numbers, no symbols, no runes, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no logos, no signature, no watermark. Every sign, paper, stone, board and coin is completely blank. No border, no frame, no user interface, no panels.

Two rough hands clasped firmly in a handshake, seen close, lit hard from below by fire-orange firelight, the rest falling into dark shadow, thick impasto strokes. Centered on a flat plain background (transparent if possible, otherwise flat #808080 grey). Nothing else in the image.
```
