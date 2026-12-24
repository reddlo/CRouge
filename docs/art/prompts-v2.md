# 重画提示词（第三版）

> 2026-12-24 主人选定画风后改定，以这份为准；旧的 [prompts.md](prompts.md) 只留作对照。规范见 [style-guide.md](style-guide.md) 第 2–6、9 节，逐张验收用 [review-checklist.md](review-checklist.md)。
> 本文件由 `py -3 tools/art/build_prompts.py` 从 `docs/art/prompts/parts.json`（共用段、锚点）和 `docs/art/prompts/images.json`（每张图的内容）生成，**不要手改**；要改共用段或锚点，改 parts.json 后重跑，所有提示词一起更新。
> 共 57 张：立绘 36、场景和标题 17（其中 scene_ferry、scene_inn 已通过）、图标 4。

## 0. 用法

1. **风格标准**见第 3 节：立绘照 v3-pilot B 组，但不要露底斑块和滴痕、五官和手更精细；场景照 v4-scene 的 scene_ferry_2 和 scene_inn。生成时把第 3 节列的参考图附上。
2. **每个人先定「平常」**（疤脸先定 `press`，老秤先定 `dying`），验收通过后，其余状态都以这张作人物参考图生成，保证脸一样。
3. 每条提示词由固定段拼成：画法段（立绘 STYLE_PORTRAIT，场景和图标 STYLE_SCENE）+ 构图段 + 反面段 AVOID3 + 无字段 NOTEXT + 人物锚点（原样，一字不改）+ 这一张自己的内容。方括号小标题只是标记，可留可删。
4. 提示词用英文写，说明用中文；不写任何游戏名、在世画家名。
5. 出来的图里有像字的东西、方孔钱、东亚束发、交领宽袖、露底斑块、滴痕，就重出，不要修图补救。
6. 场景交付前可以做一次轻度亮度锐化（5×5，强度不超过 0.45），和 scene_ferry_2 的交付处理一致；立绘和图标不锐化。

## 1. 共用段

### 1.1 立绘画法段 STYLE_PORTRAIT

```
Single original expressionist oil portrait, unsigned, painted edge to edge on an opaque dark ground with dark empty corners. Oppressive northern late-medieval poverty, a candid interrupted moment. Uneven weathered human beauty, non-ideal asymmetrical features, restrained. Bend and skew the large shapes to tell the story; stretch one side and compress the other. Luminous impasto sweeps and thin scumbles, a few large confident gestures of loaded paint, no little repetitive marks, no stripes across the face. Bold sulphur yellow-green, iron oxide red, bruised lavender and cold turquoise painted against each other directly in the skin and lit forms, off-key and dissonant; rich aubergine and pine shadows; one acid highlight. Merge one shoulder into a great sweeping petrol-blue brush gesture that becomes the background. Refine the eyelids, eyes, nose, mouth, ears, hand anatomy, knuckles and nails, and the construction of worn cloth with precise smaller strokes: every feature readable and anatomically correct, the visible hand with five well-formed fingers. Keep colours distinct and readable, legible even at postage-stamp size. Paint covers the entire canvas: no bare canvas, no exposed orange or ochre ground patches, no scraped-bare areas, no drips, trickles, runs, splashes or splatter. No faceted planes, polish, symmetry or entertainment concept art.
```

### 1.2 场景和图标画法段 STYLE_SCENE

```
Single finished full-bleed landscape 16:9 at the highest resolution available. A masterful figurative oil painting by the same painter as the approved portraits. If reference images are attached: the approved portraits are colour and light references, match the painter's expressive anatomy, golden yellow against flushed reds, violet halftones and deep petrol teal; the approved finished scene is the reference for paint handling and finish, not for composition. Fully covered opaque paint to every edge. Clean luminous colour masses, decisively separated values, no muddy grey-browns. Long confident loaded brushwork following the form. Exquisitely resolved focal drawing in the eyes, fingers, joints, garment construction and materials; economical yet definite edges even in the distance. No blur. Clear maskable silhouettes against continuous masses of atmosphere: sky, water, mist, smoke, fire and grass painted as whole unbroken masses.
```

### 1.3 反面段 AVOID3（所有图共用）

```
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.
```

### 1.4 无字段 NOTEXT（所有图共用）

```
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.
```

### 1.5 立绘构图段 PORTRAIT3

```
Vertical 4:5, close chest-up portrait. The whole head inside the frame with about 8% dark empty space above the crown; hairline to chin 34–40% of the canvas height. Exactly one hand in the picture, raised to chest, collar or face height and doing something specific; the other hand out of frame; belt and lower body outside the frame. One key light from one side, the other side sinking into the dark painted ground. No landscape, no other people. Restrained expression carried by gaze, head angle, shoulders and the hand: no laughing, no crying, no shouting, no posing for the viewer.
```

### 1.6 场景构图段 SCENE3

```
Only the left 58% of the picture holds the story, the people, the key objects and the bright light. The right 42% is genuinely quiet: low-contrast, cool, dark continuous planes of sky, water, wall, ground or shadow, with no faces and no bright light, because an interface panel covers it. Heads and key objects do not touch the top or bottom edge. Figures can be any size the story needs.
```

### 1.7 图标构图段 ICON3

```
A single object, centred, filling about 70% of a square canvas, seen slightly from above, painted by the same painter as the approved scenes: opaque oil, long confident strokes, clean luminous colour, precisely resolved form and material, definite edges. One key light from the upper left. Transparent background if possible, otherwise a flat plain #808080 grey background. Nothing else in the image.
```

## 2. 人物锚点

> 9 张旧头像全部重画，旧脸不沿用；瓦妮、疤脸按选定的 B 组长相。下列英文段是锚点，每条提示词原样带上；中文是给验收看的摘要。

### 2.1 你 `you`（主色灰蓝 `#ACADC1`）

摘要：四十出头的男人，中等个子，长而窄的风霜脸，颧骨下陷，眼皮重，浅灰蓝眼睛；灰褐短发乱而不长、两鬓发白，修短的花白胡子；褪色灰蓝羊毛兜帽围巾裹住脖子，褐色粗羊毛短外衣，斜挎一卷用皮带捆的铺盖包袱。

```
YOU: a man in his early forties, medium height and lean, with a long narrow weathered face, hollow cheeks, heavy eyelids over pale grey-blue eyes, short untidy ash-brown hair greying at the temples, and a short grey-flecked beard; he wears a faded grey-blue wool hood-and-cowl wrapped around his neck and shoulders, a brown coarse wool tunic belted with plain leather, and a rolled bedroll bundle tied with leather straps slung across his back, its strap crossing his chest.
```

### 2.2 瓦妮 `vani`（主色锈红 `#C77E5B`）

摘要：三十四岁的女人，全队最壮，干粗活的粗脖子，方下巴上一张圆胖的脸，眼皮浮肿、一边略高，浅灰眼睛，宽鼻梁断过、歪向一边，下巴下一道软褶，嘴唇干厚，风吹皴红带雀斑；左眉（画面右侧）一道细白旧疤；暗麦色短发剪得参差、露出耳朵。褪色锈红厚缝羊毛外衣，软塌，前襟系一根粗绳，外套一件磨旧的深色皮背心，不穿甲；腰上直背单刃长刀和两格钱袋（立绘里多半出画）。（据定样 B 组）

```
VANI: a distinctly womanly, powerful, broad, stocky working woman aged 34, the strongest of the group, with a labourer's thick neck and heavy round cheeks on a square jaw, uneven puffy eyelids with one slightly higher, pale grey eyes, a broad once-broken nose bent sideways, a soft fold under the chin, dry full lips, windburn and freckles, a fine pale old scar through HER LEFT eyebrow (viewer right), and chopped dark straw-blond hair cut untidily short around the ears; no make-up. She wears a faded rust-red padded wool coat with soft sagging quilting and a plain lace cord at the collar, under a small dark worn leather vest, no armour; at her belt a heavy straight-backed single-edged long knife and a leather purse with two separate pouches.
```

### 2.3 埃德蒙修士 `monk`（主色灰青 `#91B8AE`）

摘要：五十岁上下，高瘦微驼，长而削的脸，高鹰钩鼻，深陷的淡灰眼睛，剃过的头长出灰茬，下巴灰茬，面颊凹；没染的灰褐粗羊毛修士袍，兜帽搭在肩上，麻绳腰带；左手腕到小臂缠着一条打满大小绳结的黑粗绳；腰间布袋里露出小石臼和木杵；手指染着草药的青褐色。

```
MONK: a thin, tall, slightly stooped man of about fifty, with a long gaunt face, a high hooked nose, deep-set pale grey eyes, a shaved head with grey stubble growing back, grey stubble on his jaw and hollow cheeks; he wears a coarse undyed grey-brown wool monk's habit with the hood down on his shoulders and a plain hemp rope belt, a long black cord tied with many knots of different sizes wound around his left wrist and forearm, and a cloth pouch at his belt from which a small stone mortar and wooden pestle show; his fingertips are stained green-brown by herbs.
```

### 2.4 小柯 `kid`（主色芥黄 `#DBB562`）

摘要：十四岁的男孩，比同龄人小而瘦，窄脸尖下巴带雀斑，大而警惕的榛色眼睛，脏的红褐头发剪得参差，门牙缺一角；过大的芥黄补丁羊毛外衣，袖子长过手；里面亚麻衬衣扣好，绳子当腰带，打补丁的羊毛裤袜，旧皮鞋；腰间插一根小铁锥；一只手常按在胸口（那里藏着东西）。是普通孩子的样子，衣着完整。

```
KID: an ordinary fourteen-year-old boy, small and thin for his age, with a narrow freckled face, a pointed chin, large wary hazel eyes, messy unevenly cut dirty red-brown hair and a small chipped front tooth; he wears a patched mustard-yellow wool coat far too big for him with sleeves hanging past his hands, a buttoned linen shirt underneath, a rope for a belt, patched wool hose and worn leather shoes, with a small iron awl tucked in the rope belt; one hand is often pressed flat against his chest, where something is hidden. Fully and decently clothed.
```

### 2.5 疤脸 `scar`（无界面主色，画面里偏焦油黑和冷青）

摘要：三十八岁的渡船夫，常年守夜熬得显老，不健美；宽而塌的平脸，双下巴，深褐短发、头顶已秃，眼睛小而淡、一大一小、眼袋下垂，酒糟大鼻子歪着，下唇松，灰白胡茬，脖子上堆着肉褶；一道光滑弯曲的白旧疤从他右太阳穴斜过右脸颊到下颌（画面左侧），不是闪电形；焦油染黑的油布外衣敞着，里面旧灰亚麻衬衣不系扣；一把钝头方铁大锤。（据定样 B 组）

```
SCAR: a male ferryman of 38 made prematurely old by years of night shifts, heavy but not athletic, with a broad sagging flat jowly face, balding close-cropped dark brown hair, small pale uneven eyes recessed above drooping bags, a crooked bulbous drinker's nose, windburn, a dry slack lower lip, grizzled stubble and folds of fat at the neck; ONE pale old smooth curved scar runs from HIS RIGHT temple diagonally along his right cheek to the jaw (viewer LEFT), never jagged; he wears a tar-black oilskin coat fallen open over a dingy unfastened grey linen shirt, and carries a blunt rectangular iron sledgehammer on a straight wooden shaft.
```

### 2.6 老板娘 `innkeeper`

摘要：四十大几，敦实，圆脸通红，小而精明的眼睛，花白褐发拢在亚麻头巾里，袖子卷起，褐色羊毛裙外系一条脏亚麻围裙。

```
INNKEEPER: a stout woman in her late forties, with a round flushed face, small shrewd eyes and greying brown hair tucked under a linen kerchief, sleeves rolled up, a stained linen apron over a brown wool dress.
```

### 2.7 老秤 `laocheng`

摘要：很老很瘦，长而凹的脸，稀疏白发白须，浑浊的眼睛；旧灰羊毛衣。他的秤是西式提杆秤，杆上无刻度。

```
LAOCHENG: a very old, very thin man with a long sunken face, sparse white hair and a thin white beard, deep lines and cloudy pale eyes, in a worn grey wool shirt.
```

### 2.8 阿满 `aman`

摘要：七十来岁，长脸和她哥哥一样，皱纹深，白发裹在白亚麻头巾里，背挺直，深色素羊毛斗篷，目光沉稳而硬。

```
AMAN: an old woman in her seventies with a long face and deep lines like her late brother, white hair wrapped in a white linen head-cloth, a very straight back, a plain dark wool cloak, and a calm, hard, attentive gaze.
```

### 2.9 麻七 `maqi`

摘要：四十来岁，精瘦，麻子窄脸，似笑非笑、缺一颗犬齿，油腻的深色头发到肩、用布条随手一扎，焦油油衣，腰挂短刀，手里一根短棍。

```
MAQI: a wiry man in his forties with a narrow pockmarked face, a sly half-grin missing one canine tooth, greasy dark shoulder-length hair held back with a rag, a tar-stained oilcloth coat, a short knife at his belt and a short cudgel in his hand.
```

### 2.10 各状态的姿态（同一人各状态至少改两样：朝向、头、肩、手）

| 谁 | 状态 | 姿态 | 优先级 |
|---|---|---|---|
| 你 | `normal` | 三分之二朝右，眼从眉下往上看，头略低略歪，一手在胸前攥着包袱带 | P0 |
| 你 | `wary` | 正面，身子后撤，下巴收紧，眼睛眯着斜看左边，一手按在胸口的围巾上 | P0 |
| 你 | `guilty` | 朝左低头，视线落下，一手摸后颈 | P0 |
| 你 | `hard` | 正面挺直，直视，兜帽推到脑后，一手摊开在胸前像在作保 | P0 |
| 你 | `hurt` | 三分之二朝右，弓着身，一手按着缠了布的肋下，布上一小块暗红 | P0 |
| 你 | `down` | 头歪向一侧靠着，眼半闭，一手无力地搭在胸口 | P0 |
| 瓦妮 | `normal` | 几乎正面，重心歪向一边，直视观者掂价，一只粗手刚停下拉领口的系绳 | P0 |
| 瓦妮 | `wary` | 三分之二朝右，回头盯着观者，一手把长刀拔出一截举到胸前 | P0 |
| 瓦妮 | `shaken` | 朝左低头，手里攥着两格钱袋贴在胸口 | P0 |
| 瓦妮 | `hard` | 前倾逼近，正面，一手两指指着观者，下巴压低 | P0 |
| 瓦妮 | `hurt` | 重心偏，咬着牙，左肩上臂缠着渗暗红的布，一手按着那块布 | P0 |
| 瓦妮 | `down` | 头垂下，短发遮住半张脸，一手撑着额头 | P0 |
| 修士 | `normal` | 正侧面朝左，低头看一只手里捻着的绳结 | P0 |
| 修士 | `wary` | 三分之二朝右，抬头从鼻梁上方看观者，捻结的手停住 | P0 |
| 修士 | `shaken` | 正面，闭眼略仰，一手抓着胸口的袍子 | P0 |
| 修士 | `hard` | 正面直立，下巴平，缠绳结的手握成拳举在胸前 | P0 |
| 修士 | `hurt` | 朝左，用牙咬住布条一头，往自己小臂上缠，额角擦伤 | P0 |
| 修士 | `down` | 向后靠倒，头偏向右，眼半闭，一手松开、绳结散落 | P0 |
| 小柯 | `normal` | 身体背过去朝右，回头看观者，一手藏在袖里按在胸口 | P0 |
| 小柯 | `wary` | 正面往后缩，一手缩进袖子挡在嘴前，眼往上翻 | P0 |
| 小柯 | `shaken` | 朝左低头，下巴抵着蜷起的手，眼往旁边瞟 | P0 |
| 小柯 | `hard` | 三分之二朝右，往前探，下巴抬起，一手握着小铁锥立在胸前 | P0 |
| 小柯 | `hurt` | 正面，一只小臂缠着干净布条举在胸前，脸颊擦伤，嘴抿着装没事 | P0 |
| 小柯 | `down` | 侧躺蜷着，头枕在自己手上，眼闭，盖着旧外衣只露头和肩；不画血 | P0 |
| 疤脸 | `press` | 略仰视，俯身探头来数人，下巴微抬，眼睛斜往下看，一手握锤柄、锤头靠在耳边 | P0 |
| 疤脸 | `struck` | 三分之二朝左，头微侧像在听，眼睛失焦，握锤的手松了、锤头垂下 | P0 |
| 疤脸 | `stopped` | 朝右低头，一手按在锤柄顶上，肩膀塌下来 | P0 |
| 疤脸 | `held` | 脸侧贴向船板方向，一只眼往上看，一只别人的手按着他的肩（只画手），额上一道干血痕 | P0 |
| 老板娘 | `normal` | 三分之二朝左，前倾，斜眼看观者，一手捏着围裙角擦手指 | P1 |
| 老板娘 | `rueful` | 正面，往下看，一手拇指按着一枚钉子（按在画外的墙上） | P1 |
| 老秤 | `dying` | 躺着，头陷在枕里，眼闭，一只枯手搭在下巴下的被沿 | P1 |
| 老秤 | `teaching` | 侧头朝右，眼睁一线，嘴微张，一只手抬起像要抓人衣袖 | P1 |
| 阿满 | `normal` | 正面笔直，直视，一手按在斗篷扣处 | P1 |
| 阿满 | `sorrow` | 三分之二朝左，往远处看，按在胸口的手松开垂下 | P1 |
| 麻七 | `normal` | 三分之二朝右，歪头斜眼，拿短棍一端轻敲自己下巴，似笑非笑 | P1 |
| 麻七 | `caught` | 正面，笑停住，眉一挑，短棍停在半空 | P1 |

## 3. 风格标准（主人已选定）

| 用途 | 标准图 | 说明 |
|---|---|---|
| 立绘 | `F:\Git\LiWork\art-raw\CRouge-visual\v3-pilot\candidates\portrait_vani_normal_B.png` | 用它的色彩、表现主义变形、大笔势；**不要**它的露底斑块和滴痕；五官和手要比它更精细 |
| 立绘 | `F:\Git\LiWork\art-raw\CRouge-visual\v3-pilot\candidates\portrait_scar_press_B.png` | 同上；疤脸的长相以它为准 |
| 场景 | `F:\Git\LiWork\art-raw\CRouge-visual\v4-scene\scene_ferry_2.png` | 画法、完成度、干净度的标准；就是 `scene_ferry` 的成品 |
| 场景 | `F:\Git\LiWork\art-raw\CRouge-visual\v4-scene\scene_inn.png` | 同上；就是 `scene_inn` 的成品 |

- 这四张图的实际提示词就在图旁同名 txt 里；本文的 STYLE_PORTRAIT、STYLE_SCENE 照它们写成，并去掉了主人不要的部分。
- 立绘以前两张作风格参考；场景和图标以两张立绘（色彩和光）加 scene_ferry_2（画法和完成度）作参考。
- 瓦妮、疤脸的锚点已按 B 组的长相改写；两人的批量立绘仍要按新取景（第 4.3 节）重画，B 组只作参考，不直接交付。

## 4. 每张图的提示词

### 4.1 立绘

#### 4.1.1 `portrait_you_normal`（P0，重画）

- 内容：三分之二朝右，眼从眉下往上看，头略低略歪，一手在胸前攥着包袱带
- 原图 4:5，工具最大尺寸，不裁，直接缩放，交付 768×960，不透明。
- 风格参考：v3-pilot B 组两张立绘（瓦妮、疤脸）。这是该人物的基准图，先画这张。

```
[STYLE_PORTRAIT]
Single original expressionist oil portrait, unsigned, painted edge to edge on an opaque dark ground with dark empty corners. Oppressive northern late-medieval poverty, a candid interrupted moment. Uneven weathered human beauty, non-ideal asymmetrical features, restrained. Bend and skew the large shapes to tell the story; stretch one side and compress the other. Luminous impasto sweeps and thin scumbles, a few large confident gestures of loaded paint, no little repetitive marks, no stripes across the face. Bold sulphur yellow-green, iron oxide red, bruised lavender and cold turquoise painted against each other directly in the skin and lit forms, off-key and dissonant; rich aubergine and pine shadows; one acid highlight. Merge one shoulder into a great sweeping petrol-blue brush gesture that becomes the background. Refine the eyelids, eyes, nose, mouth, ears, hand anatomy, knuckles and nails, and the construction of worn cloth with precise smaller strokes: every feature readable and anatomically correct, the visible hand with five well-formed fingers. Keep colours distinct and readable, legible even at postage-stamp size. Paint covers the entire canvas: no bare canvas, no exposed orange or ochre ground patches, no scraped-bare areas, no drips, trickles, runs, splashes or splatter. No faceted planes, polish, symmetry or entertainment concept art.

[AVOID3]
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT3]
Vertical 4:5, close chest-up portrait. The whole head inside the frame with about 8% dark empty space above the crown; hairline to chin 34–40% of the canvas height. Exactly one hand in the picture, raised to chest, collar or face height and doing something specific; the other hand out of frame; belt and lower body outside the frame. One key light from one side, the other side sinking into the dark painted ground. No landscape, no other people. Restrained expression carried by gaze, head angle, shoulders and the hand: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
YOU: a man in his early forties, medium height and lean, with a long narrow weathered face, hollow cheeks, heavy eyelids over pale grey-blue eyes, short untidy ash-brown hair greying at the temples, and a short grey-flecked beard; he wears a faded grey-blue wool hood-and-cowl wrapped around his neck and shoulders, a brown coarse wool tunic belted with plain leather, and a rolled bedroll bundle tied with leather straps slung across his back, its strap crossing his chest.

[THIS IMAGE]
State: normal, listening. Three-quarter view turned toward the right of the frame, head slightly lowered and tilted, looking up at us from under his brows, wary but quiet. His one visible hand grips the bedroll strap where it crosses his chest. Light from the right. Light colour: cold grey-blue, with one acid straw note. Ground: dark slate blue and petrol.
```

#### 4.1.2 `portrait_you_wary`（P0，重画）

- 内容：正面，身子后撤，下巴收紧，眼睛眯着斜看左边，一手按在胸口的围巾上
- 原图 4:5，工具最大尺寸，不裁，直接缩放，交付 768×960，不透明。
- 风格参考：v3-pilot B 组两张立绘（瓦妮、疤脸）。人物参考：portrait_you_normal（同一张脸、发型、疤、衣物）。

```
[STYLE_PORTRAIT]
Single original expressionist oil portrait, unsigned, painted edge to edge on an opaque dark ground with dark empty corners. Oppressive northern late-medieval poverty, a candid interrupted moment. Uneven weathered human beauty, non-ideal asymmetrical features, restrained. Bend and skew the large shapes to tell the story; stretch one side and compress the other. Luminous impasto sweeps and thin scumbles, a few large confident gestures of loaded paint, no little repetitive marks, no stripes across the face. Bold sulphur yellow-green, iron oxide red, bruised lavender and cold turquoise painted against each other directly in the skin and lit forms, off-key and dissonant; rich aubergine and pine shadows; one acid highlight. Merge one shoulder into a great sweeping petrol-blue brush gesture that becomes the background. Refine the eyelids, eyes, nose, mouth, ears, hand anatomy, knuckles and nails, and the construction of worn cloth with precise smaller strokes: every feature readable and anatomically correct, the visible hand with five well-formed fingers. Keep colours distinct and readable, legible even at postage-stamp size. Paint covers the entire canvas: no bare canvas, no exposed orange or ochre ground patches, no scraped-bare areas, no drips, trickles, runs, splashes or splatter. No faceted planes, polish, symmetry or entertainment concept art.

[AVOID3]
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT3]
Vertical 4:5, close chest-up portrait. The whole head inside the frame with about 8% dark empty space above the crown; hairline to chin 34–40% of the canvas height. Exactly one hand in the picture, raised to chest, collar or face height and doing something specific; the other hand out of frame; belt and lower body outside the frame. One key light from one side, the other side sinking into the dark painted ground. No landscape, no other people. Restrained expression carried by gaze, head angle, shoulders and the hand: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
YOU: a man in his early forties, medium height and lean, with a long narrow weathered face, hollow cheeks, heavy eyelids over pale grey-blue eyes, short untidy ash-brown hair greying at the temples, and a short grey-flecked beard; he wears a faded grey-blue wool hood-and-cowl wrapped around his neck and shoulders, a brown coarse wool tunic belted with plain leather, and a rolled bedroll bundle tied with leather straps slung across his back, its strap crossing his chest.

[THIS IMAGE]
Same person as the reference image: same face, same hair, same marks, same clothes. State: wary. Nearly frontal but drawn back, chin tucked in, eyes narrowed and sliding toward the left of the frame as if checking who else is listening. One hand holds the hood-scarf closed at his throat. Light from the left. Light colour: cold grey-blue, with one acid straw note. Ground: dark slate blue and petrol.
```

#### 4.1.3 `portrait_you_guilty`（P0，重画）

- 内容：朝左低头，视线落下，一手摸后颈
- 原图 4:5，工具最大尺寸，不裁，直接缩放，交付 768×960，不透明。
- 风格参考：v3-pilot B 组两张立绘（瓦妮、疤脸）。人物参考：portrait_you_normal（同一张脸、发型、疤、衣物）。

```
[STYLE_PORTRAIT]
Single original expressionist oil portrait, unsigned, painted edge to edge on an opaque dark ground with dark empty corners. Oppressive northern late-medieval poverty, a candid interrupted moment. Uneven weathered human beauty, non-ideal asymmetrical features, restrained. Bend and skew the large shapes to tell the story; stretch one side and compress the other. Luminous impasto sweeps and thin scumbles, a few large confident gestures of loaded paint, no little repetitive marks, no stripes across the face. Bold sulphur yellow-green, iron oxide red, bruised lavender and cold turquoise painted against each other directly in the skin and lit forms, off-key and dissonant; rich aubergine and pine shadows; one acid highlight. Merge one shoulder into a great sweeping petrol-blue brush gesture that becomes the background. Refine the eyelids, eyes, nose, mouth, ears, hand anatomy, knuckles and nails, and the construction of worn cloth with precise smaller strokes: every feature readable and anatomically correct, the visible hand with five well-formed fingers. Keep colours distinct and readable, legible even at postage-stamp size. Paint covers the entire canvas: no bare canvas, no exposed orange or ochre ground patches, no scraped-bare areas, no drips, trickles, runs, splashes or splatter. No faceted planes, polish, symmetry or entertainment concept art.

[AVOID3]
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT3]
Vertical 4:5, close chest-up portrait. The whole head inside the frame with about 8% dark empty space above the crown; hairline to chin 34–40% of the canvas height. Exactly one hand in the picture, raised to chest, collar or face height and doing something specific; the other hand out of frame; belt and lower body outside the frame. One key light from one side, the other side sinking into the dark painted ground. No landscape, no other people. Restrained expression carried by gaze, head angle, shoulders and the hand: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
YOU: a man in his early forties, medium height and lean, with a long narrow weathered face, hollow cheeks, heavy eyelids over pale grey-blue eyes, short untidy ash-brown hair greying at the temples, and a short grey-flecked beard; he wears a faded grey-blue wool hood-and-cowl wrapped around his neck and shoulders, a brown coarse wool tunic belted with plain leather, and a rolled bedroll bundle tied with leather straps slung across his back, its strap crossing his chest.

[THIS IMAGE]
Same person as the reference image: same face, same hair, same marks, same clothes. State: guilty, caught in an old lie. Turned toward the left of the frame, head bowed, gaze dropped; one hand rubs the back of his neck under the hood, elbow raised. His eyes in shadow. Light from the left on his hand and brow. Light colour: cold grey-blue, with one acid straw note. Ground: dark slate blue and petrol.
```

#### 4.1.4 `portrait_you_hard`（P0，重画）

- 内容：正面挺直，直视，兜帽推到脑后，一手摊开在胸前像在作保
- 原图 4:5，工具最大尺寸，不裁，直接缩放，交付 768×960，不透明。
- 风格参考：v3-pilot B 组两张立绘（瓦妮、疤脸）。人物参考：portrait_you_normal（同一张脸、发型、疤、衣物）。

```
[STYLE_PORTRAIT]
Single original expressionist oil portrait, unsigned, painted edge to edge on an opaque dark ground with dark empty corners. Oppressive northern late-medieval poverty, a candid interrupted moment. Uneven weathered human beauty, non-ideal asymmetrical features, restrained. Bend and skew the large shapes to tell the story; stretch one side and compress the other. Luminous impasto sweeps and thin scumbles, a few large confident gestures of loaded paint, no little repetitive marks, no stripes across the face. Bold sulphur yellow-green, iron oxide red, bruised lavender and cold turquoise painted against each other directly in the skin and lit forms, off-key and dissonant; rich aubergine and pine shadows; one acid highlight. Merge one shoulder into a great sweeping petrol-blue brush gesture that becomes the background. Refine the eyelids, eyes, nose, mouth, ears, hand anatomy, knuckles and nails, and the construction of worn cloth with precise smaller strokes: every feature readable and anatomically correct, the visible hand with five well-formed fingers. Keep colours distinct and readable, legible even at postage-stamp size. Paint covers the entire canvas: no bare canvas, no exposed orange or ochre ground patches, no scraped-bare areas, no drips, trickles, runs, splashes or splatter. No faceted planes, polish, symmetry or entertainment concept art.

[AVOID3]
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT3]
Vertical 4:5, close chest-up portrait. The whole head inside the frame with about 8% dark empty space above the crown; hairline to chin 34–40% of the canvas height. Exactly one hand in the picture, raised to chest, collar or face height and doing something specific; the other hand out of frame; belt and lower body outside the frame. One key light from one side, the other side sinking into the dark painted ground. No landscape, no other people. Restrained expression carried by gaze, head angle, shoulders and the hand: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
YOU: a man in his early forties, medium height and lean, with a long narrow weathered face, hollow cheeks, heavy eyelids over pale grey-blue eyes, short untidy ash-brown hair greying at the temples, and a short grey-flecked beard; he wears a faded grey-blue wool hood-and-cowl wrapped around his neck and shoulders, a brown coarse wool tunic belted with plain leather, and a rolled bedroll bundle tied with leather straps slung across his back, its strap crossing his chest.

[THIS IMAGE]
Same person as the reference image: same face, same hair, same marks, same clothes. State: firm, owning his word. Frontal and upright, chin level, looking straight at us; the hood pushed back; one open hand raised flat at chest height, palm toward us, as if swearing to what he says. Light from the front left. Light colour: cold grey-blue, with one acid straw note. Ground: dark slate blue and petrol.
```

#### 4.1.5 `portrait_you_hurt`（P0，重画）

- 内容：三分之二朝右，弓着身，一手按着缠了布的肋下，布上一小块暗红
- 原图 4:5，工具最大尺寸，不裁，直接缩放，交付 768×960，不透明。
- 风格参考：v3-pilot B 组两张立绘（瓦妮、疤脸）。人物参考：portrait_you_normal（同一张脸、发型、疤、衣物）。

```
[STYLE_PORTRAIT]
Single original expressionist oil portrait, unsigned, painted edge to edge on an opaque dark ground with dark empty corners. Oppressive northern late-medieval poverty, a candid interrupted moment. Uneven weathered human beauty, non-ideal asymmetrical features, restrained. Bend and skew the large shapes to tell the story; stretch one side and compress the other. Luminous impasto sweeps and thin scumbles, a few large confident gestures of loaded paint, no little repetitive marks, no stripes across the face. Bold sulphur yellow-green, iron oxide red, bruised lavender and cold turquoise painted against each other directly in the skin and lit forms, off-key and dissonant; rich aubergine and pine shadows; one acid highlight. Merge one shoulder into a great sweeping petrol-blue brush gesture that becomes the background. Refine the eyelids, eyes, nose, mouth, ears, hand anatomy, knuckles and nails, and the construction of worn cloth with precise smaller strokes: every feature readable and anatomically correct, the visible hand with five well-formed fingers. Keep colours distinct and readable, legible even at postage-stamp size. Paint covers the entire canvas: no bare canvas, no exposed orange or ochre ground patches, no scraped-bare areas, no drips, trickles, runs, splashes or splatter. No faceted planes, polish, symmetry or entertainment concept art.

[AVOID3]
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT3]
Vertical 4:5, close chest-up portrait. The whole head inside the frame with about 8% dark empty space above the crown; hairline to chin 34–40% of the canvas height. Exactly one hand in the picture, raised to chest, collar or face height and doing something specific; the other hand out of frame; belt and lower body outside the frame. One key light from one side, the other side sinking into the dark painted ground. No landscape, no other people. Restrained expression carried by gaze, head angle, shoulders and the hand: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
YOU: a man in his early forties, medium height and lean, with a long narrow weathered face, hollow cheeks, heavy eyelids over pale grey-blue eyes, short untidy ash-brown hair greying at the temples, and a short grey-flecked beard; he wears a faded grey-blue wool hood-and-cowl wrapped around his neck and shoulders, a brown coarse wool tunic belted with plain leather, and a rolled bedroll bundle tied with leather straps slung across his back, its strap crossing his chest.

[THIS IMAGE]
Same person as the reference image: same face, same hair, same marks, same clothes. State: hurt. Three-quarter view toward the right, hunched forward; his one visible hand presses grey linen binding at his ribs with a palm-sized dull dark-red patch. Face drawn and pale, lips pressed, a scrape on the temple. Restrained, not gory. Light from the right. Light colour: cold grey-blue, with one acid straw note. Ground: dark slate blue and petrol.
```

#### 4.1.6 `portrait_you_down`（P0，重画）

- 内容：头歪向一侧靠着，眼半闭，一手无力地搭在胸口
- 原图 4:5，工具最大尺寸，不裁，直接缩放，交付 768×960，不透明。
- 风格参考：v3-pilot B 组两张立绘（瓦妮、疤脸）。人物参考：portrait_you_normal（同一张脸、发型、疤、衣物）。

```
[STYLE_PORTRAIT]
Single original expressionist oil portrait, unsigned, painted edge to edge on an opaque dark ground with dark empty corners. Oppressive northern late-medieval poverty, a candid interrupted moment. Uneven weathered human beauty, non-ideal asymmetrical features, restrained. Bend and skew the large shapes to tell the story; stretch one side and compress the other. Luminous impasto sweeps and thin scumbles, a few large confident gestures of loaded paint, no little repetitive marks, no stripes across the face. Bold sulphur yellow-green, iron oxide red, bruised lavender and cold turquoise painted against each other directly in the skin and lit forms, off-key and dissonant; rich aubergine and pine shadows; one acid highlight. Merge one shoulder into a great sweeping petrol-blue brush gesture that becomes the background. Refine the eyelids, eyes, nose, mouth, ears, hand anatomy, knuckles and nails, and the construction of worn cloth with precise smaller strokes: every feature readable and anatomically correct, the visible hand with five well-formed fingers. Keep colours distinct and readable, legible even at postage-stamp size. Paint covers the entire canvas: no bare canvas, no exposed orange or ochre ground patches, no scraped-bare areas, no drips, trickles, runs, splashes or splatter. No faceted planes, polish, symmetry or entertainment concept art.

[AVOID3]
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT3]
Vertical 4:5, close chest-up portrait. The whole head inside the frame with about 8% dark empty space above the crown; hairline to chin 34–40% of the canvas height. Exactly one hand in the picture, raised to chest, collar or face height and doing something specific; the other hand out of frame; belt and lower body outside the frame. One key light from one side, the other side sinking into the dark painted ground. No landscape, no other people. Restrained expression carried by gaze, head angle, shoulders and the hand: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
YOU: a man in his early forties, medium height and lean, with a long narrow weathered face, hollow cheeks, heavy eyelids over pale grey-blue eyes, short untidy ash-brown hair greying at the temples, and a short grey-flecked beard; he wears a faded grey-blue wool hood-and-cowl wrapped around his neck and shoulders, a brown coarse wool tunic belted with plain leather, and a rolled bedroll bundle tied with leather straps slung across his back, its strap crossing his chest.

[THIS IMAGE]
Same person as the reference image: same face, same hair, same marks, same clothes. State: down, barely conscious. Slumped, head fallen sideways against something dark, eyes half closed, mouth slack; one hand lies limp on his chest over stained linen binding. Colours drained and greyer than his other pictures. Restrained. Weak light from above left. Light colour: cold grey-blue, with one acid straw note. Ground: dark slate blue and petrol.
```

#### 4.1.7 `portrait_vani_normal`（P0，重画）

- 内容：几乎正面，重心歪向一边，直视观者掂价，一只粗手刚停下拉领口的系绳
- 原图 4:5，工具最大尺寸，不裁，直接缩放，交付 768×960，不透明。
- 风格参考：v3-pilot B 组两张立绘（瓦妮、疤脸）。这是该人物的基准图，先画这张。

```
[STYLE_PORTRAIT]
Single original expressionist oil portrait, unsigned, painted edge to edge on an opaque dark ground with dark empty corners. Oppressive northern late-medieval poverty, a candid interrupted moment. Uneven weathered human beauty, non-ideal asymmetrical features, restrained. Bend and skew the large shapes to tell the story; stretch one side and compress the other. Luminous impasto sweeps and thin scumbles, a few large confident gestures of loaded paint, no little repetitive marks, no stripes across the face. Bold sulphur yellow-green, iron oxide red, bruised lavender and cold turquoise painted against each other directly in the skin and lit forms, off-key and dissonant; rich aubergine and pine shadows; one acid highlight. Merge one shoulder into a great sweeping petrol-blue brush gesture that becomes the background. Refine the eyelids, eyes, nose, mouth, ears, hand anatomy, knuckles and nails, and the construction of worn cloth with precise smaller strokes: every feature readable and anatomically correct, the visible hand with five well-formed fingers. Keep colours distinct and readable, legible even at postage-stamp size. Paint covers the entire canvas: no bare canvas, no exposed orange or ochre ground patches, no scraped-bare areas, no drips, trickles, runs, splashes or splatter. No faceted planes, polish, symmetry or entertainment concept art.

[AVOID3]
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT3]
Vertical 4:5, close chest-up portrait. The whole head inside the frame with about 8% dark empty space above the crown; hairline to chin 34–40% of the canvas height. Exactly one hand in the picture, raised to chest, collar or face height and doing something specific; the other hand out of frame; belt and lower body outside the frame. One key light from one side, the other side sinking into the dark painted ground. No landscape, no other people. Restrained expression carried by gaze, head angle, shoulders and the hand: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
VANI: a distinctly womanly, powerful, broad, stocky working woman aged 34, the strongest of the group, with a labourer's thick neck and heavy round cheeks on a square jaw, uneven puffy eyelids with one slightly higher, pale grey eyes, a broad once-broken nose bent sideways, a soft fold under the chin, dry full lips, windburn and freckles, a fine pale old scar through HER LEFT eyebrow (viewer right), and chopped dark straw-blond hair cut untidily short around the ears; no make-up. She wears a faded rust-red padded wool coat with soft sagging quilting and a plain lace cord at the collar, under a small dark worn leather vest, no armour; at her belt a heavy straight-backed single-edged long knife and a leather purse with two separate pouches.

[THIS IMAGE]
State: normal. She has just stopped pulling at the cord of her worn collar, hearing a dubious price; her big chapped right hand holds the cord loosely at her collarbone. Head almost frontal, weight tipped sideways, looking straight at us with alert appraisal. Light from the left. Light colour: warm firelight, piercing straw yellow against violet. Ground: dark green and rust.
```

#### 4.1.8 `portrait_vani_wary`（P0，重画）

- 内容：三分之二朝右，回头盯着观者，一手把长刀拔出一截举到胸前
- 原图 4:5，工具最大尺寸，不裁，直接缩放，交付 768×960，不透明。
- 风格参考：v3-pilot B 组两张立绘（瓦妮、疤脸）。人物参考：portrait_vani_normal（同一张脸、发型、疤、衣物）。

```
[STYLE_PORTRAIT]
Single original expressionist oil portrait, unsigned, painted edge to edge on an opaque dark ground with dark empty corners. Oppressive northern late-medieval poverty, a candid interrupted moment. Uneven weathered human beauty, non-ideal asymmetrical features, restrained. Bend and skew the large shapes to tell the story; stretch one side and compress the other. Luminous impasto sweeps and thin scumbles, a few large confident gestures of loaded paint, no little repetitive marks, no stripes across the face. Bold sulphur yellow-green, iron oxide red, bruised lavender and cold turquoise painted against each other directly in the skin and lit forms, off-key and dissonant; rich aubergine and pine shadows; one acid highlight. Merge one shoulder into a great sweeping petrol-blue brush gesture that becomes the background. Refine the eyelids, eyes, nose, mouth, ears, hand anatomy, knuckles and nails, and the construction of worn cloth with precise smaller strokes: every feature readable and anatomically correct, the visible hand with five well-formed fingers. Keep colours distinct and readable, legible even at postage-stamp size. Paint covers the entire canvas: no bare canvas, no exposed orange or ochre ground patches, no scraped-bare areas, no drips, trickles, runs, splashes or splatter. No faceted planes, polish, symmetry or entertainment concept art.

[AVOID3]
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT3]
Vertical 4:5, close chest-up portrait. The whole head inside the frame with about 8% dark empty space above the crown; hairline to chin 34–40% of the canvas height. Exactly one hand in the picture, raised to chest, collar or face height and doing something specific; the other hand out of frame; belt and lower body outside the frame. One key light from one side, the other side sinking into the dark painted ground. No landscape, no other people. Restrained expression carried by gaze, head angle, shoulders and the hand: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
VANI: a distinctly womanly, powerful, broad, stocky working woman aged 34, the strongest of the group, with a labourer's thick neck and heavy round cheeks on a square jaw, uneven puffy eyelids with one slightly higher, pale grey eyes, a broad once-broken nose bent sideways, a soft fold under the chin, dry full lips, windburn and freckles, a fine pale old scar through HER LEFT eyebrow (viewer right), and chopped dark straw-blond hair cut untidily short around the ears; no make-up. She wears a faded rust-red padded wool coat with soft sagging quilting and a plain lace cord at the collar, under a small dark worn leather vest, no armour; at her belt a heavy straight-backed single-edged long knife and a leather purse with two separate pouches.

[THIS IMAGE]
Same person as the reference image: same face, same hair, same marks, same clothes. State: wary. Turned three-quarters toward the right, one shoulder forward, she looks back over that shoulder at us, eyes hard and narrowed, mouth shut; she has half-drawn the long knife, so its wooden grip in her fist and the first hand-width of plain blade rise into the frame at chest height. Light from the right. Light colour: warm firelight, piercing straw yellow against violet. Ground: dark green and rust.
```

#### 4.1.9 `portrait_vani_shaken`（P0，重画）

- 内容：朝左低头，手里攥着两格钱袋贴在胸口
- 原图 4:5，工具最大尺寸，不裁，直接缩放，交付 768×960，不透明。
- 风格参考：v3-pilot B 组两张立绘（瓦妮、疤脸）。人物参考：portrait_vani_normal（同一张脸、发型、疤、衣物）。

```
[STYLE_PORTRAIT]
Single original expressionist oil portrait, unsigned, painted edge to edge on an opaque dark ground with dark empty corners. Oppressive northern late-medieval poverty, a candid interrupted moment. Uneven weathered human beauty, non-ideal asymmetrical features, restrained. Bend and skew the large shapes to tell the story; stretch one side and compress the other. Luminous impasto sweeps and thin scumbles, a few large confident gestures of loaded paint, no little repetitive marks, no stripes across the face. Bold sulphur yellow-green, iron oxide red, bruised lavender and cold turquoise painted against each other directly in the skin and lit forms, off-key and dissonant; rich aubergine and pine shadows; one acid highlight. Merge one shoulder into a great sweeping petrol-blue brush gesture that becomes the background. Refine the eyelids, eyes, nose, mouth, ears, hand anatomy, knuckles and nails, and the construction of worn cloth with precise smaller strokes: every feature readable and anatomically correct, the visible hand with five well-formed fingers. Keep colours distinct and readable, legible even at postage-stamp size. Paint covers the entire canvas: no bare canvas, no exposed orange or ochre ground patches, no scraped-bare areas, no drips, trickles, runs, splashes or splatter. No faceted planes, polish, symmetry or entertainment concept art.

[AVOID3]
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT3]
Vertical 4:5, close chest-up portrait. The whole head inside the frame with about 8% dark empty space above the crown; hairline to chin 34–40% of the canvas height. Exactly one hand in the picture, raised to chest, collar or face height and doing something specific; the other hand out of frame; belt and lower body outside the frame. One key light from one side, the other side sinking into the dark painted ground. No landscape, no other people. Restrained expression carried by gaze, head angle, shoulders and the hand: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
VANI: a distinctly womanly, powerful, broad, stocky working woman aged 34, the strongest of the group, with a labourer's thick neck and heavy round cheeks on a square jaw, uneven puffy eyelids with one slightly higher, pale grey eyes, a broad once-broken nose bent sideways, a soft fold under the chin, dry full lips, windburn and freckles, a fine pale old scar through HER LEFT eyebrow (viewer right), and chopped dark straw-blond hair cut untidily short around the ears; no make-up. She wears a faded rust-red padded wool coat with soft sagging quilting and a plain lace cord at the collar, under a small dark worn leather vest, no armour; at her belt a heavy straight-backed single-edged long knife and a leather purse with two separate pouches.

[THIS IMAGE]
Same person as the reference image: same face, same hair, same marks, same clothes. State: shaken, an old memory surfacing. Turned toward the left of the frame, head lowered, jaw no longer set; one hand holds the two-pouch leather purse pressed against her chest, thumb on the pouch she never touches. Face half in shadow. Low light from the left. Light colour: warm firelight, piercing straw yellow against violet. Ground: dark green and rust.
```

#### 4.1.10 `portrait_vani_hard`（P0，重画）

- 内容：前倾逼近，正面，一手两指指着观者，下巴压低
- 原图 4:5，工具最大尺寸，不裁，直接缩放，交付 768×960，不透明。
- 风格参考：v3-pilot B 组两张立绘（瓦妮、疤脸）。人物参考：portrait_vani_normal（同一张脸、发型、疤、衣物）。

```
[STYLE_PORTRAIT]
Single original expressionist oil portrait, unsigned, painted edge to edge on an opaque dark ground with dark empty corners. Oppressive northern late-medieval poverty, a candid interrupted moment. Uneven weathered human beauty, non-ideal asymmetrical features, restrained. Bend and skew the large shapes to tell the story; stretch one side and compress the other. Luminous impasto sweeps and thin scumbles, a few large confident gestures of loaded paint, no little repetitive marks, no stripes across the face. Bold sulphur yellow-green, iron oxide red, bruised lavender and cold turquoise painted against each other directly in the skin and lit forms, off-key and dissonant; rich aubergine and pine shadows; one acid highlight. Merge one shoulder into a great sweeping petrol-blue brush gesture that becomes the background. Refine the eyelids, eyes, nose, mouth, ears, hand anatomy, knuckles and nails, and the construction of worn cloth with precise smaller strokes: every feature readable and anatomically correct, the visible hand with five well-formed fingers. Keep colours distinct and readable, legible even at postage-stamp size. Paint covers the entire canvas: no bare canvas, no exposed orange or ochre ground patches, no scraped-bare areas, no drips, trickles, runs, splashes or splatter. No faceted planes, polish, symmetry or entertainment concept art.

[AVOID3]
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT3]
Vertical 4:5, close chest-up portrait. The whole head inside the frame with about 8% dark empty space above the crown; hairline to chin 34–40% of the canvas height. Exactly one hand in the picture, raised to chest, collar or face height and doing something specific; the other hand out of frame; belt and lower body outside the frame. One key light from one side, the other side sinking into the dark painted ground. No landscape, no other people. Restrained expression carried by gaze, head angle, shoulders and the hand: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
VANI: a distinctly womanly, powerful, broad, stocky working woman aged 34, the strongest of the group, with a labourer's thick neck and heavy round cheeks on a square jaw, uneven puffy eyelids with one slightly higher, pale grey eyes, a broad once-broken nose bent sideways, a soft fold under the chin, dry full lips, windburn and freckles, a fine pale old scar through HER LEFT eyebrow (viewer right), and chopped dark straw-blond hair cut untidily short around the ears; no make-up. She wears a faded rust-red padded wool coat with soft sagging quilting and a plain lace cord at the collar, under a small dark worn leather vest, no armour; at her belt a heavy straight-backed single-edged long knife and a leather purse with two separate pouches.

[THIS IMAGE]
Same person as the reference image: same face, same hair, same marks, same clothes. State: hard, calling in a debt. Leaning toward us, filling the frame, chin lowered, eyes level and cold; one hand raised, two fingers pointing at us. Hard light from the left. Light colour: warm firelight, piercing straw yellow against violet. Ground: dark green and rust.
```

#### 4.1.11 `portrait_vani_hurt`（P0，重画）

- 内容：重心偏，咬着牙，左肩上臂缠着渗暗红的布，一手按着那块布
- 原图 4:5，工具最大尺寸，不裁，直接缩放，交付 768×960，不透明。
- 风格参考：v3-pilot B 组两张立绘（瓦妮、疤脸）。人物参考：portrait_vani_normal（同一张脸、发型、疤、衣物）。

```
[STYLE_PORTRAIT]
Single original expressionist oil portrait, unsigned, painted edge to edge on an opaque dark ground with dark empty corners. Oppressive northern late-medieval poverty, a candid interrupted moment. Uneven weathered human beauty, non-ideal asymmetrical features, restrained. Bend and skew the large shapes to tell the story; stretch one side and compress the other. Luminous impasto sweeps and thin scumbles, a few large confident gestures of loaded paint, no little repetitive marks, no stripes across the face. Bold sulphur yellow-green, iron oxide red, bruised lavender and cold turquoise painted against each other directly in the skin and lit forms, off-key and dissonant; rich aubergine and pine shadows; one acid highlight. Merge one shoulder into a great sweeping petrol-blue brush gesture that becomes the background. Refine the eyelids, eyes, nose, mouth, ears, hand anatomy, knuckles and nails, and the construction of worn cloth with precise smaller strokes: every feature readable and anatomically correct, the visible hand with five well-formed fingers. Keep colours distinct and readable, legible even at postage-stamp size. Paint covers the entire canvas: no bare canvas, no exposed orange or ochre ground patches, no scraped-bare areas, no drips, trickles, runs, splashes or splatter. No faceted planes, polish, symmetry or entertainment concept art.

[AVOID3]
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT3]
Vertical 4:5, close chest-up portrait. The whole head inside the frame with about 8% dark empty space above the crown; hairline to chin 34–40% of the canvas height. Exactly one hand in the picture, raised to chest, collar or face height and doing something specific; the other hand out of frame; belt and lower body outside the frame. One key light from one side, the other side sinking into the dark painted ground. No landscape, no other people. Restrained expression carried by gaze, head angle, shoulders and the hand: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
VANI: a distinctly womanly, powerful, broad, stocky working woman aged 34, the strongest of the group, with a labourer's thick neck and heavy round cheeks on a square jaw, uneven puffy eyelids with one slightly higher, pale grey eyes, a broad once-broken nose bent sideways, a soft fold under the chin, dry full lips, windburn and freckles, a fine pale old scar through HER LEFT eyebrow (viewer right), and chopped dark straw-blond hair cut untidily short around the ears; no make-up. She wears a faded rust-red padded wool coat with soft sagging quilting and a plain lace cord at the collar, under a small dark worn leather vest, no armour; at her belt a heavy straight-backed single-edged long knife and a leather purse with two separate pouches.

[THIS IMAGE]
Same person as the reference image: same face, same hair, same marks, same clothes. State: hurt, still standing. Shoulders tilted, head turned a little to her right and lowered, jaw clenched; her left shoulder bound with grey linen soaked with a dull dark-red patch the size of a palm, and her right hand presses on it. Dirt and a small cut on her cheekbone. Restrained, not gory. Light from the right. Light colour: warm firelight, piercing straw yellow against violet. Ground: dark green and rust.
```

#### 4.1.12 `portrait_vani_down`（P0，重画）

- 内容：头垂下，短发遮住半张脸，一手撑着额头
- 原图 4:5，工具最大尺寸，不裁，直接缩放，交付 768×960，不透明。
- 风格参考：v3-pilot B 组两张立绘（瓦妮、疤脸）。人物参考：portrait_vani_normal（同一张脸、发型、疤、衣物）。

```
[STYLE_PORTRAIT]
Single original expressionist oil portrait, unsigned, painted edge to edge on an opaque dark ground with dark empty corners. Oppressive northern late-medieval poverty, a candid interrupted moment. Uneven weathered human beauty, non-ideal asymmetrical features, restrained. Bend and skew the large shapes to tell the story; stretch one side and compress the other. Luminous impasto sweeps and thin scumbles, a few large confident gestures of loaded paint, no little repetitive marks, no stripes across the face. Bold sulphur yellow-green, iron oxide red, bruised lavender and cold turquoise painted against each other directly in the skin and lit forms, off-key and dissonant; rich aubergine and pine shadows; one acid highlight. Merge one shoulder into a great sweeping petrol-blue brush gesture that becomes the background. Refine the eyelids, eyes, nose, mouth, ears, hand anatomy, knuckles and nails, and the construction of worn cloth with precise smaller strokes: every feature readable and anatomically correct, the visible hand with five well-formed fingers. Keep colours distinct and readable, legible even at postage-stamp size. Paint covers the entire canvas: no bare canvas, no exposed orange or ochre ground patches, no scraped-bare areas, no drips, trickles, runs, splashes or splatter. No faceted planes, polish, symmetry or entertainment concept art.

[AVOID3]
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT3]
Vertical 4:5, close chest-up portrait. The whole head inside the frame with about 8% dark empty space above the crown; hairline to chin 34–40% of the canvas height. Exactly one hand in the picture, raised to chest, collar or face height and doing something specific; the other hand out of frame; belt and lower body outside the frame. One key light from one side, the other side sinking into the dark painted ground. No landscape, no other people. Restrained expression carried by gaze, head angle, shoulders and the hand: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
VANI: a distinctly womanly, powerful, broad, stocky working woman aged 34, the strongest of the group, with a labourer's thick neck and heavy round cheeks on a square jaw, uneven puffy eyelids with one slightly higher, pale grey eyes, a broad once-broken nose bent sideways, a soft fold under the chin, dry full lips, windburn and freckles, a fine pale old scar through HER LEFT eyebrow (viewer right), and chopped dark straw-blond hair cut untidily short around the ears; no make-up. She wears a faded rust-red padded wool coat with soft sagging quilting and a plain lace cord at the collar, under a small dark worn leather vest, no armour; at her belt a heavy straight-backed single-edged long knife and a leather purse with two separate pouches.

[THIS IMAGE]
Same person as the reference image: same face, same hair, same marks, same clothes. State: down. Head hanging, short hair falling over half her face; one hand braced against her forehead, elbow out; stained grey linen on the shoulder. Colours drained and greyer than her other pictures. Restrained. Weak light from above right. Light colour: warm firelight, piercing straw yellow against violet. Ground: dark green and rust.
```

#### 4.1.13 `portrait_monk_normal`（P0，重画）

- 内容：正侧面朝左，低头看一只手里捻着的绳结
- 原图 4:5，工具最大尺寸，不裁，直接缩放，交付 768×960，不透明。
- 风格参考：v3-pilot B 组两张立绘（瓦妮、疤脸）。这是该人物的基准图，先画这张。

```
[STYLE_PORTRAIT]
Single original expressionist oil portrait, unsigned, painted edge to edge on an opaque dark ground with dark empty corners. Oppressive northern late-medieval poverty, a candid interrupted moment. Uneven weathered human beauty, non-ideal asymmetrical features, restrained. Bend and skew the large shapes to tell the story; stretch one side and compress the other. Luminous impasto sweeps and thin scumbles, a few large confident gestures of loaded paint, no little repetitive marks, no stripes across the face. Bold sulphur yellow-green, iron oxide red, bruised lavender and cold turquoise painted against each other directly in the skin and lit forms, off-key and dissonant; rich aubergine and pine shadows; one acid highlight. Merge one shoulder into a great sweeping petrol-blue brush gesture that becomes the background. Refine the eyelids, eyes, nose, mouth, ears, hand anatomy, knuckles and nails, and the construction of worn cloth with precise smaller strokes: every feature readable and anatomically correct, the visible hand with five well-formed fingers. Keep colours distinct and readable, legible even at postage-stamp size. Paint covers the entire canvas: no bare canvas, no exposed orange or ochre ground patches, no scraped-bare areas, no drips, trickles, runs, splashes or splatter. No faceted planes, polish, symmetry or entertainment concept art.

[AVOID3]
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT3]
Vertical 4:5, close chest-up portrait. The whole head inside the frame with about 8% dark empty space above the crown; hairline to chin 34–40% of the canvas height. Exactly one hand in the picture, raised to chest, collar or face height and doing something specific; the other hand out of frame; belt and lower body outside the frame. One key light from one side, the other side sinking into the dark painted ground. No landscape, no other people. Restrained expression carried by gaze, head angle, shoulders and the hand: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
MONK: a thin, tall, slightly stooped man of about fifty, with a long gaunt face, a high hooked nose, deep-set pale grey eyes, a shaved head with grey stubble growing back, grey stubble on his jaw and hollow cheeks; he wears a coarse undyed grey-brown wool monk's habit with the hood down on his shoulders and a plain hemp rope belt, a long black cord tied with many knots of different sizes wound around his left wrist and forearm, and a cloth pouch at his belt from which a small stone mortar and wooden pestle show; his fingertips are stained green-brown by herbs.

[THIS IMAGE]
State: normal. Clean profile facing the left of the frame, head bowed; he looks down at one hand raised to chest height, thumb and finger pinching one knot of the black cord wound on that wrist, counting. Light from the left on his profile. Light colour: pale grey-green, cold. Ground: dark teal mottled with aubergine.
```

#### 4.1.14 `portrait_monk_wary`（P0，重画）

- 内容：三分之二朝右，抬头从鼻梁上方看观者，捻结的手停住
- 原图 4:5，工具最大尺寸，不裁，直接缩放，交付 768×960，不透明。
- 风格参考：v3-pilot B 组两张立绘（瓦妮、疤脸）。人物参考：portrait_monk_normal（同一张脸、发型、疤、衣物）。

```
[STYLE_PORTRAIT]
Single original expressionist oil portrait, unsigned, painted edge to edge on an opaque dark ground with dark empty corners. Oppressive northern late-medieval poverty, a candid interrupted moment. Uneven weathered human beauty, non-ideal asymmetrical features, restrained. Bend and skew the large shapes to tell the story; stretch one side and compress the other. Luminous impasto sweeps and thin scumbles, a few large confident gestures of loaded paint, no little repetitive marks, no stripes across the face. Bold sulphur yellow-green, iron oxide red, bruised lavender and cold turquoise painted against each other directly in the skin and lit forms, off-key and dissonant; rich aubergine and pine shadows; one acid highlight. Merge one shoulder into a great sweeping petrol-blue brush gesture that becomes the background. Refine the eyelids, eyes, nose, mouth, ears, hand anatomy, knuckles and nails, and the construction of worn cloth with precise smaller strokes: every feature readable and anatomically correct, the visible hand with five well-formed fingers. Keep colours distinct and readable, legible even at postage-stamp size. Paint covers the entire canvas: no bare canvas, no exposed orange or ochre ground patches, no scraped-bare areas, no drips, trickles, runs, splashes or splatter. No faceted planes, polish, symmetry or entertainment concept art.

[AVOID3]
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT3]
Vertical 4:5, close chest-up portrait. The whole head inside the frame with about 8% dark empty space above the crown; hairline to chin 34–40% of the canvas height. Exactly one hand in the picture, raised to chest, collar or face height and doing something specific; the other hand out of frame; belt and lower body outside the frame. One key light from one side, the other side sinking into the dark painted ground. No landscape, no other people. Restrained expression carried by gaze, head angle, shoulders and the hand: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
MONK: a thin, tall, slightly stooped man of about fifty, with a long gaunt face, a high hooked nose, deep-set pale grey eyes, a shaved head with grey stubble growing back, grey stubble on his jaw and hollow cheeks; he wears a coarse undyed grey-brown wool monk's habit with the hood down on his shoulders and a plain hemp rope belt, a long black cord tied with many knots of different sizes wound around his left wrist and forearm, and a cloth pouch at his belt from which a small stone mortar and wooden pestle show; his fingertips are stained green-brown by herbs.

[THIS IMAGE]
Same person as the reference image: same face, same hair, same marks, same clothes. State: wary. Three-quarters toward the right, head raised, looking at us from above along the high nose, eyes narrowed; his hand, raised with the knotted cord, has stopped on one knot. Light from the right. Light colour: pale grey-green, cold. Ground: dark teal mottled with aubergine.
```

#### 4.1.15 `portrait_monk_shaken`（P0，重画）

- 内容：正面，闭眼略仰，一手抓着胸口的袍子
- 原图 4:5，工具最大尺寸，不裁，直接缩放，交付 768×960，不透明。
- 风格参考：v3-pilot B 组两张立绘（瓦妮、疤脸）。人物参考：portrait_monk_normal（同一张脸、发型、疤、衣物）。

```
[STYLE_PORTRAIT]
Single original expressionist oil portrait, unsigned, painted edge to edge on an opaque dark ground with dark empty corners. Oppressive northern late-medieval poverty, a candid interrupted moment. Uneven weathered human beauty, non-ideal asymmetrical features, restrained. Bend and skew the large shapes to tell the story; stretch one side and compress the other. Luminous impasto sweeps and thin scumbles, a few large confident gestures of loaded paint, no little repetitive marks, no stripes across the face. Bold sulphur yellow-green, iron oxide red, bruised lavender and cold turquoise painted against each other directly in the skin and lit forms, off-key and dissonant; rich aubergine and pine shadows; one acid highlight. Merge one shoulder into a great sweeping petrol-blue brush gesture that becomes the background. Refine the eyelids, eyes, nose, mouth, ears, hand anatomy, knuckles and nails, and the construction of worn cloth with precise smaller strokes: every feature readable and anatomically correct, the visible hand with five well-formed fingers. Keep colours distinct and readable, legible even at postage-stamp size. Paint covers the entire canvas: no bare canvas, no exposed orange or ochre ground patches, no scraped-bare areas, no drips, trickles, runs, splashes or splatter. No faceted planes, polish, symmetry or entertainment concept art.

[AVOID3]
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT3]
Vertical 4:5, close chest-up portrait. The whole head inside the frame with about 8% dark empty space above the crown; hairline to chin 34–40% of the canvas height. Exactly one hand in the picture, raised to chest, collar or face height and doing something specific; the other hand out of frame; belt and lower body outside the frame. One key light from one side, the other side sinking into the dark painted ground. No landscape, no other people. Restrained expression carried by gaze, head angle, shoulders and the hand: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
MONK: a thin, tall, slightly stooped man of about fifty, with a long gaunt face, a high hooked nose, deep-set pale grey eyes, a shaved head with grey stubble growing back, grey stubble on his jaw and hollow cheeks; he wears a coarse undyed grey-brown wool monk's habit with the hood down on his shoulders and a plain hemp rope belt, a long black cord tied with many knots of different sizes wound around his left wrist and forearm, and a cloth pouch at his belt from which a small stone mortar and wooden pestle show; his fingertips are stained green-brown by herbs.

[THIS IMAGE]
Same person as the reference image: same face, same hair, same marks, same clothes. State: shaken. Frontal, head tipped back a little, eyes closed, mouth slightly open as if breathing out; one hand clutches the wool of his habit over his chest, the cord hanging loose from that wrist. Cold light from above. Light colour: pale grey-green, cold. Ground: dark teal mottled with aubergine.
```

#### 4.1.16 `portrait_monk_hard`（P0，重画）

- 内容：正面直立，下巴平，缠绳结的手握成拳举在胸前
- 原图 4:5，工具最大尺寸，不裁，直接缩放，交付 768×960，不透明。
- 风格参考：v3-pilot B 组两张立绘（瓦妮、疤脸）。人物参考：portrait_monk_normal（同一张脸、发型、疤、衣物）。

```
[STYLE_PORTRAIT]
Single original expressionist oil portrait, unsigned, painted edge to edge on an opaque dark ground with dark empty corners. Oppressive northern late-medieval poverty, a candid interrupted moment. Uneven weathered human beauty, non-ideal asymmetrical features, restrained. Bend and skew the large shapes to tell the story; stretch one side and compress the other. Luminous impasto sweeps and thin scumbles, a few large confident gestures of loaded paint, no little repetitive marks, no stripes across the face. Bold sulphur yellow-green, iron oxide red, bruised lavender and cold turquoise painted against each other directly in the skin and lit forms, off-key and dissonant; rich aubergine and pine shadows; one acid highlight. Merge one shoulder into a great sweeping petrol-blue brush gesture that becomes the background. Refine the eyelids, eyes, nose, mouth, ears, hand anatomy, knuckles and nails, and the construction of worn cloth with precise smaller strokes: every feature readable and anatomically correct, the visible hand with five well-formed fingers. Keep colours distinct and readable, legible even at postage-stamp size. Paint covers the entire canvas: no bare canvas, no exposed orange or ochre ground patches, no scraped-bare areas, no drips, trickles, runs, splashes or splatter. No faceted planes, polish, symmetry or entertainment concept art.

[AVOID3]
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT3]
Vertical 4:5, close chest-up portrait. The whole head inside the frame with about 8% dark empty space above the crown; hairline to chin 34–40% of the canvas height. Exactly one hand in the picture, raised to chest, collar or face height and doing something specific; the other hand out of frame; belt and lower body outside the frame. One key light from one side, the other side sinking into the dark painted ground. No landscape, no other people. Restrained expression carried by gaze, head angle, shoulders and the hand: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
MONK: a thin, tall, slightly stooped man of about fifty, with a long gaunt face, a high hooked nose, deep-set pale grey eyes, a shaved head with grey stubble growing back, grey stubble on his jaw and hollow cheeks; he wears a coarse undyed grey-brown wool monk's habit with the hood down on his shoulders and a plain hemp rope belt, a long black cord tied with many knots of different sizes wound around his left wrist and forearm, and a cloth pouch at his belt from which a small stone mortar and wooden pestle show; his fingertips are stained green-brown by herbs.

[THIS IMAGE]
Same person as the reference image: same face, same hair, same marks, same clothes. State: hard, refusing. Frontal and upright, chin level, eyes steady and flat; the hand wound with the knotted cord is clenched into a fist and held at chest height. Hard light from the left. Light colour: pale grey-green, cold. Ground: dark teal mottled with aubergine.
```

#### 4.1.17 `portrait_monk_hurt`（P0，重画）

- 内容：朝左，用牙咬住布条一头，往自己小臂上缠，额角擦伤
- 原图 4:5，工具最大尺寸，不裁，直接缩放，交付 768×960，不透明。
- 风格参考：v3-pilot B 组两张立绘（瓦妮、疤脸）。人物参考：portrait_monk_normal（同一张脸、发型、疤、衣物）。

```
[STYLE_PORTRAIT]
Single original expressionist oil portrait, unsigned, painted edge to edge on an opaque dark ground with dark empty corners. Oppressive northern late-medieval poverty, a candid interrupted moment. Uneven weathered human beauty, non-ideal asymmetrical features, restrained. Bend and skew the large shapes to tell the story; stretch one side and compress the other. Luminous impasto sweeps and thin scumbles, a few large confident gestures of loaded paint, no little repetitive marks, no stripes across the face. Bold sulphur yellow-green, iron oxide red, bruised lavender and cold turquoise painted against each other directly in the skin and lit forms, off-key and dissonant; rich aubergine and pine shadows; one acid highlight. Merge one shoulder into a great sweeping petrol-blue brush gesture that becomes the background. Refine the eyelids, eyes, nose, mouth, ears, hand anatomy, knuckles and nails, and the construction of worn cloth with precise smaller strokes: every feature readable and anatomically correct, the visible hand with five well-formed fingers. Keep colours distinct and readable, legible even at postage-stamp size. Paint covers the entire canvas: no bare canvas, no exposed orange or ochre ground patches, no scraped-bare areas, no drips, trickles, runs, splashes or splatter. No faceted planes, polish, symmetry or entertainment concept art.

[AVOID3]
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT3]
Vertical 4:5, close chest-up portrait. The whole head inside the frame with about 8% dark empty space above the crown; hairline to chin 34–40% of the canvas height. Exactly one hand in the picture, raised to chest, collar or face height and doing something specific; the other hand out of frame; belt and lower body outside the frame. One key light from one side, the other side sinking into the dark painted ground. No landscape, no other people. Restrained expression carried by gaze, head angle, shoulders and the hand: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
MONK: a thin, tall, slightly stooped man of about fifty, with a long gaunt face, a high hooked nose, deep-set pale grey eyes, a shaved head with grey stubble growing back, grey stubble on his jaw and hollow cheeks; he wears a coarse undyed grey-brown wool monk's habit with the hood down on his shoulders and a plain hemp rope belt, a long black cord tied with many knots of different sizes wound around his left wrist and forearm, and a cloth pouch at his belt from which a small stone mortar and wooden pestle show; his fingertips are stained green-brown by herbs.

[THIS IMAGE]
Same person as the reference image: same face, same hair, same marks, same clothes. State: hurt. Turned toward the left, he binds his own raised forearm with a strip of grey linen, one end held in his teeth; a dull dark-red patch through the cloth; a scrape across his temple; calm but grey with tiredness. Restrained, not gory. Light from the left. Light colour: pale grey-green, cold. Ground: dark teal mottled with aubergine.
```

#### 4.1.18 `portrait_monk_down`（P0，重画）

- 内容：向后靠倒，头偏向右，眼半闭，一手松开、绳结散落
- 原图 4:5，工具最大尺寸，不裁，直接缩放，交付 768×960，不透明。
- 风格参考：v3-pilot B 组两张立绘（瓦妮、疤脸）。人物参考：portrait_monk_normal（同一张脸、发型、疤、衣物）。

```
[STYLE_PORTRAIT]
Single original expressionist oil portrait, unsigned, painted edge to edge on an opaque dark ground with dark empty corners. Oppressive northern late-medieval poverty, a candid interrupted moment. Uneven weathered human beauty, non-ideal asymmetrical features, restrained. Bend and skew the large shapes to tell the story; stretch one side and compress the other. Luminous impasto sweeps and thin scumbles, a few large confident gestures of loaded paint, no little repetitive marks, no stripes across the face. Bold sulphur yellow-green, iron oxide red, bruised lavender and cold turquoise painted against each other directly in the skin and lit forms, off-key and dissonant; rich aubergine and pine shadows; one acid highlight. Merge one shoulder into a great sweeping petrol-blue brush gesture that becomes the background. Refine the eyelids, eyes, nose, mouth, ears, hand anatomy, knuckles and nails, and the construction of worn cloth with precise smaller strokes: every feature readable and anatomically correct, the visible hand with five well-formed fingers. Keep colours distinct and readable, legible even at postage-stamp size. Paint covers the entire canvas: no bare canvas, no exposed orange or ochre ground patches, no scraped-bare areas, no drips, trickles, runs, splashes or splatter. No faceted planes, polish, symmetry or entertainment concept art.

[AVOID3]
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT3]
Vertical 4:5, close chest-up portrait. The whole head inside the frame with about 8% dark empty space above the crown; hairline to chin 34–40% of the canvas height. Exactly one hand in the picture, raised to chest, collar or face height and doing something specific; the other hand out of frame; belt and lower body outside the frame. One key light from one side, the other side sinking into the dark painted ground. No landscape, no other people. Restrained expression carried by gaze, head angle, shoulders and the hand: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
MONK: a thin, tall, slightly stooped man of about fifty, with a long gaunt face, a high hooked nose, deep-set pale grey eyes, a shaved head with grey stubble growing back, grey stubble on his jaw and hollow cheeks; he wears a coarse undyed grey-brown wool monk's habit with the hood down on his shoulders and a plain hemp rope belt, a long black cord tied with many knots of different sizes wound around his left wrist and forearm, and a cloth pouch at his belt from which a small stone mortar and wooden pestle show; his fingertips are stained green-brown by herbs.

[THIS IMAGE]
Same person as the reference image: same face, same hair, same marks, same clothes. State: down. Slumped back, head fallen to the right, eyes half closed, mouth slack; one hand lies open on his chest with the knotted cord come loose across it. Colours drained and greyer than his other pictures. Restrained. Weak light from the right. Light colour: pale grey-green, cold. Ground: dark teal mottled with aubergine.
```

#### 4.1.19 `portrait_kid_normal`（P0，重画）

- 内容：身体背过去朝右，回头看观者，一手藏在袖里按在胸口
- 原图 4:5，工具最大尺寸，不裁，直接缩放，交付 768×960，不透明。
- 风格参考：v3-pilot B 组两张立绘（瓦妮、疤脸）。这是该人物的基准图，先画这张。

```
[STYLE_PORTRAIT]
Single original expressionist oil portrait, unsigned, painted edge to edge on an opaque dark ground with dark empty corners. Oppressive northern late-medieval poverty, a candid interrupted moment. Uneven weathered human beauty, non-ideal asymmetrical features, restrained. Bend and skew the large shapes to tell the story; stretch one side and compress the other. Luminous impasto sweeps and thin scumbles, a few large confident gestures of loaded paint, no little repetitive marks, no stripes across the face. Bold sulphur yellow-green, iron oxide red, bruised lavender and cold turquoise painted against each other directly in the skin and lit forms, off-key and dissonant; rich aubergine and pine shadows; one acid highlight. Merge one shoulder into a great sweeping petrol-blue brush gesture that becomes the background. Refine the eyelids, eyes, nose, mouth, ears, hand anatomy, knuckles and nails, and the construction of worn cloth with precise smaller strokes: every feature readable and anatomically correct, the visible hand with five well-formed fingers. Keep colours distinct and readable, legible even at postage-stamp size. Paint covers the entire canvas: no bare canvas, no exposed orange or ochre ground patches, no scraped-bare areas, no drips, trickles, runs, splashes or splatter. No faceted planes, polish, symmetry or entertainment concept art.

[AVOID3]
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT3]
Vertical 4:5, close chest-up portrait. The whole head inside the frame with about 8% dark empty space above the crown; hairline to chin 34–40% of the canvas height. Exactly one hand in the picture, raised to chest, collar or face height and doing something specific; the other hand out of frame; belt and lower body outside the frame. One key light from one side, the other side sinking into the dark painted ground. No landscape, no other people. Restrained expression carried by gaze, head angle, shoulders and the hand: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
KID: an ordinary fourteen-year-old boy, small and thin for his age, with a narrow freckled face, a pointed chin, large wary hazel eyes, messy unevenly cut dirty red-brown hair and a small chipped front tooth; he wears a patched mustard-yellow wool coat far too big for him with sleeves hanging past his hands, a buttoned linen shirt underneath, a rope for a belt, patched wool hose and worn leather shoes, with a small iron awl tucked in the rope belt; one hand is often pressed flat against his chest, where something is hidden. Fully and decently clothed.

[THIS IMAGE]
State: normal. His body turned away toward the right, he looks back over his shoulder at us, chin tucked, eyes quick and wary; one hand, half hidden in the long mustard sleeve, pressed flat against his chest. Light from the left. Light colour: sickly mustard yellow. Ground: dark olive mottled with pine and violet.
```

#### 4.1.20 `portrait_kid_wary`（P0，重画）

- 内容：正面往后缩，一手缩进袖子挡在嘴前，眼往上翻
- 原图 4:5，工具最大尺寸，不裁，直接缩放，交付 768×960，不透明。
- 风格参考：v3-pilot B 组两张立绘（瓦妮、疤脸）。人物参考：portrait_kid_normal（同一张脸、发型、疤、衣物）。

```
[STYLE_PORTRAIT]
Single original expressionist oil portrait, unsigned, painted edge to edge on an opaque dark ground with dark empty corners. Oppressive northern late-medieval poverty, a candid interrupted moment. Uneven weathered human beauty, non-ideal asymmetrical features, restrained. Bend and skew the large shapes to tell the story; stretch one side and compress the other. Luminous impasto sweeps and thin scumbles, a few large confident gestures of loaded paint, no little repetitive marks, no stripes across the face. Bold sulphur yellow-green, iron oxide red, bruised lavender and cold turquoise painted against each other directly in the skin and lit forms, off-key and dissonant; rich aubergine and pine shadows; one acid highlight. Merge one shoulder into a great sweeping petrol-blue brush gesture that becomes the background. Refine the eyelids, eyes, nose, mouth, ears, hand anatomy, knuckles and nails, and the construction of worn cloth with precise smaller strokes: every feature readable and anatomically correct, the visible hand with five well-formed fingers. Keep colours distinct and readable, legible even at postage-stamp size. Paint covers the entire canvas: no bare canvas, no exposed orange or ochre ground patches, no scraped-bare areas, no drips, trickles, runs, splashes or splatter. No faceted planes, polish, symmetry or entertainment concept art.

[AVOID3]
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT3]
Vertical 4:5, close chest-up portrait. The whole head inside the frame with about 8% dark empty space above the crown; hairline to chin 34–40% of the canvas height. Exactly one hand in the picture, raised to chest, collar or face height and doing something specific; the other hand out of frame; belt and lower body outside the frame. One key light from one side, the other side sinking into the dark painted ground. No landscape, no other people. Restrained expression carried by gaze, head angle, shoulders and the hand: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
KID: an ordinary fourteen-year-old boy, small and thin for his age, with a narrow freckled face, a pointed chin, large wary hazel eyes, messy unevenly cut dirty red-brown hair and a small chipped front tooth; he wears a patched mustard-yellow wool coat far too big for him with sleeves hanging past his hands, a buttoned linen shirt underneath, a rope for a belt, patched wool hose and worn leather shoes, with a small iron awl tucked in the rope belt; one hand is often pressed flat against his chest, where something is hidden. Fully and decently clothed.

[THIS IMAGE]
Same person as the reference image: same face, same hair, same marks, same clothes. State: wary, denying. Frontal but shrinking back, head lowered, looking up at us from under his fringe; one hand pulled into the long sleeve and held up in front of his mouth. Light from the right. Light colour: sickly mustard yellow. Ground: dark olive mottled with pine and violet.
```

#### 4.1.21 `portrait_kid_shaken`（P0，重画）

- 内容：朝左低头，下巴抵着蜷起的手，眼往旁边瞟
- 原图 4:5，工具最大尺寸，不裁，直接缩放，交付 768×960，不透明。
- 风格参考：v3-pilot B 组两张立绘（瓦妮、疤脸）。人物参考：portrait_kid_normal（同一张脸、发型、疤、衣物）。

```
[STYLE_PORTRAIT]
Single original expressionist oil portrait, unsigned, painted edge to edge on an opaque dark ground with dark empty corners. Oppressive northern late-medieval poverty, a candid interrupted moment. Uneven weathered human beauty, non-ideal asymmetrical features, restrained. Bend and skew the large shapes to tell the story; stretch one side and compress the other. Luminous impasto sweeps and thin scumbles, a few large confident gestures of loaded paint, no little repetitive marks, no stripes across the face. Bold sulphur yellow-green, iron oxide red, bruised lavender and cold turquoise painted against each other directly in the skin and lit forms, off-key and dissonant; rich aubergine and pine shadows; one acid highlight. Merge one shoulder into a great sweeping petrol-blue brush gesture that becomes the background. Refine the eyelids, eyes, nose, mouth, ears, hand anatomy, knuckles and nails, and the construction of worn cloth with precise smaller strokes: every feature readable and anatomically correct, the visible hand with five well-formed fingers. Keep colours distinct and readable, legible even at postage-stamp size. Paint covers the entire canvas: no bare canvas, no exposed orange or ochre ground patches, no scraped-bare areas, no drips, trickles, runs, splashes or splatter. No faceted planes, polish, symmetry or entertainment concept art.

[AVOID3]
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT3]
Vertical 4:5, close chest-up portrait. The whole head inside the frame with about 8% dark empty space above the crown; hairline to chin 34–40% of the canvas height. Exactly one hand in the picture, raised to chest, collar or face height and doing something specific; the other hand out of frame; belt and lower body outside the frame. One key light from one side, the other side sinking into the dark painted ground. No landscape, no other people. Restrained expression carried by gaze, head angle, shoulders and the hand: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
KID: an ordinary fourteen-year-old boy, small and thin for his age, with a narrow freckled face, a pointed chin, large wary hazel eyes, messy unevenly cut dirty red-brown hair and a small chipped front tooth; he wears a patched mustard-yellow wool coat far too big for him with sleeves hanging past his hands, a buttoned linen shirt underneath, a rope for a belt, patched wool hose and worn leather shoes, with a small iron awl tucked in the rope belt; one hand is often pressed flat against his chest, where something is hidden. Fully and decently clothed.

[THIS IMAGE]
Same person as the reference image: same face, same hair, same marks, same clothes. State: shaken, having just confessed. Turned toward the left, head low, chin resting on his curled hand; his eyes slide sideways, not meeting anyone. Low light from the left. Light colour: sickly mustard yellow. Ground: dark olive mottled with pine and violet.
```

#### 4.1.22 `portrait_kid_hard`（P0，重画）

- 内容：三分之二朝右，往前探，下巴抬起，一手握着小铁锥立在胸前
- 原图 4:5，工具最大尺寸，不裁，直接缩放，交付 768×960，不透明。
- 风格参考：v3-pilot B 组两张立绘（瓦妮、疤脸）。人物参考：portrait_kid_normal（同一张脸、发型、疤、衣物）。

```
[STYLE_PORTRAIT]
Single original expressionist oil portrait, unsigned, painted edge to edge on an opaque dark ground with dark empty corners. Oppressive northern late-medieval poverty, a candid interrupted moment. Uneven weathered human beauty, non-ideal asymmetrical features, restrained. Bend and skew the large shapes to tell the story; stretch one side and compress the other. Luminous impasto sweeps and thin scumbles, a few large confident gestures of loaded paint, no little repetitive marks, no stripes across the face. Bold sulphur yellow-green, iron oxide red, bruised lavender and cold turquoise painted against each other directly in the skin and lit forms, off-key and dissonant; rich aubergine and pine shadows; one acid highlight. Merge one shoulder into a great sweeping petrol-blue brush gesture that becomes the background. Refine the eyelids, eyes, nose, mouth, ears, hand anatomy, knuckles and nails, and the construction of worn cloth with precise smaller strokes: every feature readable and anatomically correct, the visible hand with five well-formed fingers. Keep colours distinct and readable, legible even at postage-stamp size. Paint covers the entire canvas: no bare canvas, no exposed orange or ochre ground patches, no scraped-bare areas, no drips, trickles, runs, splashes or splatter. No faceted planes, polish, symmetry or entertainment concept art.

[AVOID3]
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT3]
Vertical 4:5, close chest-up portrait. The whole head inside the frame with about 8% dark empty space above the crown; hairline to chin 34–40% of the canvas height. Exactly one hand in the picture, raised to chest, collar or face height and doing something specific; the other hand out of frame; belt and lower body outside the frame. One key light from one side, the other side sinking into the dark painted ground. No landscape, no other people. Restrained expression carried by gaze, head angle, shoulders and the hand: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
KID: an ordinary fourteen-year-old boy, small and thin for his age, with a narrow freckled face, a pointed chin, large wary hazel eyes, messy unevenly cut dirty red-brown hair and a small chipped front tooth; he wears a patched mustard-yellow wool coat far too big for him with sleeves hanging past his hands, a buttoned linen shirt underneath, a rope for a belt, patched wool hose and worn leather shoes, with a small iron awl tucked in the rope belt; one hand is often pressed flat against his chest, where something is hidden. Fully and decently clothed.

[THIS IMAGE]
Same person as the reference image: same face, same hair, same marks, same clothes. State: hard, showing off his nerve. Three-quarters toward the right, leaning forward, chin up, stubborn set mouth; one hand holds the small iron awl upright at chest height. Light from the right. Light colour: sickly mustard yellow. Ground: dark olive mottled with pine and violet.
```

#### 4.1.23 `portrait_kid_hurt`（P0，重画）

- 内容：正面，一只小臂缠着干净布条举在胸前，脸颊擦伤，嘴抿着装没事
- 原图 4:5，工具最大尺寸，不裁，直接缩放，交付 768×960，不透明。
- 风格参考：v3-pilot B 组两张立绘（瓦妮、疤脸）。人物参考：portrait_kid_normal（同一张脸、发型、疤、衣物）。

```
[STYLE_PORTRAIT]
Single original expressionist oil portrait, unsigned, painted edge to edge on an opaque dark ground with dark empty corners. Oppressive northern late-medieval poverty, a candid interrupted moment. Uneven weathered human beauty, non-ideal asymmetrical features, restrained. Bend and skew the large shapes to tell the story; stretch one side and compress the other. Luminous impasto sweeps and thin scumbles, a few large confident gestures of loaded paint, no little repetitive marks, no stripes across the face. Bold sulphur yellow-green, iron oxide red, bruised lavender and cold turquoise painted against each other directly in the skin and lit forms, off-key and dissonant; rich aubergine and pine shadows; one acid highlight. Merge one shoulder into a great sweeping petrol-blue brush gesture that becomes the background. Refine the eyelids, eyes, nose, mouth, ears, hand anatomy, knuckles and nails, and the construction of worn cloth with precise smaller strokes: every feature readable and anatomically correct, the visible hand with five well-formed fingers. Keep colours distinct and readable, legible even at postage-stamp size. Paint covers the entire canvas: no bare canvas, no exposed orange or ochre ground patches, no scraped-bare areas, no drips, trickles, runs, splashes or splatter. No faceted planes, polish, symmetry or entertainment concept art.

[AVOID3]
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT3]
Vertical 4:5, close chest-up portrait. The whole head inside the frame with about 8% dark empty space above the crown; hairline to chin 34–40% of the canvas height. Exactly one hand in the picture, raised to chest, collar or face height and doing something specific; the other hand out of frame; belt and lower body outside the frame. One key light from one side, the other side sinking into the dark painted ground. No landscape, no other people. Restrained expression carried by gaze, head angle, shoulders and the hand: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
KID: an ordinary fourteen-year-old boy, small and thin for his age, with a narrow freckled face, a pointed chin, large wary hazel eyes, messy unevenly cut dirty red-brown hair and a small chipped front tooth; he wears a patched mustard-yellow wool coat far too big for him with sleeves hanging past his hands, a buttoned linen shirt underneath, a rope for a belt, patched wool hose and worn leather shoes, with a small iron awl tucked in the rope belt; one hand is often pressed flat against his chest, where something is hidden. Fully and decently clothed.

[THIS IMAGE]
Same person as the reference image: same face, same hair, same marks, same clothes. State: hurt, pretending he is fine. Frontal, shoulders squared too hard; one forearm wrapped in a clean strip of linen held up at chest height, only a small faint stain; a scrape on his cheek; mouth pressed tight. A child, fully clothed, no blood beyond the small stain. Light from the left. Light colour: sickly mustard yellow. Ground: dark olive mottled with pine and violet.
```

#### 4.1.24 `portrait_kid_down`（P0，重画）

- 内容：侧躺蜷着，头枕在自己手上，眼闭，盖着旧外衣只露头和肩；不画血
- 原图 4:5，工具最大尺寸，不裁，直接缩放，交付 768×960，不透明。
- 风格参考：v3-pilot B 组两张立绘（瓦妮、疤脸）。人物参考：portrait_kid_normal（同一张脸、发型、疤、衣物）。

```
[STYLE_PORTRAIT]
Single original expressionist oil portrait, unsigned, painted edge to edge on an opaque dark ground with dark empty corners. Oppressive northern late-medieval poverty, a candid interrupted moment. Uneven weathered human beauty, non-ideal asymmetrical features, restrained. Bend and skew the large shapes to tell the story; stretch one side and compress the other. Luminous impasto sweeps and thin scumbles, a few large confident gestures of loaded paint, no little repetitive marks, no stripes across the face. Bold sulphur yellow-green, iron oxide red, bruised lavender and cold turquoise painted against each other directly in the skin and lit forms, off-key and dissonant; rich aubergine and pine shadows; one acid highlight. Merge one shoulder into a great sweeping petrol-blue brush gesture that becomes the background. Refine the eyelids, eyes, nose, mouth, ears, hand anatomy, knuckles and nails, and the construction of worn cloth with precise smaller strokes: every feature readable and anatomically correct, the visible hand with five well-formed fingers. Keep colours distinct and readable, legible even at postage-stamp size. Paint covers the entire canvas: no bare canvas, no exposed orange or ochre ground patches, no scraped-bare areas, no drips, trickles, runs, splashes or splatter. No faceted planes, polish, symmetry or entertainment concept art.

[AVOID3]
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT3]
Vertical 4:5, close chest-up portrait. The whole head inside the frame with about 8% dark empty space above the crown; hairline to chin 34–40% of the canvas height. Exactly one hand in the picture, raised to chest, collar or face height and doing something specific; the other hand out of frame; belt and lower body outside the frame. One key light from one side, the other side sinking into the dark painted ground. No landscape, no other people. Restrained expression carried by gaze, head angle, shoulders and the hand: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
KID: an ordinary fourteen-year-old boy, small and thin for his age, with a narrow freckled face, a pointed chin, large wary hazel eyes, messy unevenly cut dirty red-brown hair and a small chipped front tooth; he wears a patched mustard-yellow wool coat far too big for him with sleeves hanging past his hands, a buttoned linen shirt underneath, a rope for a belt, patched wool hose and worn leather shoes, with a small iron awl tucked in the rope belt; one hand is often pressed flat against his chest, where something is hidden. Fully and decently clothed.

[THIS IMAGE]
Same person as the reference image: same face, same hair, same marks, same clothes. State: down, asleep from exhaustion. Lying curled on his side, head resting on his own hand, eyes closed, a worn brown wool coat laid over him up to the shoulders so only his head, one hand and the mustard collar show. No blood, no wound visible. A child, fully covered. Colours greyer than his other pictures. Soft weak light from above. Light colour: sickly mustard yellow. Ground: dark olive mottled with pine and violet.
```

#### 4.1.25 `portrait_scar_press`（P0，重画）

- 内容：略仰视，俯身探头来数人，下巴微抬，眼睛斜往下看，一手握锤柄、锤头靠在耳边
- 原图 4:5，工具最大尺寸，不裁，直接缩放，交付 768×960，不透明。
- 风格参考：v3-pilot B 组两张立绘（瓦妮、疤脸）。这是该人物的基准图，先画这张。

```
[STYLE_PORTRAIT]
Single original expressionist oil portrait, unsigned, painted edge to edge on an opaque dark ground with dark empty corners. Oppressive northern late-medieval poverty, a candid interrupted moment. Uneven weathered human beauty, non-ideal asymmetrical features, restrained. Bend and skew the large shapes to tell the story; stretch one side and compress the other. Luminous impasto sweeps and thin scumbles, a few large confident gestures of loaded paint, no little repetitive marks, no stripes across the face. Bold sulphur yellow-green, iron oxide red, bruised lavender and cold turquoise painted against each other directly in the skin and lit forms, off-key and dissonant; rich aubergine and pine shadows; one acid highlight. Merge one shoulder into a great sweeping petrol-blue brush gesture that becomes the background. Refine the eyelids, eyes, nose, mouth, ears, hand anatomy, knuckles and nails, and the construction of worn cloth with precise smaller strokes: every feature readable and anatomically correct, the visible hand with five well-formed fingers. Keep colours distinct and readable, legible even at postage-stamp size. Paint covers the entire canvas: no bare canvas, no exposed orange or ochre ground patches, no scraped-bare areas, no drips, trickles, runs, splashes or splatter. No faceted planes, polish, symmetry or entertainment concept art.

[AVOID3]
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT3]
Vertical 4:5, close chest-up portrait. The whole head inside the frame with about 8% dark empty space above the crown; hairline to chin 34–40% of the canvas height. Exactly one hand in the picture, raised to chest, collar or face height and doing something specific; the other hand out of frame; belt and lower body outside the frame. One key light from one side, the other side sinking into the dark painted ground. No landscape, no other people. Restrained expression carried by gaze, head angle, shoulders and the hand: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
SCAR: a male ferryman of 38 made prematurely old by years of night shifts, heavy but not athletic, with a broad sagging flat jowly face, balding close-cropped dark brown hair, small pale uneven eyes recessed above drooping bags, a crooked bulbous drinker's nose, windburn, a dry slack lower lip, grizzled stubble and folds of fat at the neck; ONE pale old smooth curved scar runs from HIS RIGHT temple diagonally along his right cheek to the jaw (viewer LEFT), never jagged; he wears a tar-black oilskin coat fallen open over a dingy unfastened grey linen shirt, and carries a blunt rectangular iron sledgehammer on a straight wooden shaft.

[THIS IMAGE]
State: pressing. Slightly low viewpoint. Caught leaning over us to count the people behind us, head thrust forward, chin tipped up slightly, eyes lowered sideways toward us with a cold suspicious squint. His right hand (viewer left) loosely holds the shaft of the sledgehammer lying against his right shoulder, the hammer head beside his ear. Tired menace without theatrics. Light from the left. Light colour: cold light bounced up from water, a sharp pale note on the scar. Ground: turbulent dark blue-green.
```

#### 4.1.26 `portrait_scar_struck`（P0，重画）

- 内容：三分之二朝左，头微侧像在听，眼睛失焦，握锤的手松了、锤头垂下
- 原图 4:5，工具最大尺寸，不裁，直接缩放，交付 768×960，不透明。
- 风格参考：v3-pilot B 组两张立绘（瓦妮、疤脸）。人物参考：portrait_scar_press（同一张脸、发型、疤、衣物）。

```
[STYLE_PORTRAIT]
Single original expressionist oil portrait, unsigned, painted edge to edge on an opaque dark ground with dark empty corners. Oppressive northern late-medieval poverty, a candid interrupted moment. Uneven weathered human beauty, non-ideal asymmetrical features, restrained. Bend and skew the large shapes to tell the story; stretch one side and compress the other. Luminous impasto sweeps and thin scumbles, a few large confident gestures of loaded paint, no little repetitive marks, no stripes across the face. Bold sulphur yellow-green, iron oxide red, bruised lavender and cold turquoise painted against each other directly in the skin and lit forms, off-key and dissonant; rich aubergine and pine shadows; one acid highlight. Merge one shoulder into a great sweeping petrol-blue brush gesture that becomes the background. Refine the eyelids, eyes, nose, mouth, ears, hand anatomy, knuckles and nails, and the construction of worn cloth with precise smaller strokes: every feature readable and anatomically correct, the visible hand with five well-formed fingers. Keep colours distinct and readable, legible even at postage-stamp size. Paint covers the entire canvas: no bare canvas, no exposed orange or ochre ground patches, no scraped-bare areas, no drips, trickles, runs, splashes or splatter. No faceted planes, polish, symmetry or entertainment concept art.

[AVOID3]
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT3]
Vertical 4:5, close chest-up portrait. The whole head inside the frame with about 8% dark empty space above the crown; hairline to chin 34–40% of the canvas height. Exactly one hand in the picture, raised to chest, collar or face height and doing something specific; the other hand out of frame; belt and lower body outside the frame. One key light from one side, the other side sinking into the dark painted ground. No landscape, no other people. Restrained expression carried by gaze, head angle, shoulders and the hand: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
SCAR: a male ferryman of 38 made prematurely old by years of night shifts, heavy but not athletic, with a broad sagging flat jowly face, balding close-cropped dark brown hair, small pale uneven eyes recessed above drooping bags, a crooked bulbous drinker's nose, windburn, a dry slack lower lip, grizzled stubble and folds of fat at the neck; ONE pale old smooth curved scar runs from HIS RIGHT temple diagonally along his right cheek to the jaw (viewer LEFT), never jagged; he wears a tar-black oilskin coat fallen open over a dingy unfastened grey linen shirt, and carries a blunt rectangular iron sledgehammer on a straight wooden shaft.

[THIS IMAGE]
Same person as the reference image: same face, same hair, same marks, same clothes. State: struck by the words. Three-quarters toward the left, head tilted as if listening to something far away, eyes out of focus; the hand on the hammer shaft has gone slack and the hammer head sags below his shoulder. Light from the left. Light colour: cold light bounced up from water, a sharp pale note on the scar. Ground: turbulent dark blue-green.
```

#### 4.1.27 `portrait_scar_stopped`（P0，重画）

- 内容：朝右低头，一手按在锤柄顶上，肩膀塌下来
- 原图 4:5，工具最大尺寸，不裁，直接缩放，交付 768×960，不透明。
- 风格参考：v3-pilot B 组两张立绘（瓦妮、疤脸）。人物参考：portrait_scar_press（同一张脸、发型、疤、衣物）。

```
[STYLE_PORTRAIT]
Single original expressionist oil portrait, unsigned, painted edge to edge on an opaque dark ground with dark empty corners. Oppressive northern late-medieval poverty, a candid interrupted moment. Uneven weathered human beauty, non-ideal asymmetrical features, restrained. Bend and skew the large shapes to tell the story; stretch one side and compress the other. Luminous impasto sweeps and thin scumbles, a few large confident gestures of loaded paint, no little repetitive marks, no stripes across the face. Bold sulphur yellow-green, iron oxide red, bruised lavender and cold turquoise painted against each other directly in the skin and lit forms, off-key and dissonant; rich aubergine and pine shadows; one acid highlight. Merge one shoulder into a great sweeping petrol-blue brush gesture that becomes the background. Refine the eyelids, eyes, nose, mouth, ears, hand anatomy, knuckles and nails, and the construction of worn cloth with precise smaller strokes: every feature readable and anatomically correct, the visible hand with five well-formed fingers. Keep colours distinct and readable, legible even at postage-stamp size. Paint covers the entire canvas: no bare canvas, no exposed orange or ochre ground patches, no scraped-bare areas, no drips, trickles, runs, splashes or splatter. No faceted planes, polish, symmetry or entertainment concept art.

[AVOID3]
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT3]
Vertical 4:5, close chest-up portrait. The whole head inside the frame with about 8% dark empty space above the crown; hairline to chin 34–40% of the canvas height. Exactly one hand in the picture, raised to chest, collar or face height and doing something specific; the other hand out of frame; belt and lower body outside the frame. One key light from one side, the other side sinking into the dark painted ground. No landscape, no other people. Restrained expression carried by gaze, head angle, shoulders and the hand: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
SCAR: a male ferryman of 38 made prematurely old by years of night shifts, heavy but not athletic, with a broad sagging flat jowly face, balding close-cropped dark brown hair, small pale uneven eyes recessed above drooping bags, a crooked bulbous drinker's nose, windburn, a dry slack lower lip, grizzled stubble and folds of fat at the neck; ONE pale old smooth curved scar runs from HIS RIGHT temple diagonally along his right cheek to the jaw (viewer LEFT), never jagged; he wears a tar-black oilskin coat fallen open over a dingy unfastened grey linen shirt, and carries a blunt rectangular iron sledgehammer on a straight wooden shaft.

[THIS IMAGE]
Same person as the reference image: same face, same hair, same marks, same clothes. State: stopped. Turned toward the right, head bowed; one hand rests flat on the top of the upright hammer shaft, the heaviness gone out of his shoulders. Cool soft light from the right. Light colour: cold light bounced up from water, a sharp pale note on the scar. Ground: turbulent dark blue-green.
```

#### 4.1.28 `portrait_scar_held`（P0，重画）

- 内容：脸侧贴向船板方向，一只眼往上看，一只别人的手按着他的肩（只画手），额上一道干血痕
- 原图 4:5，工具最大尺寸，不裁，直接缩放，交付 768×960，不透明。
- 风格参考：v3-pilot B 组两张立绘（瓦妮、疤脸）。人物参考：portrait_scar_press（同一张脸、发型、疤、衣物）。

```
[STYLE_PORTRAIT]
Single original expressionist oil portrait, unsigned, painted edge to edge on an opaque dark ground with dark empty corners. Oppressive northern late-medieval poverty, a candid interrupted moment. Uneven weathered human beauty, non-ideal asymmetrical features, restrained. Bend and skew the large shapes to tell the story; stretch one side and compress the other. Luminous impasto sweeps and thin scumbles, a few large confident gestures of loaded paint, no little repetitive marks, no stripes across the face. Bold sulphur yellow-green, iron oxide red, bruised lavender and cold turquoise painted against each other directly in the skin and lit forms, off-key and dissonant; rich aubergine and pine shadows; one acid highlight. Merge one shoulder into a great sweeping petrol-blue brush gesture that becomes the background. Refine the eyelids, eyes, nose, mouth, ears, hand anatomy, knuckles and nails, and the construction of worn cloth with precise smaller strokes: every feature readable and anatomically correct, the visible hand with five well-formed fingers. Keep colours distinct and readable, legible even at postage-stamp size. Paint covers the entire canvas: no bare canvas, no exposed orange or ochre ground patches, no scraped-bare areas, no drips, trickles, runs, splashes or splatter. No faceted planes, polish, symmetry or entertainment concept art.

[AVOID3]
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT3]
Vertical 4:5, close chest-up portrait. The whole head inside the frame with about 8% dark empty space above the crown; hairline to chin 34–40% of the canvas height. Exactly one hand in the picture, raised to chest, collar or face height and doing something specific; the other hand out of frame; belt and lower body outside the frame. One key light from one side, the other side sinking into the dark painted ground. No landscape, no other people. Restrained expression carried by gaze, head angle, shoulders and the hand: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
SCAR: a male ferryman of 38 made prematurely old by years of night shifts, heavy but not athletic, with a broad sagging flat jowly face, balding close-cropped dark brown hair, small pale uneven eyes recessed above drooping bags, a crooked bulbous drinker's nose, windburn, a dry slack lower lip, grizzled stubble and folds of fat at the neck; ONE pale old smooth curved scar runs from HIS RIGHT temple diagonally along his right cheek to the jaw (viewer LEFT), never jagged; he wears a tar-black oilskin coat fallen open over a dingy unfastened grey linen shirt, and carries a blunt rectangular iron sledgehammer on a straight wooden shaft.

[THIS IMAGE]
Same person as the reference image: same face, same hair, same marks, same clothes. State: held down. Seen close to the deck, his cheek turned toward the planks, one eye looking up at us; a large hand of someone outside the frame presses on his shoulder; his own visible hand lies open and empty, the hammer gone. A thin line of dried blood on his forehead. Restrained, not gory. Cold light from above. Light colour: cold light bounced up from water, a sharp pale note on the scar. Ground: turbulent dark blue-green.
```

#### 4.1.29 `portrait_innkeeper_normal`（P1，重画）

- 内容：三分之二朝左，前倾，斜眼看观者，一手捏着围裙角擦手指
- 原图 4:5，工具最大尺寸，不裁，直接缩放，交付 768×960，不透明。
- 风格参考：v3-pilot B 组两张立绘（瓦妮、疤脸）。这是该人物的基准图，先画这张。

```
[STYLE_PORTRAIT]
Single original expressionist oil portrait, unsigned, painted edge to edge on an opaque dark ground with dark empty corners. Oppressive northern late-medieval poverty, a candid interrupted moment. Uneven weathered human beauty, non-ideal asymmetrical features, restrained. Bend and skew the large shapes to tell the story; stretch one side and compress the other. Luminous impasto sweeps and thin scumbles, a few large confident gestures of loaded paint, no little repetitive marks, no stripes across the face. Bold sulphur yellow-green, iron oxide red, bruised lavender and cold turquoise painted against each other directly in the skin and lit forms, off-key and dissonant; rich aubergine and pine shadows; one acid highlight. Merge one shoulder into a great sweeping petrol-blue brush gesture that becomes the background. Refine the eyelids, eyes, nose, mouth, ears, hand anatomy, knuckles and nails, and the construction of worn cloth with precise smaller strokes: every feature readable and anatomically correct, the visible hand with five well-formed fingers. Keep colours distinct and readable, legible even at postage-stamp size. Paint covers the entire canvas: no bare canvas, no exposed orange or ochre ground patches, no scraped-bare areas, no drips, trickles, runs, splashes or splatter. No faceted planes, polish, symmetry or entertainment concept art.

[AVOID3]
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT3]
Vertical 4:5, close chest-up portrait. The whole head inside the frame with about 8% dark empty space above the crown; hairline to chin 34–40% of the canvas height. Exactly one hand in the picture, raised to chest, collar or face height and doing something specific; the other hand out of frame; belt and lower body outside the frame. One key light from one side, the other side sinking into the dark painted ground. No landscape, no other people. Restrained expression carried by gaze, head angle, shoulders and the hand: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
INNKEEPER: a stout woman in her late forties, with a round flushed face, small shrewd eyes and greying brown hair tucked under a linen kerchief, sleeves rolled up, a stained linen apron over a brown wool dress.

[THIS IMAGE]
State: normal, dry humour. Three-quarters toward the left, leaning forward, a shrewd sideways glance at us; one hand raised, rubbing her fingers clean on a corner of her apron. Light from the left. Light colour: warm ochre oil-lamp. Ground: dark earthen umber mottled with petrol.
```

#### 4.1.30 `portrait_innkeeper_rueful`（P1，重画）

- 内容：正面，往下看，一手拇指按着一枚钉子（按在画外的墙上）
- 原图 4:5，工具最大尺寸，不裁，直接缩放，交付 768×960，不透明。
- 风格参考：v3-pilot B 组两张立绘（瓦妮、疤脸）。人物参考：portrait_innkeeper_normal（同一张脸、发型、疤、衣物）。

```
[STYLE_PORTRAIT]
Single original expressionist oil portrait, unsigned, painted edge to edge on an opaque dark ground with dark empty corners. Oppressive northern late-medieval poverty, a candid interrupted moment. Uneven weathered human beauty, non-ideal asymmetrical features, restrained. Bend and skew the large shapes to tell the story; stretch one side and compress the other. Luminous impasto sweeps and thin scumbles, a few large confident gestures of loaded paint, no little repetitive marks, no stripes across the face. Bold sulphur yellow-green, iron oxide red, bruised lavender and cold turquoise painted against each other directly in the skin and lit forms, off-key and dissonant; rich aubergine and pine shadows; one acid highlight. Merge one shoulder into a great sweeping petrol-blue brush gesture that becomes the background. Refine the eyelids, eyes, nose, mouth, ears, hand anatomy, knuckles and nails, and the construction of worn cloth with precise smaller strokes: every feature readable and anatomically correct, the visible hand with five well-formed fingers. Keep colours distinct and readable, legible even at postage-stamp size. Paint covers the entire canvas: no bare canvas, no exposed orange or ochre ground patches, no scraped-bare areas, no drips, trickles, runs, splashes or splatter. No faceted planes, polish, symmetry or entertainment concept art.

[AVOID3]
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT3]
Vertical 4:5, close chest-up portrait. The whole head inside the frame with about 8% dark empty space above the crown; hairline to chin 34–40% of the canvas height. Exactly one hand in the picture, raised to chest, collar or face height and doing something specific; the other hand out of frame; belt and lower body outside the frame. One key light from one side, the other side sinking into the dark painted ground. No landscape, no other people. Restrained expression carried by gaze, head angle, shoulders and the hand: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
INNKEEPER: a stout woman in her late forties, with a round flushed face, small shrewd eyes and greying brown hair tucked under a linen kerchief, sleeves rolled up, a stained linen apron over a brown wool dress.

[THIS IMAGE]
Same person as the reference image: same face, same hair, same marks, same clothes. State: rueful. Frontal, eyes lowered, mouth set and quiet; one hand raised, the thumb pressing a small iron nail into a wall just outside the frame edge. Light from the right. Light colour: warm ochre oil-lamp. Ground: dark earthen umber mottled with petrol.
```

#### 4.1.31 `portrait_laocheng_dying`（P1，重画）

- 内容：躺着，头陷在枕里，眼闭，一只枯手搭在下巴下的被沿
- 原图 4:5，工具最大尺寸，不裁，直接缩放，交付 768×960，不透明。
- 风格参考：v3-pilot B 组两张立绘（瓦妮、疤脸）。这是该人物的基准图，先画这张。

```
[STYLE_PORTRAIT]
Single original expressionist oil portrait, unsigned, painted edge to edge on an opaque dark ground with dark empty corners. Oppressive northern late-medieval poverty, a candid interrupted moment. Uneven weathered human beauty, non-ideal asymmetrical features, restrained. Bend and skew the large shapes to tell the story; stretch one side and compress the other. Luminous impasto sweeps and thin scumbles, a few large confident gestures of loaded paint, no little repetitive marks, no stripes across the face. Bold sulphur yellow-green, iron oxide red, bruised lavender and cold turquoise painted against each other directly in the skin and lit forms, off-key and dissonant; rich aubergine and pine shadows; one acid highlight. Merge one shoulder into a great sweeping petrol-blue brush gesture that becomes the background. Refine the eyelids, eyes, nose, mouth, ears, hand anatomy, knuckles and nails, and the construction of worn cloth with precise smaller strokes: every feature readable and anatomically correct, the visible hand with five well-formed fingers. Keep colours distinct and readable, legible even at postage-stamp size. Paint covers the entire canvas: no bare canvas, no exposed orange or ochre ground patches, no scraped-bare areas, no drips, trickles, runs, splashes or splatter. No faceted planes, polish, symmetry or entertainment concept art.

[AVOID3]
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT3]
Vertical 4:5, close chest-up portrait. The whole head inside the frame with about 8% dark empty space above the crown; hairline to chin 34–40% of the canvas height. Exactly one hand in the picture, raised to chest, collar or face height and doing something specific; the other hand out of frame; belt and lower body outside the frame. One key light from one side, the other side sinking into the dark painted ground. No landscape, no other people. Restrained expression carried by gaze, head angle, shoulders and the hand: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
LAOCHENG: a very old, very thin man with a long sunken face, sparse white hair and a thin white beard, deep lines and cloudy pale eyes, in a worn grey wool shirt.

[THIS IMAGE]
State: dying, eyes closed. Seen from beside the bed, slightly from above: his head sunk in a grey pillow, eyes closed, mouth slightly open; one thin hand resting on the blanket edge just under his chin. Light from the left. Light colour: weak low ochre oil-lamp. Ground: very dark brown-violet; a grey pillow edge allowed.
```

#### 4.1.32 `portrait_laocheng_teaching`（P1，重画）

- 内容：侧头朝右，眼睁一线，嘴微张，一只手抬起像要抓人衣袖
- 原图 4:5，工具最大尺寸，不裁，直接缩放，交付 768×960，不透明。
- 风格参考：v3-pilot B 组两张立绘（瓦妮、疤脸）。人物参考：portrait_laocheng_dying（同一张脸、发型、疤、衣物）。

```
[STYLE_PORTRAIT]
Single original expressionist oil portrait, unsigned, painted edge to edge on an opaque dark ground with dark empty corners. Oppressive northern late-medieval poverty, a candid interrupted moment. Uneven weathered human beauty, non-ideal asymmetrical features, restrained. Bend and skew the large shapes to tell the story; stretch one side and compress the other. Luminous impasto sweeps and thin scumbles, a few large confident gestures of loaded paint, no little repetitive marks, no stripes across the face. Bold sulphur yellow-green, iron oxide red, bruised lavender and cold turquoise painted against each other directly in the skin and lit forms, off-key and dissonant; rich aubergine and pine shadows; one acid highlight. Merge one shoulder into a great sweeping petrol-blue brush gesture that becomes the background. Refine the eyelids, eyes, nose, mouth, ears, hand anatomy, knuckles and nails, and the construction of worn cloth with precise smaller strokes: every feature readable and anatomically correct, the visible hand with five well-formed fingers. Keep colours distinct and readable, legible even at postage-stamp size. Paint covers the entire canvas: no bare canvas, no exposed orange or ochre ground patches, no scraped-bare areas, no drips, trickles, runs, splashes or splatter. No faceted planes, polish, symmetry or entertainment concept art.

[AVOID3]
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT3]
Vertical 4:5, close chest-up portrait. The whole head inside the frame with about 8% dark empty space above the crown; hairline to chin 34–40% of the canvas height. Exactly one hand in the picture, raised to chest, collar or face height and doing something specific; the other hand out of frame; belt and lower body outside the frame. One key light from one side, the other side sinking into the dark painted ground. No landscape, no other people. Restrained expression carried by gaze, head angle, shoulders and the hand: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
LAOCHENG: a very old, very thin man with a long sunken face, sparse white hair and a thin white beard, deep lines and cloudy pale eyes, in a worn grey wool shirt.

[THIS IMAGE]
Same person as the reference image: same face, same hair, same marks, same clothes. State: teaching, speaking his last words. Still lying, his head turned toward the right, eyes opened to a slit, lips parted mid-word; one thin hand lifted off the blanket, fingers reaching as if to catch someone by the sleeve. Light from the right. Light colour: weak low ochre oil-lamp. Ground: very dark brown-violet; a grey pillow edge allowed.
```

#### 4.1.33 `portrait_aman_normal`（P1，重画）

- 内容：正面笔直，直视，一手按在斗篷扣处
- 原图 4:5，工具最大尺寸，不裁，直接缩放，交付 768×960，不透明。
- 风格参考：v3-pilot B 组两张立绘（瓦妮、疤脸）。这是该人物的基准图，先画这张。

```
[STYLE_PORTRAIT]
Single original expressionist oil portrait, unsigned, painted edge to edge on an opaque dark ground with dark empty corners. Oppressive northern late-medieval poverty, a candid interrupted moment. Uneven weathered human beauty, non-ideal asymmetrical features, restrained. Bend and skew the large shapes to tell the story; stretch one side and compress the other. Luminous impasto sweeps and thin scumbles, a few large confident gestures of loaded paint, no little repetitive marks, no stripes across the face. Bold sulphur yellow-green, iron oxide red, bruised lavender and cold turquoise painted against each other directly in the skin and lit forms, off-key and dissonant; rich aubergine and pine shadows; one acid highlight. Merge one shoulder into a great sweeping petrol-blue brush gesture that becomes the background. Refine the eyelids, eyes, nose, mouth, ears, hand anatomy, knuckles and nails, and the construction of worn cloth with precise smaller strokes: every feature readable and anatomically correct, the visible hand with five well-formed fingers. Keep colours distinct and readable, legible even at postage-stamp size. Paint covers the entire canvas: no bare canvas, no exposed orange or ochre ground patches, no scraped-bare areas, no drips, trickles, runs, splashes or splatter. No faceted planes, polish, symmetry or entertainment concept art.

[AVOID3]
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT3]
Vertical 4:5, close chest-up portrait. The whole head inside the frame with about 8% dark empty space above the crown; hairline to chin 34–40% of the canvas height. Exactly one hand in the picture, raised to chest, collar or face height and doing something specific; the other hand out of frame; belt and lower body outside the frame. One key light from one side, the other side sinking into the dark painted ground. No landscape, no other people. Restrained expression carried by gaze, head angle, shoulders and the hand: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
AMAN: an old woman in her seventies with a long face and deep lines like her late brother, white hair wrapped in a white linen head-cloth, a very straight back, a plain dark wool cloak, and a calm, hard, attentive gaze.

[THIS IMAGE]
State: normal, listening as a witness. Frontal, back very straight, looking directly at us; one hand resting on the plain wooden toggle that closes her cloak at the chest. Light from the left. Light colour: hard cold pale morning. Ground: dark grey-green mottled with cold blue.
```

#### 4.1.34 `portrait_aman_sorrow`（P1，重画）

- 内容：三分之二朝左，往远处看，按在胸口的手松开垂下
- 原图 4:5，工具最大尺寸，不裁，直接缩放，交付 768×960，不透明。
- 风格参考：v3-pilot B 组两张立绘（瓦妮、疤脸）。人物参考：portrait_aman_normal（同一张脸、发型、疤、衣物）。

```
[STYLE_PORTRAIT]
Single original expressionist oil portrait, unsigned, painted edge to edge on an opaque dark ground with dark empty corners. Oppressive northern late-medieval poverty, a candid interrupted moment. Uneven weathered human beauty, non-ideal asymmetrical features, restrained. Bend and skew the large shapes to tell the story; stretch one side and compress the other. Luminous impasto sweeps and thin scumbles, a few large confident gestures of loaded paint, no little repetitive marks, no stripes across the face. Bold sulphur yellow-green, iron oxide red, bruised lavender and cold turquoise painted against each other directly in the skin and lit forms, off-key and dissonant; rich aubergine and pine shadows; one acid highlight. Merge one shoulder into a great sweeping petrol-blue brush gesture that becomes the background. Refine the eyelids, eyes, nose, mouth, ears, hand anatomy, knuckles and nails, and the construction of worn cloth with precise smaller strokes: every feature readable and anatomically correct, the visible hand with five well-formed fingers. Keep colours distinct and readable, legible even at postage-stamp size. Paint covers the entire canvas: no bare canvas, no exposed orange or ochre ground patches, no scraped-bare areas, no drips, trickles, runs, splashes or splatter. No faceted planes, polish, symmetry or entertainment concept art.

[AVOID3]
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT3]
Vertical 4:5, close chest-up portrait. The whole head inside the frame with about 8% dark empty space above the crown; hairline to chin 34–40% of the canvas height. Exactly one hand in the picture, raised to chest, collar or face height and doing something specific; the other hand out of frame; belt and lower body outside the frame. One key light from one side, the other side sinking into the dark painted ground. No landscape, no other people. Restrained expression carried by gaze, head angle, shoulders and the hand: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
AMAN: an old woman in her seventies with a long face and deep lines like her late brother, white hair wrapped in a white linen head-cloth, a very straight back, a plain dark wool cloak, and a calm, hard, attentive gaze.

[THIS IMAGE]
Same person as the reference image: same face, same hair, same marks, same clothes. State: sorrow, an empty answer. Three-quarters toward the left, looking away into the distance past us; her hand has slipped from the cloak toggle and hangs half-open at chest height. Her straight back bent a little. Fading light from the left. Light colour: hard cold pale morning. Ground: dark grey-green mottled with cold blue.
```

#### 4.1.35 `portrait_maqi_normal`（P1，重画）

- 内容：三分之二朝右，歪头斜眼，拿短棍一端轻敲自己下巴，似笑非笑
- 原图 4:5，工具最大尺寸，不裁，直接缩放，交付 768×960，不透明。
- 风格参考：v3-pilot B 组两张立绘（瓦妮、疤脸）。这是该人物的基准图，先画这张。

```
[STYLE_PORTRAIT]
Single original expressionist oil portrait, unsigned, painted edge to edge on an opaque dark ground with dark empty corners. Oppressive northern late-medieval poverty, a candid interrupted moment. Uneven weathered human beauty, non-ideal asymmetrical features, restrained. Bend and skew the large shapes to tell the story; stretch one side and compress the other. Luminous impasto sweeps and thin scumbles, a few large confident gestures of loaded paint, no little repetitive marks, no stripes across the face. Bold sulphur yellow-green, iron oxide red, bruised lavender and cold turquoise painted against each other directly in the skin and lit forms, off-key and dissonant; rich aubergine and pine shadows; one acid highlight. Merge one shoulder into a great sweeping petrol-blue brush gesture that becomes the background. Refine the eyelids, eyes, nose, mouth, ears, hand anatomy, knuckles and nails, and the construction of worn cloth with precise smaller strokes: every feature readable and anatomically correct, the visible hand with five well-formed fingers. Keep colours distinct and readable, legible even at postage-stamp size. Paint covers the entire canvas: no bare canvas, no exposed orange or ochre ground patches, no scraped-bare areas, no drips, trickles, runs, splashes or splatter. No faceted planes, polish, symmetry or entertainment concept art.

[AVOID3]
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT3]
Vertical 4:5, close chest-up portrait. The whole head inside the frame with about 8% dark empty space above the crown; hairline to chin 34–40% of the canvas height. Exactly one hand in the picture, raised to chest, collar or face height and doing something specific; the other hand out of frame; belt and lower body outside the frame. One key light from one side, the other side sinking into the dark painted ground. No landscape, no other people. Restrained expression carried by gaze, head angle, shoulders and the hand: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
MAQI: a wiry man in his forties with a narrow pockmarked face, a sly half-grin missing one canine tooth, greasy dark shoulder-length hair held back with a rag, a tar-stained oilcloth coat, a short knife at his belt and a short cudgel in his hand.

[THIS IMAGE]
State: normal, taunting. Three-quarters toward the right, head cocked, eyeing us sideways with a sly half-grin showing the gap of his missing tooth; one hand taps the end of a short cudgel against his own chin. Light from the right. Light colour: dirty sickly yellow-green. Ground: dark muddy green and petrol.
```

#### 4.1.36 `portrait_maqi_caught`（P1，重画）

- 内容：正面，笑停住，眉一挑，短棍停在半空
- 原图 4:5，工具最大尺寸，不裁，直接缩放，交付 768×960，不透明。
- 风格参考：v3-pilot B 组两张立绘（瓦妮、疤脸）。人物参考：portrait_maqi_normal（同一张脸、发型、疤、衣物）。

```
[STYLE_PORTRAIT]
Single original expressionist oil portrait, unsigned, painted edge to edge on an opaque dark ground with dark empty corners. Oppressive northern late-medieval poverty, a candid interrupted moment. Uneven weathered human beauty, non-ideal asymmetrical features, restrained. Bend and skew the large shapes to tell the story; stretch one side and compress the other. Luminous impasto sweeps and thin scumbles, a few large confident gestures of loaded paint, no little repetitive marks, no stripes across the face. Bold sulphur yellow-green, iron oxide red, bruised lavender and cold turquoise painted against each other directly in the skin and lit forms, off-key and dissonant; rich aubergine and pine shadows; one acid highlight. Merge one shoulder into a great sweeping petrol-blue brush gesture that becomes the background. Refine the eyelids, eyes, nose, mouth, ears, hand anatomy, knuckles and nails, and the construction of worn cloth with precise smaller strokes: every feature readable and anatomically correct, the visible hand with five well-formed fingers. Keep colours distinct and readable, legible even at postage-stamp size. Paint covers the entire canvas: no bare canvas, no exposed orange or ochre ground patches, no scraped-bare areas, no drips, trickles, runs, splashes or splatter. No faceted planes, polish, symmetry or entertainment concept art.

[AVOID3]
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT3]
Vertical 4:5, close chest-up portrait. The whole head inside the frame with about 8% dark empty space above the crown; hairline to chin 34–40% of the canvas height. Exactly one hand in the picture, raised to chest, collar or face height and doing something specific; the other hand out of frame; belt and lower body outside the frame. One key light from one side, the other side sinking into the dark painted ground. No landscape, no other people. Restrained expression carried by gaze, head angle, shoulders and the hand: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
MAQI: a wiry man in his forties with a narrow pockmarked face, a sly half-grin missing one canine tooth, greasy dark shoulder-length hair held back with a rag, a tar-stained oilcloth coat, a short knife at his belt and a short cudgel in his hand.

[THIS IMAGE]
Same person as the reference image: same face, same hair, same marks, same clothes. State: caught off guard. Frontal, the grin stopped half-way, eyebrows lifted, eyes a little wider; the hand with the cudgel frozen in mid-air beside his face. Light from the left. Light colour: dirty sickly yellow-green. Ground: dark muddy green and petrol.
```

### 4.2 场景和标题

#### 4.2.1 `title_bg`（P0，重画）

- 内容：标题：四人背影走向河和渡船。
- 原图 16:9，工具最大尺寸（3840×2160 为佳），左上大片暗天留给游戏名，右侧留给菜单，交付 1920×1080，不透明。
- 风格参考：v3-pilot B 组两张立绘（色彩和光）+ v4-scene/scene_ferry_2（画法和完成度）。人物参考：图中出现的人用其立绘基准图。

```
[STYLE_SCENE]
Single finished full-bleed landscape 16:9 at the highest resolution available. A masterful figurative oil painting by the same painter as the approved portraits. If reference images are attached: the approved portraits are colour and light references, match the painter's expressive anatomy, golden yellow against flushed reds, violet halftones and deep petrol teal; the approved finished scene is the reference for paint handling and finish, not for composition. Fully covered opaque paint to every edge. Clean luminous colour masses, decisively separated values, no muddy grey-browns. Long confident loaded brushwork following the form. Exquisitely resolved focal drawing in the eyes, fingers, joints, garment construction and materials; economical yet definite edges even in the distance. No blur. Clear maskable silhouettes against continuous masses of atmosphere: sky, water, mist, smoke, fire and grass painted as whole unbroken masses.

[SCENE3]
Only the left 58% of the picture holds the story, the people, the key objects and the bright light. The right 42% is genuinely quiet: low-contrast, cool, dark continuous planes of sky, water, wall, ground or shadow, with no faces and no bright light, because an interface panel covers it. Heads and key objects do not touch the top or bottom edge. Figures can be any size the story needs.

[AVOID3]
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[THIS IMAGE]
Title image. Dusk on a wide, slow northern river plain under a heavy low sky. A muddy cart track runs from the lower-left foreground toward the river in the middle distance, where one heavy flat-bottomed wooden ferry barge waits at a plank jetty. Four small travellers walk away from the viewer along the track, seen from behind, in the lower-left third:
- YOU: a man in his early forties, medium height and lean, with a long narrow weathered face, hollow cheeks, heavy eyelids over pale grey-blue eyes, short untidy ash-brown hair greying at the temples, and a short grey-flecked beard; he wears a faded grey-blue wool hood-and-cowl wrapped around his neck and shoulders, a brown coarse wool tunic belted with plain leather, and a rolled bedroll bundle tied with leather straps slung across his back, its strap crossing his chest.
- VANI: a distinctly womanly, powerful, broad, stocky working woman aged 34, the strongest of the group, with a labourer's thick neck and heavy round cheeks on a square jaw, uneven puffy eyelids with one slightly higher, pale grey eyes, a broad once-broken nose bent sideways, a soft fold under the chin, dry full lips, windburn and freckles, a fine pale old scar through HER LEFT eyebrow (viewer right), and chopped dark straw-blond hair cut untidily short around the ears; no make-up. She wears a faded rust-red padded wool coat with soft sagging quilting and a plain lace cord at the collar, under a small dark worn leather vest, no armour; at her belt a heavy straight-backed single-edged long knife and a leather purse with two separate pouches.
- MONK: a thin, tall, slightly stooped man of about fifty, with a long gaunt face, a high hooked nose, deep-set pale grey eyes, a shaved head with grey stubble growing back, grey stubble on his jaw and hollow cheeks; he wears a coarse undyed grey-brown wool monk's habit with the hood down on his shoulders and a plain hemp rope belt, a long black cord tied with many knots of different sizes wound around his left wrist and forearm, and a cloth pouch at his belt from which a small stone mortar and wooden pestle show; his fingertips are stained green-brown by herbs.
- KID: an ordinary fourteen-year-old boy, small and thin for his age, with a narrow freckled face, a pointed chin, large wary hazel eyes, messy unevenly cut dirty red-brown hair and a small chipped front tooth; he wears a patched mustard-yellow wool coat far too big for him with sleeves hanging past his hands, a buttoned linen shirt underneath, a rope for a belt, patched wool hose and worn leather shoes, with a small iron awl tucked in the rope belt; one hand is often pressed flat against his chest, where something is hidden. Fully and decently clothed.
The upper-left 40% is a dark, heavy mass of cloud in violet, green-grey and brown, painted as one continuous moving sky, calm and empty for the title. A thin, muted ochre line of light lies low on the horizon at the left, dull, not a vivid sunset. Reeds and wet grass along the track as continuous masses. The right 40% is dark empty riverbank and dim sky, low detail.
```

#### 4.2.2 `scene_inn`（P0，已通过（v4-scene/scene_inn，直接交付））

- 内容：驿站：木桁架墙上钉满空白欠条，老板娘按钉子。
- 原图 16:9，工具最大尺寸（3840×2160 为佳），不裁，交付 1920×1080，不透明。
- 风格参考：v3-pilot B 组两张立绘（色彩和光）+ v4-scene/scene_ferry_2（画法和完成度）。人物参考：图中出现的人用其立绘基准图。

```
[STYLE_SCENE]
Single finished full-bleed landscape 16:9 at the highest resolution available. A masterful figurative oil painting by the same painter as the approved portraits. If reference images are attached: the approved portraits are colour and light references, match the painter's expressive anatomy, golden yellow against flushed reds, violet halftones and deep petrol teal; the approved finished scene is the reference for paint handling and finish, not for composition. Fully covered opaque paint to every edge. Clean luminous colour masses, decisively separated values, no muddy grey-browns. Long confident loaded brushwork following the form. Exquisitely resolved focal drawing in the eyes, fingers, joints, garment construction and materials; economical yet definite edges even in the distance. No blur. Clear maskable silhouettes against continuous masses of atmosphere: sky, water, mist, smoke, fire and grass painted as whole unbroken masses.

[SCENE3]
Only the left 58% of the picture holds the story, the people, the key objects and the bright light. The right 42% is genuinely quiet: low-contrast, cool, dark continuous planes of sky, water, wall, ground or shadow, with no faces and no bright light, because an interface panel covers it. Heads and key objects do not touch the top or bottom edge. Figures can be any size the story needs.

[AVOID3]
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[THIS IMAGE]
Interior only. A poor northern roadside inn on a wet grey morning, a low overhead beam raking diagonally. The innkeeper, INNKEEPER: a stout woman in her late forties, with a round flushed face, small shrewd eyes and greying brown hair tucked under a linen kerchief, sleeves rolled up, a stained linen apron over a brown wool dress., the sole figure, seen waist up at about 31% from the left, in intent three-quarter profile facing right, one thumb firmly pressing a small iron nail into a curling blank scrap on the wall at eye level, her other hand supporting its lower edge. Dozens of completely BLANK curling parchment scraps nailed in uneven rows on pale clay daub between dark oak beams left of centre, each with its own cast shadow and iron nail head. A heavy plank table at left-centre with one small burning clay oil lamp, warm ochre key light on her cheek and fingers against cold violet-teal daylight. At the far left an open plank door with forged hinges; outside, a plain wooden board hanging from an iron bracket, painted only with a naturalistic picture of a pillow, a wet muddy lane and a turf-roofed cottage in a broad veil of rain mist. Deep petrol and plum shadows across the right plank wall, a low bench and the earthen floor. Right side quiet and empty.
```

#### 4.2.3 `scene_backroom`（P1，重画）

- 内容：序：老秤床前，四人俯身听。
- 原图 16:9，工具最大尺寸（3840×2160 为佳），不裁，交付 1920×1080，不透明。
- 风格参考：v3-pilot B 组两张立绘（色彩和光）+ v4-scene/scene_ferry_2（画法和完成度）。人物参考：图中出现的人用其立绘基准图。

```
[STYLE_SCENE]
Single finished full-bleed landscape 16:9 at the highest resolution available. A masterful figurative oil painting by the same painter as the approved portraits. If reference images are attached: the approved portraits are colour and light references, match the painter's expressive anatomy, golden yellow against flushed reds, violet halftones and deep petrol teal; the approved finished scene is the reference for paint handling and finish, not for composition. Fully covered opaque paint to every edge. Clean luminous colour masses, decisively separated values, no muddy grey-browns. Long confident loaded brushwork following the form. Exquisitely resolved focal drawing in the eyes, fingers, joints, garment construction and materials; economical yet definite edges even in the distance. No blur. Clear maskable silhouettes against continuous masses of atmosphere: sky, water, mist, smoke, fire and grass painted as whole unbroken masses.

[SCENE3]
Only the left 58% of the picture holds the story, the people, the key objects and the bright light. The right 42% is genuinely quiet: low-contrast, cool, dark continuous planes of sky, water, wall, ground or shadow, with no faces and no bright light, because an interface panel covers it. Heads and key objects do not touch the top or bottom edge. Figures can be any size the story needs.

[AVOID3]
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[THIS IMAGE]
Night, the cramped back room of a poor northern inn: low timber-framed walls of dark posts and clay daub, a low beamed ceiling. On the left, a dying old man lies in a low wooden box bed under a grey wool blanket: LAOCHENG: a very old, very thin man with a long sunken face, sparse white hair and a thin white beard, deep lines and cloudy pale eyes, in a worn grey wool shirt.. On the wall above the bed hangs his steelyard balance from a nail: a plain iron beam with a hook, its sliding counterweight missing, no marks on the beam. A single small clay oil lamp on a stool beside the bed is the only light, muted ochre-orange. Four people lean in around the bed, faces only rough strokes:
- YOU: a man in his early forties, medium height and lean, with a long narrow weathered face, hollow cheeks, heavy eyelids over pale grey-blue eyes, short untidy ash-brown hair greying at the temples, and a short grey-flecked beard; he wears a faded grey-blue wool hood-and-cowl wrapped around his neck and shoulders, a brown coarse wool tunic belted with plain leather, and a rolled bedroll bundle tied with leather straps slung across his back, its strap crossing his chest., bending down with his ear to the old man's mouth
- VANI: a distinctly womanly, powerful, broad, stocky working woman aged 34, the strongest of the group, with a labourer's thick neck and heavy round cheeks on a square jaw, uneven puffy eyelids with one slightly higher, pale grey eyes, a broad once-broken nose bent sideways, a soft fold under the chin, dry full lips, windburn and freckles, a fine pale old scar through HER LEFT eyebrow (viewer right), and chopped dark straw-blond hair cut untidily short around the ears; no make-up. She wears a faded rust-red padded wool coat with soft sagging quilting and a plain lace cord at the collar, under a small dark worn leather vest, no armour; at her belt a heavy straight-backed single-edged long knife and a leather purse with two separate pouches.
- MONK: a thin, tall, slightly stooped man of about fifty, with a long gaunt face, a high hooked nose, deep-set pale grey eyes, a shaved head with grey stubble growing back, grey stubble on his jaw and hollow cheeks; he wears a coarse undyed grey-brown wool monk's habit with the hood down on his shoulders and a plain hemp rope belt, a long black cord tied with many knots of different sizes wound around his left wrist and forearm, and a cloth pouch at his belt from which a small stone mortar and wooden pestle show; his fingertips are stained green-brown by herbs.
- KID: an ordinary fourteen-year-old boy, small and thin for his age, with a narrow freckled face, a pointed chin, large wary hazel eyes, messy unevenly cut dirty red-brown hair and a small chipped front tooth; he wears a patched mustard-yellow wool coat far too big for him with sleeves hanging past his hands, a buttoned linen shirt underneath, a rope for a belt, patched wool hose and worn leather shoes, with a small iron awl tucked in the rope belt; one hand is often pressed flat against his chest, where something is hidden. Fully and decently clothed., standing half behind the others near the door
Heavy dirty shadows of brown, green and violet. The right 40% is a dark plank wall and a closed plank door in shadow, low detail.
```

#### 4.2.4 `scene_road`（P0，重画）

- 内容：路上：凹陷的泥路岔口，空白路牌。
- 原图 16:9，工具最大尺寸（3840×2160 为佳），不画人，交付 1920×1080，不透明。
- 风格参考：v3-pilot B 组两张立绘（色彩和光）+ v4-scene/scene_ferry_2（画法和完成度）。人物参考：图中出现的人用其立绘基准图。

```
[STYLE_SCENE]
Single finished full-bleed landscape 16:9 at the highest resolution available. A masterful figurative oil painting by the same painter as the approved portraits. If reference images are attached: the approved portraits are colour and light references, match the painter's expressive anatomy, golden yellow against flushed reds, violet halftones and deep petrol teal; the approved finished scene is the reference for paint handling and finish, not for composition. Fully covered opaque paint to every edge. Clean luminous colour masses, decisively separated values, no muddy grey-browns. Long confident loaded brushwork following the form. Exquisitely resolved focal drawing in the eyes, fingers, joints, garment construction and materials; economical yet definite edges even in the distance. No blur. Clear maskable silhouettes against continuous masses of atmosphere: sky, water, mist, smoke, fire and grass painted as whole unbroken masses.

[SCENE3]
Only the left 58% of the picture holds the story, the people, the key objects and the bright light. The right 42% is genuinely quiet: low-contrast, cool, dark continuous planes of sky, water, wall, ground or shadow, with no faces and no bright light, because an interface panel covers it. Heads and key objects do not touch the top or bottom edge. Figures can be any size the story needs.

[AVOID3]
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[THIS IMAGE]
A sunken muddy lane between low earth banks and dry-stone field walls under a heavy overcast northern sky, no people. At left-centre the lane forks; at the fork stands a leaning wooden signpost with three arms, every board completely blank and bleached pale, the one light accent of the image. Deep cart ruts and long puddles reflecting the grey sky, dead brown grass and heather bent by the wind as continuous masses, a single bare wind-bent tree on the bank. The sky is one continuous mass of low moving cloud. The right 40% is the lane receding into grey-brown moor and mist, low detail.
```

#### 4.2.5 `scene_ditch`（P1，重画）

- 内容：泥沟：积水的沟，麻七蹲在土坎上，两个刀手涉水走来。
- 原图 16:9，工具最大尺寸（3840×2160 为佳），不裁，交付 1920×1080，不透明。
- 风格参考：v3-pilot B 组两张立绘（色彩和光）+ v4-scene/scene_ferry_2（画法和完成度）。人物参考：图中出现的人用其立绘基准图。

```
[STYLE_SCENE]
Single finished full-bleed landscape 16:9 at the highest resolution available. A masterful figurative oil painting by the same painter as the approved portraits. If reference images are attached: the approved portraits are colour and light references, match the painter's expressive anatomy, golden yellow against flushed reds, violet halftones and deep petrol teal; the approved finished scene is the reference for paint handling and finish, not for composition. Fully covered opaque paint to every edge. Clean luminous colour masses, decisively separated values, no muddy grey-browns. Long confident loaded brushwork following the form. Exquisitely resolved focal drawing in the eyes, fingers, joints, garment construction and materials; economical yet definite edges even in the distance. No blur. Clear maskable silhouettes against continuous masses of atmosphere: sky, water, mist, smoke, fire and grass painted as whole unbroken masses.

[SCENE3]
Only the left 58% of the picture holds the story, the people, the key objects and the bright light. The right 42% is genuinely quiet: low-contrast, cool, dark continuous planes of sky, water, wall, ground or shadow, with no faces and no bright light, because an interface panel covers it. Heads and key objects do not touch the top or bottom edge. Figures can be any size the story needs.

[AVOID3]
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[THIS IMAGE]
A flooded gully between steep grassy banks under a dark rain sky. Brown water lies along the whole gully floor as one long continuous sheet, rain-dimpled. On the left bank a man crouches, watching the viewer: MAQI: a wiry man in his forties with a narrow pockmarked face, a sly half-grin missing one canine tooth, greasy dark shoulder-length hair held back with a rag, a tar-stained oilcloth coat, a short knife at his belt and a short cudgel in his hand.. Further down the gully, two rough men in dark oilcloth wade toward the viewer with short knives and cudgels. Tall wet reeds and grass on the banks bend in the wind as continuous masses. The right 40% is the empty gully and its far bank fading into rain, low detail.
```

#### 4.2.6 `scene_campfire`（P0，重画）

- 内容：第一夜：荒野篝火，四人围坐。
- 原图 16:9，工具最大尺寸（3840×2160 为佳），两夜共用，交付 1920×1080，不透明。
- 风格参考：v3-pilot B 组两张立绘（色彩和光）+ v4-scene/scene_ferry_2（画法和完成度）。人物参考：图中出现的人用其立绘基准图。

```
[STYLE_SCENE]
Single finished full-bleed landscape 16:9 at the highest resolution available. A masterful figurative oil painting by the same painter as the approved portraits. If reference images are attached: the approved portraits are colour and light references, match the painter's expressive anatomy, golden yellow against flushed reds, violet halftones and deep petrol teal; the approved finished scene is the reference for paint handling and finish, not for composition. Fully covered opaque paint to every edge. Clean luminous colour masses, decisively separated values, no muddy grey-browns. Long confident loaded brushwork following the form. Exquisitely resolved focal drawing in the eyes, fingers, joints, garment construction and materials; economical yet definite edges even in the distance. No blur. Clear maskable silhouettes against continuous masses of atmosphere: sky, water, mist, smoke, fire and grass painted as whole unbroken masses.

[SCENE3]
Only the left 58% of the picture holds the story, the people, the key objects and the bright light. The right 42% is genuinely quiet: low-contrast, cool, dark continuous planes of sky, water, wall, ground or shadow, with no faces and no bright light, because an interface panel covers it. Heads and key objects do not touch the top or bottom edge. Figures can be any size the story needs.

[AVOID3]
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[THIS IMAGE]
Night on open northern heath. A small campfire burns on bare ground at left-centre, the only light source, a warm muted ochre-orange core, the flames painted as one continuous mass. Four travellers sit around it, lit from below, their far sides sinking into darkness:
- YOU: a man in his early forties, medium height and lean, with a long narrow weathered face, hollow cheeks, heavy eyelids over pale grey-blue eyes, short untidy ash-brown hair greying at the temples, and a short grey-flecked beard; he wears a faded grey-blue wool hood-and-cowl wrapped around his neck and shoulders, a brown coarse wool tunic belted with plain leather, and a rolled bedroll bundle tied with leather straps slung across his back, its strap crossing his chest., sitting on the near side, seen partly from behind
- VANI: a distinctly womanly, powerful, broad, stocky working woman aged 34, the strongest of the group, with a labourer's thick neck and heavy round cheeks on a square jaw, uneven puffy eyelids with one slightly higher, pale grey eyes, a broad once-broken nose bent sideways, a soft fold under the chin, dry full lips, windburn and freckles, a fine pale old scar through HER LEFT eyebrow (viewer right), and chopped dark straw-blond hair cut untidily short around the ears; no make-up. She wears a faded rust-red padded wool coat with soft sagging quilting and a plain lace cord at the collar, under a small dark worn leather vest, no armour; at her belt a heavy straight-backed single-edged long knife and a leather purse with two separate pouches., sitting nearest the dark with the long knife across her knees
- MONK: a thin, tall, slightly stooped man of about fifty, with a long gaunt face, a high hooked nose, deep-set pale grey eyes, a shaved head with grey stubble growing back, grey stubble on his jaw and hollow cheeks; he wears a coarse undyed grey-brown wool monk's habit with the hood down on his shoulders and a plain hemp rope belt, a long black cord tied with many knots of different sizes wound around his left wrist and forearm, and a cloth pouch at his belt from which a small stone mortar and wooden pestle show; his fingertips are stained green-brown by herbs., sitting upright, working the knots of his cord
- KID: an ordinary fourteen-year-old boy, small and thin for his age, with a narrow freckled face, a pointed chin, large wary hazel eyes, messy unevenly cut dirty red-brown hair and a small chipped front tooth; he wears a patched mustard-yellow wool coat far too big for him with sleeves hanging past his hands, a buttoned linen shirt underneath, a rope for a belt, patched wool hose and worn leather shoes, with a small iron awl tucked in the rope belt; one hand is often pressed flat against his chest, where something is hidden. Fully and decently clothed., curled up between the big woman and the fire
Faces are only a few rough strokes. Around them a deep dirty darkness of green, violet and brown, heather and one low boulder in silhouette; smoke rising as one continuous soft mass. The right 40% is almost dark: faint ground and night sky, low detail.
```

#### 4.2.7 `scene_campfire_rock`（P1，重画）

- 内容：第二夜：巨石下的火，四人，一人站在火光边上。
- 原图 16:9，工具最大尺寸（3840×2160 为佳），不裁，交付 1920×1080，不透明。
- 风格参考：v3-pilot B 组两张立绘（色彩和光）+ v4-scene/scene_ferry_2（画法和完成度）。人物参考：图中出现的人用其立绘基准图。

```
[STYLE_SCENE]
Single finished full-bleed landscape 16:9 at the highest resolution available. A masterful figurative oil painting by the same painter as the approved portraits. If reference images are attached: the approved portraits are colour and light references, match the painter's expressive anatomy, golden yellow against flushed reds, violet halftones and deep petrol teal; the approved finished scene is the reference for paint handling and finish, not for composition. Fully covered opaque paint to every edge. Clean luminous colour masses, decisively separated values, no muddy grey-browns. Long confident loaded brushwork following the form. Exquisitely resolved focal drawing in the eyes, fingers, joints, garment construction and materials; economical yet definite edges even in the distance. No blur. Clear maskable silhouettes against continuous masses of atmosphere: sky, water, mist, smoke, fire and grass painted as whole unbroken masses.

[SCENE3]
Only the left 58% of the picture holds the story, the people, the key objects and the bright light. The right 42% is genuinely quiet: low-contrast, cool, dark continuous planes of sky, water, wall, ground or shadow, with no faces and no bright light, because an interface panel covers it. Heads and key objects do not touch the top or bottom edge. Figures can be any size the story needs.

[AVOID3]
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[THIS IMAGE]
Night. A campfire built in the shelter of a huge dark boulder at left, the firelight thrown up across the rough rock face in muted ochre-orange. Four travellers sit close to the fire, faces only rough strokes:
- YOU: a man in his early forties, medium height and lean, with a long narrow weathered face, hollow cheeks, heavy eyelids over pale grey-blue eyes, short untidy ash-brown hair greying at the temples, and a short grey-flecked beard; he wears a faded grey-blue wool hood-and-cowl wrapped around his neck and shoulders, a brown coarse wool tunic belted with plain leather, and a rolled bedroll bundle tied with leather straps slung across his back, its strap crossing his chest.
- VANI: a distinctly womanly, powerful, broad, stocky working woman aged 34, the strongest of the group, with a labourer's thick neck and heavy round cheeks on a square jaw, uneven puffy eyelids with one slightly higher, pale grey eyes, a broad once-broken nose bent sideways, a soft fold under the chin, dry full lips, windburn and freckles, a fine pale old scar through HER LEFT eyebrow (viewer right), and chopped dark straw-blond hair cut untidily short around the ears; no make-up. She wears a faded rust-red padded wool coat with soft sagging quilting and a plain lace cord at the collar, under a small dark worn leather vest, no armour; at her belt a heavy straight-backed single-edged long knife and a leather purse with two separate pouches.
- MONK: a thin, tall, slightly stooped man of about fifty, with a long gaunt face, a high hooked nose, deep-set pale grey eyes, a shaved head with grey stubble growing back, grey stubble on his jaw and hollow cheeks; he wears a coarse undyed grey-brown wool monk's habit with the hood down on his shoulders and a plain hemp rope belt, a long black cord tied with many knots of different sizes wound around his left wrist and forearm, and a cloth pouch at his belt from which a small stone mortar and wooden pestle show; his fingertips are stained green-brown by herbs., standing a little apart at the edge of the light
- KID: an ordinary fourteen-year-old boy, small and thin for his age, with a narrow freckled face, a pointed chin, large wary hazel eyes, messy unevenly cut dirty red-brown hair and a small chipped front tooth; he wears a patched mustard-yellow wool coat far too big for him with sleeves hanging past his hands, a buttoned linen shirt underneath, a rope for a belt, patched wool hose and worn leather shoes, with a small iron awl tucked in the rope belt; one hand is often pressed flat against his chest, where something is hidden. Fully and decently clothed.
Beyond the boulder a deep dirty darkness of green, violet and brown; smoke and the fire as continuous masses. The right 40% is dark ground and night sky, low detail.
```

#### 4.2.8 `scene_campfire_rock_empty`（P1，重画）

- 内容：第二夜空景：同一块巨石和火，没有人，只有铺盖卷和布袋。
- 原图 16:9，工具最大尺寸（3840×2160 为佳），构图、视角、石头和火的位置与 scene_campfire_rock 完全一致，只是没有人。以 scene_campfire_rock 作参考图，交付 1920×1080，不透明。
- 风格参考：v3-pilot B 组两张立绘（色彩和光）+ v4-scene/scene_ferry_2（画法和完成度）。人物参考：图中出现的人用其立绘基准图。另以 scene_campfire_rock 作构图参考。

```
[STYLE_SCENE]
Single finished full-bleed landscape 16:9 at the highest resolution available. A masterful figurative oil painting by the same painter as the approved portraits. If reference images are attached: the approved portraits are colour and light references, match the painter's expressive anatomy, golden yellow against flushed reds, violet halftones and deep petrol teal; the approved finished scene is the reference for paint handling and finish, not for composition. Fully covered opaque paint to every edge. Clean luminous colour masses, decisively separated values, no muddy grey-browns. Long confident loaded brushwork following the form. Exquisitely resolved focal drawing in the eyes, fingers, joints, garment construction and materials; economical yet definite edges even in the distance. No blur. Clear maskable silhouettes against continuous masses of atmosphere: sky, water, mist, smoke, fire and grass painted as whole unbroken masses.

[SCENE3]
Only the left 58% of the picture holds the story, the people, the key objects and the bright light. The right 42% is genuinely quiet: low-contrast, cool, dark continuous planes of sky, water, wall, ground or shadow, with no faces and no bright light, because an interface panel covers it. Heads and key objects do not touch the top or bottom edge. Figures can be any size the story needs.

[AVOID3]
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[THIS IMAGE]
Exactly the same place, viewpoint and composition as the reference image: the campfire in the shelter of a huge dark boulder at left, the firelight thrown across the rock face in muted ochre-orange. Nobody is there. By the fire lie a rolled bedroll tied with leather straps and a dark cloth sack. Smoke and fire as continuous masses. Deep dirty darkness of green, violet and brown beyond. The right 40% is dark ground and night sky, low detail.
```

#### 4.2.9 `scene_morning`（P1，重画）

- 内容：第一天清晨：路边，货郎站着递出一个小木盒。
- 原图 16:9，工具最大尺寸（3840×2160 为佳），不裁，交付 1920×1080，不透明。
- 风格参考：v3-pilot B 组两张立绘（色彩和光）+ v4-scene/scene_ferry_2（画法和完成度）。人物参考：图中出现的人用其立绘基准图。

```
[STYLE_SCENE]
Single finished full-bleed landscape 16:9 at the highest resolution available. A masterful figurative oil painting by the same painter as the approved portraits. If reference images are attached: the approved portraits are colour and light references, match the painter's expressive anatomy, golden yellow against flushed reds, violet halftones and deep petrol teal; the approved finished scene is the reference for paint handling and finish, not for composition. Fully covered opaque paint to every edge. Clean luminous colour masses, decisively separated values, no muddy grey-browns. Long confident loaded brushwork following the form. Exquisitely resolved focal drawing in the eyes, fingers, joints, garment construction and materials; economical yet definite edges even in the distance. No blur. Clear maskable silhouettes against continuous masses of atmosphere: sky, water, mist, smoke, fire and grass painted as whole unbroken masses.

[SCENE3]
Only the left 58% of the picture holds the story, the people, the key objects and the bright light. The right 42% is genuinely quiet: low-contrast, cool, dark continuous planes of sky, water, wall, ground or shadow, with no faces and no bright light, because an interface panel covers it. Heads and key objects do not touch the top or bottom edge. Figures can be any size the story needs.

[AVOID3]
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[THIS IMAGE]
Dawn at the edge of a muddy country lane, cold grey-blue light, frost on dead grass and heather. At left-centre a travelling pedlar stands beside a tall wooden carrying frame he has set down, loaded with bundles of cloth, coils of rope and small wooden boxes; he is a lean bearded man in a hooded brown wool cloak and leather boots, holding out a small round wooden salve box. A thin line of smoke rises from last night's dead fire. The one light accent is the first pale light on the wet lane. The sky is one continuous mass of thin cloud and mist. The right 40% is the empty lane and grey fields fading into mist, low detail.
```

#### 4.2.10 `scene_slope`（P0，重画）

- 内容：石坡：一排无字立石，坡顶弓手，妇人跪在石前。
- 原图 16:9，工具最大尺寸（3840×2160 为佳），不裁，交付 1920×1080，不透明。
- 风格参考：v3-pilot B 组两张立绘（色彩和光）+ v4-scene/scene_ferry_2（画法和完成度）。人物参考：图中出现的人用其立绘基准图。

```
[STYLE_SCENE]
Single finished full-bleed landscape 16:9 at the highest resolution available. A masterful figurative oil painting by the same painter as the approved portraits. If reference images are attached: the approved portraits are colour and light references, match the painter's expressive anatomy, golden yellow against flushed reds, violet halftones and deep petrol teal; the approved finished scene is the reference for paint handling and finish, not for composition. Fully covered opaque paint to every edge. Clean luminous colour masses, decisively separated values, no muddy grey-browns. Long confident loaded brushwork following the form. Exquisitely resolved focal drawing in the eyes, fingers, joints, garment construction and materials; economical yet definite edges even in the distance. No blur. Clear maskable silhouettes against continuous masses of atmosphere: sky, water, mist, smoke, fire and grass painted as whole unbroken masses.

[SCENE3]
Only the left 58% of the picture holds the story, the people, the key objects and the bright light. The right 42% is genuinely quiet: low-contrast, cool, dark continuous planes of sky, water, wall, ground or shadow, with no faces and no bright light, because an interface panel covers it. Heads and key objects do not touch the top or bottom edge. Figures can be any size the story needs.

[AVOID3]
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[THIS IMAGE]
A bleak northern hillside on an overcast afternoon. A narrow stony path climbs from the lower left toward the upper left. Along the slope stands a row of rough upright standing stones of different heights, their faces worn completely smooth and blank, no carving of any kind; the nearest stone catches a pale highlight. At the top of the slope, small dark silhouettes of three archers with longbows against a strip of pale, sickly yellow-grey sky. Halfway up, a tiny woman in a dark shawl kneels before one of the stones. Wind-bent grass and heather as continuous masses, low cloud as one continuous mass. The right 40% is bare grey slope falling away into fog, low detail.
```

#### 4.2.11 `scene_soup`（P1，重画）

- 内容：汤摊：河边木板棚，三脚架吊铁锅，长凳上坐着等船的人。
- 原图 16:9，工具最大尺寸（3840×2160 为佳），不裁，交付 1920×1080，不透明。
- 风格参考：v3-pilot B 组两张立绘（色彩和光）+ v4-scene/scene_ferry_2（画法和完成度）。人物参考：图中出现的人用其立绘基准图。

```
[STYLE_SCENE]
Single finished full-bleed landscape 16:9 at the highest resolution available. A masterful figurative oil painting by the same painter as the approved portraits. If reference images are attached: the approved portraits are colour and light references, match the painter's expressive anatomy, golden yellow against flushed reds, violet halftones and deep petrol teal; the approved finished scene is the reference for paint handling and finish, not for composition. Fully covered opaque paint to every edge. Clean luminous colour masses, decisively separated values, no muddy grey-browns. Long confident loaded brushwork following the form. Exquisitely resolved focal drawing in the eyes, fingers, joints, garment construction and materials; economical yet definite edges even in the distance. No blur. Clear maskable silhouettes against continuous masses of atmosphere: sky, water, mist, smoke, fire and grass painted as whole unbroken masses.

[SCENE3]
Only the left 58% of the picture holds the story, the people, the key objects and the bright light. The right 42% is genuinely quiet: low-contrast, cool, dark continuous planes of sky, water, wall, ground or shadow, with no faces and no bright light, because an interface panel covers it. Heads and key objects do not touch the top or bottom edge. Figures can be any size the story needs.

[AVOID3]
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[THIS IMAGE]
Early morning on a northern riverbank near a ferry landing. At left-centre, a poor soup stall: a lean-to of rough planks with a turf roof, an iron cauldron hanging from a tripod over an open fire, thick white steam rising as one continuous mass, a few wooden bowls on a plank. Two or three waiting travellers in hooded wool cloaks sit hunched on a bench with bowls. No banners, no flags, no signs. The one warm accent is the fire under the cauldron, muted ochre. Cold grey-blue light on the river behind, the water as one continuous mass. The right 40% is the misty river and the far bank, low detail.
```

#### 4.2.12 `scene_ferry`（P0，已通过（v4-scene/scene_ferry_2，直接交付））

- 内容：渡口：疤脸站在渡船上，低日逆光。
- 原图 16:9，工具最大尺寸（3840×2160 为佳），不裁，交付 1920×1080，不透明。
- 风格参考：v3-pilot B 组两张立绘（色彩和光）+ v4-scene/scene_ferry_2（画法和完成度）。人物参考：图中出现的人用其立绘基准图。

```
[STYLE_SCENE]
Single finished full-bleed landscape 16:9 at the highest resolution available. A masterful figurative oil painting by the same painter as the approved portraits. If reference images are attached: the approved portraits are colour and light references, match the painter's expressive anatomy, golden yellow against flushed reds, violet halftones and deep petrol teal; the approved finished scene is the reference for paint handling and finish, not for composition. Fully covered opaque paint to every edge. Clean luminous colour masses, decisively separated values, no muddy grey-browns. Long confident loaded brushwork following the form. Exquisitely resolved focal drawing in the eyes, fingers, joints, garment construction and materials; economical yet definite edges even in the distance. No blur. Clear maskable silhouettes against continuous masses of atmosphere: sky, water, mist, smoke, fire and grass painted as whole unbroken masses.

[SCENE3]
Only the left 58% of the picture holds the story, the people, the key objects and the bright light. The right 42% is genuinely quiet: low-contrast, cool, dark continuous planes of sky, water, wall, ground or shadow, with no faces and no bright light, because an interface panel covers it. Heads and key objects do not touch the top or bottom edge. Figures can be any size the story needs.

[AVOID3]
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[THIS IMAGE]
Dusk at the ferry. A lurching diagonal plank jetty with thick posts in the lower left foreground. On a low flat wooden ferry boat, leaning forward with his head down glaring up from under his brow, one fist holding the hammer hanging down at his thigh: SCAR: a male ferryman of 38 made prematurely old by years of night shifts, heavy but not athletic, with a broad sagging flat jowly face, balding close-cropped dark brown hair, small pale uneven eyes recessed above drooping bags, a crooked bulbous drinker's nose, windburn, a dry slack lower lip, grizzled stubble and folds of fat at the neck; ONE pale old smooth curved scar runs from HIS RIGHT temple diagonally along his right cheek to the jaw (viewer LEFT), never jagged; he wears a tar-black oilskin coat fallen open over a dingy unfastened grey linen shirt, and carries a blunt rectangular iron sledgehammer on a straight wooden shaft. Two smaller dark boatmen with long boathooks stand behind him. All three stand INSIDE the boat behind one unbroken solid wooden gunwale that crosses in front of all three and hides their legs; the hammer above the rail. The whole bow within the left 56% of the frame. Wet plank seams, iron fastenings, a taut twisted rope from a jetty post to the bow bollard, tied convincingly. Tiny waiting people and turf huts far left. A low wedge of pale gold sun under sweeping diagonal violet clouds; one long broken trail of gold on broad dark teal swells from the left horizon past the boat to the bottom. A lateral strip of mist at the far bank. Right side: open, uninterrupted deep blue-violet sky and petrol water with a few long horizontal currents.
```

#### 4.2.13 `scene_end_shore`（P0，重画）

- 内容：结尾北岸：阿满站在岸上，渡船刚靠岸，山上破修院。
- 原图 16:9，工具最大尺寸（3840×2160 为佳），所有过了河、疤脸停手的结尾共用，交付 1920×1080，不透明。
- 风格参考：v3-pilot B 组两张立绘（色彩和光）+ v4-scene/scene_ferry_2（画法和完成度）。人物参考：图中出现的人用其立绘基准图。

```
[STYLE_SCENE]
Single finished full-bleed landscape 16:9 at the highest resolution available. A masterful figurative oil painting by the same painter as the approved portraits. If reference images are attached: the approved portraits are colour and light references, match the painter's expressive anatomy, golden yellow against flushed reds, violet halftones and deep petrol teal; the approved finished scene is the reference for paint handling and finish, not for composition. Fully covered opaque paint to every edge. Clean luminous colour masses, decisively separated values, no muddy grey-browns. Long confident loaded brushwork following the form. Exquisitely resolved focal drawing in the eyes, fingers, joints, garment construction and materials; economical yet definite edges even in the distance. No blur. Clear maskable silhouettes against continuous masses of atmosphere: sky, water, mist, smoke, fire and grass painted as whole unbroken masses.

[SCENE3]
Only the left 58% of the picture holds the story, the people, the key objects and the bright light. The right 42% is genuinely quiet: low-contrast, cool, dark continuous planes of sky, water, wall, ground or shadow, with no faces and no bright light, because an interface panel covers it. Heads and key objects do not touch the top or bottom edge. Figures can be any size the story needs.

[AVOID3]
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[THIS IMAGE]
Early morning on the north bank of a wide river, cold pale light. At left, a muddy landing where the heavy flat ferry barge has just pulled in, ropes slack in the water. On the bank stands an old woman, waiting, hands folded: AMAN: an old woman in her seventies with a long face and deep lines like her late brother, white hair wrapped in a white linen head-cloth, a very straight back, a plain dark wool cloak, and a calm, hard, attentive gaze.. Behind her a low dry-stone wall and, on a hill, the broken grey stone walls of a ruined monastery with one plain round-arched doorway and a squat square bell tower without a roof; no gate tower, no upturned eaves, no inscriptions. Cold grey-blue light on the water and wet mud. Mist over the river as one continuous mass. The right 40% is river mist and pale water, low detail.
```

#### 4.2.14 `scene_end_held`（P1，重画）

- 内容：结尾·制住：南岸码头，疤脸被按在船板上，锤子踢开，远处北岸山上小小的阿满。
- 原图 16:9，工具最大尺寸（3840×2160 为佳），不裁，交付 1920×1080，不透明。
- 风格参考：v3-pilot B 组两张立绘（色彩和光）+ v4-scene/scene_ferry_2（画法和完成度）。人物参考：图中出现的人用其立绘基准图。

```
[STYLE_SCENE]
Single finished full-bleed landscape 16:9 at the highest resolution available. A masterful figurative oil painting by the same painter as the approved portraits. If reference images are attached: the approved portraits are colour and light references, match the painter's expressive anatomy, golden yellow against flushed reds, violet halftones and deep petrol teal; the approved finished scene is the reference for paint handling and finish, not for composition. Fully covered opaque paint to every edge. Clean luminous colour masses, decisively separated values, no muddy grey-browns. Long confident loaded brushwork following the form. Exquisitely resolved focal drawing in the eyes, fingers, joints, garment construction and materials; economical yet definite edges even in the distance. No blur. Clear maskable silhouettes against continuous masses of atmosphere: sky, water, mist, smoke, fire and grass painted as whole unbroken masses.

[SCENE3]
Only the left 58% of the picture holds the story, the people, the key objects and the bright light. The right 42% is genuinely quiet: low-contrast, cool, dark continuous planes of sky, water, wall, ground or shadow, with no faces and no bright light, because an interface panel covers it. Heads and key objects do not touch the top or bottom edge. Figures can be any size the story needs.

[AVOID3]
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[THIS IMAGE]
Grey dusk at the south bank. At left, the heavy flat ferry barge moored at a plank jetty. On its deck, seen from a little distance, a heavyset man in a tar-blackened coat is pinned face-down by another kneeling man pressing on his shoulders; the iron sledgehammer lies kicked away at the edge of the deck. The pinned man: SCAR: a male ferryman of 38 made prematurely old by years of night shifts, heavy but not athletic, with a broad sagging flat jowly face, balding close-cropped dark brown hair, small pale uneven eyes recessed above drooping bags, a crooked bulbous drinker's nose, windburn, a dry slack lower lip, grizzled stubble and folds of fat at the neck; ONE pale old smooth curved scar runs from HIS RIGHT temple diagonally along his right cheek to the jaw (viewer LEFT), never jagged; he wears a tar-black oilskin coat fallen open over a dingy unfastened grey linen shirt, and carries a blunt rectangular iron sledgehammer on a straight wooden shaft.. Across the water, very small on the far hill, the upright figure of an old woman in a pale head-cloth stands watching. The river is one continuous mass of dark green-grey water with a cold band of light. The right 40% is open dark water and the far bank in mist, low detail.
```

#### 4.2.15 `scene_end_sail`（P1，重画）

- 内容：结尾·独航：雾里疤脸独自撑船离开，近处空码头。
- 原图 16:9，工具最大尺寸（3840×2160 为佳），不裁，交付 1920×1080，不透明。
- 风格参考：v3-pilot B 组两张立绘（色彩和光）+ v4-scene/scene_ferry_2（画法和完成度）。人物参考：图中出现的人用其立绘基准图。

```
[STYLE_SCENE]
Single finished full-bleed landscape 16:9 at the highest resolution available. A masterful figurative oil painting by the same painter as the approved portraits. If reference images are attached: the approved portraits are colour and light references, match the painter's expressive anatomy, golden yellow against flushed reds, violet halftones and deep petrol teal; the approved finished scene is the reference for paint handling and finish, not for composition. Fully covered opaque paint to every edge. Clean luminous colour masses, decisively separated values, no muddy grey-browns. Long confident loaded brushwork following the form. Exquisitely resolved focal drawing in the eyes, fingers, joints, garment construction and materials; economical yet definite edges even in the distance. No blur. Clear maskable silhouettes against continuous masses of atmosphere: sky, water, mist, smoke, fire and grass painted as whole unbroken masses.

[SCENE3]
Only the left 58% of the picture holds the story, the people, the key objects and the bright light. The right 42% is genuinely quiet: low-contrast, cool, dark continuous planes of sky, water, wall, ground or shadow, with no faces and no bright light, because an interface panel covers it. Heads and key objects do not touch the top or bottom edge. Figures can be any size the story needs.

[AVOID3]
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[THIS IMAGE]
A misty grey morning on a wide river. In the foreground at lower left, an empty plank jetty with a slack mooring rope trailing into the water. In the middle distance, left of centre, the heavy flat ferry barge moves away, poled by one man alone, his back to the viewer, leaning on a long pole: SCAR: a male ferryman of 38 made prematurely old by years of night shifts, heavy but not athletic, with a broad sagging flat jowly face, balding close-cropped dark brown hair, small pale uneven eyes recessed above drooping bags, a crooked bulbous drinker's nose, windburn, a dry slack lower lip, grizzled stubble and folds of fat at the neck; ONE pale old smooth curved scar runs from HIS RIGHT temple diagonally along his right cheek to the jaw (viewer LEFT), never jagged; he wears a tar-black oilskin coat fallen open over a dingy unfastened grey linen shirt, and carries a blunt rectangular iron sledgehammer on a straight wooden shaft.. Reeds along the near bank. Water and mist as continuous masses. The right 40% is open grey water and mist, low detail.
```

#### 4.2.16 `scene_end_night`（P1，重画）

- 内容：结尾·没过河：夜，南岸空码头和渡船，对岸一点灯火。
- 原图 16:9，工具最大尺寸（3840×2160 为佳），不裁，交付 1920×1080，不透明。
- 风格参考：v3-pilot B 组两张立绘（色彩和光）+ v4-scene/scene_ferry_2（画法和完成度）。人物参考：图中出现的人用其立绘基准图。

```
[STYLE_SCENE]
Single finished full-bleed landscape 16:9 at the highest resolution available. A masterful figurative oil painting by the same painter as the approved portraits. If reference images are attached: the approved portraits are colour and light references, match the painter's expressive anatomy, golden yellow against flushed reds, violet halftones and deep petrol teal; the approved finished scene is the reference for paint handling and finish, not for composition. Fully covered opaque paint to every edge. Clean luminous colour masses, decisively separated values, no muddy grey-browns. Long confident loaded brushwork following the form. Exquisitely resolved focal drawing in the eyes, fingers, joints, garment construction and materials; economical yet definite edges even in the distance. No blur. Clear maskable silhouettes against continuous masses of atmosphere: sky, water, mist, smoke, fire and grass painted as whole unbroken masses.

[SCENE3]
Only the left 58% of the picture holds the story, the people, the key objects and the bright light. The right 42% is genuinely quiet: low-contrast, cool, dark continuous planes of sky, water, wall, ground or shadow, with no faces and no bright light, because an interface panel covers it. Heads and key objects do not touch the top or bottom edge. Figures can be any size the story needs.

[AVOID3]
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[THIS IMAGE]
Night at a wide river, seen from the south bank. At left, an empty plank jetty and the moored ferry barge, dark and still, nobody on it. Across the water on the far bank, a few small warm lamp lights, muted ochre points, reflected as broken streaks on the black water; the water is one continuous mass. Low cloud overhead, deep dirty darkness of green, violet and brown. The right 40% is black water and night sky, low detail.
```

#### 4.2.17 `scene_end_deck`（P1，重画）

- 内容：结尾·疤脸死了：渡船板上一个人仰躺不动，锤子在一旁。
- 原图 16:9，工具最大尺寸（3840×2160 为佳），不裁，交付 1920×1080，不透明。
- 风格参考：v3-pilot B 组两张立绘（色彩和光）+ v4-scene/scene_ferry_2（画法和完成度）。人物参考：图中出现的人用其立绘基准图。

```
[STYLE_SCENE]
Single finished full-bleed landscape 16:9 at the highest resolution available. A masterful figurative oil painting by the same painter as the approved portraits. If reference images are attached: the approved portraits are colour and light references, match the painter's expressive anatomy, golden yellow against flushed reds, violet halftones and deep petrol teal; the approved finished scene is the reference for paint handling and finish, not for composition. Fully covered opaque paint to every edge. Clean luminous colour masses, decisively separated values, no muddy grey-browns. Long confident loaded brushwork following the form. Exquisitely resolved focal drawing in the eyes, fingers, joints, garment construction and materials; economical yet definite edges even in the distance. No blur. Clear maskable silhouettes against continuous masses of atmosphere: sky, water, mist, smoke, fire and grass painted as whole unbroken masses.

[SCENE3]
Only the left 58% of the picture holds the story, the people, the key objects and the bright light. The right 42% is genuinely quiet: low-contrast, cool, dark continuous planes of sky, water, wall, ground or shadow, with no faces and no bright light, because an interface panel covers it. Heads and key objects do not touch the top or bottom edge. Figures can be any size the story needs.

[AVOID3]
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[THIS IMAGE]
Grey dusk. The heavy flat ferry barge is moored at a plank jetty at left. On its deck, seen from a distance, a heavyset man in a tar-blackened coat lies still on his back, face not visible; the iron sledgehammer lies apart from him on the planks. A dark stain on the wet wood, not graphic. No other people. A cold grey band of light on the water beside the barge; the river is one continuous mass. The right 40% is dark open water and fog, low detail.
```

### 4.3 图标

#### 4.3.1 `icon_coin`（P1，重画）

- 内容：一枚无孔无字的锤打铜片。
- 原图 1:1，1024×1024，不裁，交付 128×128，透明。
- 风格参考：v4-scene/scene_ferry_2、scene_inn（画法和完成度）。

```
[STYLE_SCENE]
Single finished full-bleed landscape 16:9 at the highest resolution available. A masterful figurative oil painting by the same painter as the approved portraits. If reference images are attached: the approved portraits are colour and light references, match the painter's expressive anatomy, golden yellow against flushed reds, violet halftones and deep petrol teal; the approved finished scene is the reference for paint handling and finish, not for composition. Fully covered opaque paint to every edge. Clean luminous colour masses, decisively separated values, no muddy grey-browns. Long confident loaded brushwork following the form. Exquisitely resolved focal drawing in the eyes, fingers, joints, garment construction and materials; economical yet definite edges even in the distance. No blur. Clear maskable silhouettes against continuous masses of atmosphere: sky, water, mist, smoke, fire and grass painted as whole unbroken masses.

[ICON3]
A single object, centred, filling about 70% of a square canvas, seen slightly from above, painted by the same painter as the approved scenes: opaque oil, long confident strokes, clean luminous colour, precisely resolved form and material, definite edges. One key light from the upper left. Transparent background if possible, otherwise a flat plain #808080 grey background. Nothing else in the image.

[AVOID3]
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[THIS IMAGE]
One crude hand-hammered copper coin: a roughly round, slightly uneven flat disc with an irregular edge, NO hole of any kind in it, its face completely smooth and blank, dull brown copper with green patina in the low spots and one warm ochre highlight on the raised rim.
```

#### 4.3.2 `icon_knot`（P1，重画）

- 内容：绳结账：一段打满结的黑粗绳。
- 原图 1:1，1024×1024，不裁，交付 128×128，透明。
- 风格参考：v4-scene/scene_ferry_2、scene_inn（画法和完成度）。

```
[STYLE_SCENE]
Single finished full-bleed landscape 16:9 at the highest resolution available. A masterful figurative oil painting by the same painter as the approved portraits. If reference images are attached: the approved portraits are colour and light references, match the painter's expressive anatomy, golden yellow against flushed reds, violet halftones and deep petrol teal; the approved finished scene is the reference for paint handling and finish, not for composition. Fully covered opaque paint to every edge. Clean luminous colour masses, decisively separated values, no muddy grey-browns. Long confident loaded brushwork following the form. Exquisitely resolved focal drawing in the eyes, fingers, joints, garment construction and materials; economical yet definite edges even in the distance. No blur. Clear maskable silhouettes against continuous masses of atmosphere: sky, water, mist, smoke, fire and grass painted as whole unbroken masses.

[ICON3]
A single object, centred, filling about 70% of a square canvas, seen slightly from above, painted by the same painter as the approved scenes: opaque oil, long confident strokes, clean luminous colour, precisely resolved form and material, definite edges. One key light from the upper left. Transparent background if possible, otherwise a flat plain #808080 grey background. Nothing else in the image.

[AVOID3]
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[THIS IMAGE]
A short length of thick black cord tied with a row of five knots of different sizes, loosely curled in an S shape, the frayed ends showing, a cold grey-green highlight along its top.
```

#### 4.3.3 `icon_weight`（P1，重画）

- 内容：秤砣：铁铸钟形秤锤，顶上一个环，底沿磕掉一角，正面朝向观者。
- 原图 1:1，1024×1024，不裁，交付 128×128，透明。
- 风格参考：v4-scene/scene_ferry_2、scene_inn（画法和完成度）。

```
[STYLE_SCENE]
Single finished full-bleed landscape 16:9 at the highest resolution available. A masterful figurative oil painting by the same painter as the approved portraits. If reference images are attached: the approved portraits are colour and light references, match the painter's expressive anatomy, golden yellow against flushed reds, violet halftones and deep petrol teal; the approved finished scene is the reference for paint handling and finish, not for composition. Fully covered opaque paint to every edge. Clean luminous colour masses, decisively separated values, no muddy grey-browns. Long confident loaded brushwork following the form. Exquisitely resolved focal drawing in the eyes, fingers, joints, garment construction and materials; economical yet definite edges even in the distance. No blur. Clear maskable silhouettes against continuous masses of atmosphere: sky, water, mist, smoke, fire and grass painted as whole unbroken masses.

[ICON3]
A single object, centred, filling about 70% of a square canvas, seen slightly from above, painted by the same painter as the approved scenes: opaque oil, long confident strokes, clean luminous colour, precisely resolved form and material, definite edges. One key light from the upper left. Transparent background if possible, otherwise a flat plain #808080 grey background. Nothing else in the image.

[AVOID3]
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[THIS IMAGE]
One old cast-iron steelyard counterweight: a heavy pear-shaped or bell-shaped weight with a small iron ring on top, one corner of its base clearly chipped off and facing the viewer, its surface completely blank with no marks, dark rusty iron with one warm ochre highlight.
```

#### 4.3.4 `icon_pact`（P1，重画）

- 内容：约定：火光里两只握着的手。
- 原图 1:1，1024×1024，不裁，交付 128×128，透明。
- 风格参考：v4-scene/scene_ferry_2、scene_inn（画法和完成度）。

```
[STYLE_SCENE]
Single finished full-bleed landscape 16:9 at the highest resolution available. A masterful figurative oil painting by the same painter as the approved portraits. If reference images are attached: the approved portraits are colour and light references, match the painter's expressive anatomy, golden yellow against flushed reds, violet halftones and deep petrol teal; the approved finished scene is the reference for paint handling and finish, not for composition. Fully covered opaque paint to every edge. Clean luminous colour masses, decisively separated values, no muddy grey-browns. Long confident loaded brushwork following the form. Exquisitely resolved focal drawing in the eyes, fingers, joints, garment construction and materials; economical yet definite edges even in the distance. No blur. Clear maskable silhouettes against continuous masses of atmosphere: sky, water, mist, smoke, fire and grass painted as whole unbroken masses.

[ICON3]
A single object, centred, filling about 70% of a square canvas, seen slightly from above, painted by the same painter as the approved scenes: opaque oil, long confident strokes, clean luminous colour, precisely resolved form and material, definite edges. One key light from the upper left. Transparent background if possible, otherwise a flat plain #808080 grey background. Nothing else in the image.

[AVOID3]
Avoid: photographic realism, individual hair strands, skin pores, fabric weave texture; exposed canvas or bare ground patches, drips, runs, splatter, stipple, grain, specks, scribbles, random flecks, all-over broken strokes, sketchiness, muddy grey-brown; heroic comic-book styling; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[THIS IMAGE]
Two rough, weathered hands clasped firmly in a handshake, seen close, lit from below by muted ochre-orange firelight, the wrists disappearing into shadow and plain wool sleeves. No rings, no bracelets, no bindings.
```
