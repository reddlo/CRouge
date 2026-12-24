# 重画提示词（第二版）

> 2026-12-24 起的重画以这份为准；旧的 [prompts.md](prompts.md) 只留作对照。规范见 [style-guide.md](style-guide.md) 第 2、4.3、5、6.4、9 节。
> 本文件由 `py -3 tools/art/build_prompts.py` 从 `docs/art/prompts/parts.json`（共用段、锚点）和 `docs/art/prompts/images.json`（每张图的内容）生成，**不要手改**；要改共用段或锚点，改 parts.json 后重跑，所有提示词一起更新。
> 共 57 张：定样 6 张（第 3 节）先画；定样通过后画第 5 节批量（立绘 33、场景和标题 15、图标 3）。

## 0. 用法

1. **先画定样。** 第 3 节 6 条，每条都是完整提示词，整段复制即可；方括号小标题如 [STYLE2] 只是标记，可以留着也可以删。每条出 2–4 张候选，挑一张。6 张交我并排验收（第 4 节），通过前不出别的图。
2. **定样通过后，全部图都以通过的定样作风格参考图**：立绘参考瓦妮两张和疤脸，场景参考 ferry 和 inn，图标参考 coin。工具支持参考图就附上；不支持就只用文字，验收照样按第 5 节查。
3. **每个人先定「平常」**（疤脸先定 `press`，老秤先定 `dying`），通过后，其余状态都以这张平常图作人物参考图生成，保证脸一样。
4. 每条提示词由固定段拼成：画法段 STYLE2 + 反面段 AVOID2 + 无字段 NOTEXT + 构图段（立绘或场景）+ 该人物锚点（原样，一字不改）+ 这一张自己的内容。
5. 提示词用英文写，说明用中文；不写任何游戏名、在世画家名。
6. 出来的图里有像字的东西、方孔钱、东亚束发、交领宽袖，就重出，不要修图补救。

## 1. 共用段

### 1.1 画法段 STYLE2（所有图共用）

```
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.
```

### 1.2 反面段 AVOID2（所有图共用）

```
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.
```

### 1.3 无字段 NOTEXT（所有图共用）

```
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.
```

### 1.4 立绘构图段 PORTRAIT2

```
Vertical half-length portrait from the waist up, showing the hands and the objects the person carries. Top of the head about 6% below the top edge; the face, from hairline to chin, takes about a quarter of the image height, so it stays readable when the picture is shown very small. One key light from the side the face is turned to; the other side sinks into an opaque, mottled, dark painted background with no environment. Restrained expression carried by posture, gaze, shoulders and hands: no laughing, no crying, no shouting, no posing for the viewer.
```

### 1.5 场景构图段 SCENE2

```
Wide landscape composition, eye-level view, as if standing at the roadside. Keep every figure, every face, the brightest light and every key object inside the left 55% of the image. The right 40% of the image is a quiet, darker, low-detail area of sky, water, ground, wall or shadow, with no faces and no bright light, because an interface panel will cover it. Leave about 8% calm margin at the top and the bottom. Large areas of water, cloud, fire, mist and grass are painted as whole, continuous masses, not broken into small pieces. Figures are small, under 40% of the image height, readable by body shape, clothing colour and the objects they carry.
```

### 1.6 图标构图段 ICON2

```
A single object, centred, filling about 70% of a square canvas, seen slightly from above, painted with the same broad loose impasto strokes as a full painting (strokes large relative to the object, not finely rendered). One key light from the upper left. Transparent background if possible, otherwise a flat plain #808080 grey background. Nothing else in the image.
```

## 2. 人物锚点

> 9 张旧头像全部重画，旧脸不沿用。下列英文段是锚点，每条提示词原样带上；中文是给验收看的摘要。

### 2.1 你 `you`（主色灰蓝 `#ACADC1`）

摘要：四十出头的男人，中等个子，长而窄的风霜脸，颧骨下陷，眼皮重，浅灰蓝眼睛；灰褐短发乱而不长、两鬓发白，修短的花白胡子；褪色灰蓝羊毛兜帽围巾裹住脖子，褐色粗羊毛短外衣，斜挎一卷用皮带捆的铺盖包袱。

```
YOU: a man in his early forties, medium height and lean, with a long narrow weathered face, hollow cheeks, heavy eyelids over pale grey-blue eyes, short untidy ash-brown hair greying at the temples, and a short grey-flecked beard; he wears a faded grey-blue wool hood-and-cowl wrapped around his neck and shoulders, a brown coarse wool tunic belted with plain leather, and a rolled bedroll bundle tied with leather straps slung across his back, its strap crossing his chest.
```

### 2.2 瓦妮 `vani`（主色锈红 `#C77E5B`）

摘要：三十出头的女人，全队最高最壮，宽肩，方下巴，宽颧骨，风吹皴红的皮肤带雀斑，鼻梁断过，左眉一道细旧疤；暗麦色短发剪得参差；锈红垫衣（厚缝棉的军外衣，前襟系带）外套磨旧的皮背心；左腰一把直背单刃长刀（皮鞘），腰带上一只分两格的皮钱袋。

```
VANI: a big broad-shouldered woman in her early thirties, the tallest and heaviest of the group, with a square jaw, wide cheekbones, wind-chapped ruddy skin with freckles, a nose once broken, a thin old scar cutting through her left eyebrow, and short, roughly cropped dark-blond hair; she wears a rust-red quilted padded soldier's coat laced at the front, under a scuffed dark leather jerkin, a heavy straight-backed single-edged long knife in a plain leather scabbard on her left hip, and a leather purse divided into two separate pouches on her belt.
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

摘要：三十五岁上下，粗壮，脖子粗，宽而平的脸，深色短平头，风吹得发红的皮肤，小而淡的眼睛总像在数人；一道长长的白疤从右太阳穴斜过右脸颊到下颌；胡茬；焦油染黑的帆布油衣，里面无袖皮背心，粗壮的光小臂，一把大铁锤。是撑渡船的，不是海盗。

```
SCAR: a heavyset ferryman in his mid-thirties, with a thick neck, a broad flat face, close-cropped dark hair, wind-reddened skin, stubble, and small pale watchful eyes that seem to be counting the people in front of him; a long pale scar runs from his right temple diagonally across his right cheek to the jaw; he wears a tar-blackened canvas oilcloth coat over a sleeveless leather vest, his thick forearms bare, and carries a heavy iron sledgehammer.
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
| 你 | `normal` | 三分之二朝右，眼从眉下往上看，头略低略歪，一手攥包袱带 | P0 |
| 你 | `wary` | 正面，身子后撤半步，下巴收紧，眼睛眯着斜看左边 | P0 |
| 你 | `guilty` | 朝左低头，视线落在地上，一手摸后颈 | P0 |
| 你 | `hard` | 正面挺直，直视观者，双手松开垂在身侧 | P0 |
| 你 | `hurt` | 三分之二朝右，弓着身，一手按着缠了布的肋下，布上一小块暗红 | P0 |
| 你 | `down` | 侧躺或靠坐在地上，头歪向一侧，眼半闭，包袱滑落在身边 | P0 |
| 瓦妮 | `normal` | 正面，双臂抱胸，一手搭刀柄，平视 | P0 |
| 瓦妮 | `wary` | 三分之二朝右，侧过肩把刀挪到靠观者的一边，回头盯着观者 | P0 |
| 瓦妮 | `shaken` | 朝左低头，坐着，手肘撑膝，手里攥着钱袋 | P0 |
| 瓦妮 | `hard` | 前倾逼近，正面，一手指着观者，下巴压低 | P0 |
| 瓦妮 | `hurt` | 正面但重心偏，一侧肩膀和上臂缠着渗暗红的布条，咬着牙，一手扶着刀 | P0 |
| 瓦妮 | `down` | 单膝跪地，头垂下，一手撑地，刀落在一边 | P0 |
| 修士 | `normal` | 正侧面朝左，低头看手里的绳结，两手在胸前 | P0 |
| 修士 | `wary` | 三分之二朝右，抬头，眼从上方看观者，手停在绳结上 | P0 |
| 修士 | `shaken` | 正面，闭眼仰起一点，一手抓着胸口的袍子 | P0 |
| 修士 | `hard` | 正面直立，下巴平，双手垂下，绳结那只手握成拳 | P0 |
| 修士 | `hurt` | 朝左，坐着，自己往小臂上缠布，额角一道擦伤 | P0 |
| 修士 | `down` | 向后靠倒，头偏向右，眼半闭，绳结散在膝上 | P0 |
| 小柯 | `normal` | 身体朝右背过去，回头看观者，一手藏袖里按胸口 | P0 |
| 小柯 | `wary` | 正面，往后缩，两手都缩进袖子交叉在胸前，眼往上翻看观者 | P0 |
| 小柯 | `shaken` | 朝左低头，坐着抱膝，下巴抵在膝上，眼往旁边瞟 | P0 |
| 小柯 | `hard` | 三分之二朝右，往前探，下巴抬起，一手握着小铁锥垂在身侧 | P0 |
| 小柯 | `hurt` | 正面，一只小臂缠着干净布条，脸颊擦伤，嘴抿着，装作没事 | P0 |
| 小柯 | `down` | 侧躺蜷着，头枕在自己手臂上，眼闭，身上盖着一件旧外衣（只露头和肩）；不画血 | P0 |
| 疤脸 | `press` | 正面，略仰视，下巴抬，锤柄扛在肩上，眼往下看人 | P0 |
| 疤脸 | `struck` | 三分之二朝左，锤子停在半空，头微侧像在听，眼睛失了焦 | P0 |
| 疤脸 | `stopped` | 朝右低头，锤头杵在地上，两手压在锤柄上 | P0 |
| 疤脸 | `held` | 被压低的角度，侧脸贴近地面方向，一侧肩被一只别人的手按着（只画手），额上一道血痕 | P0 |
| 老板娘 | `normal` | 三分之二朝左，前倾，斜眼看观者，在围裙上擦手 | P1 |
| 老板娘 | `rueful` | 正面，往下看，一手按在墙上（空白欠条的位置，画面外） | P1 |
| 老秤 | `dying` | 躺着，头在枕上，眼闭，一只枯手搭在被沿 | P1 |
| 老秤 | `teaching` | 侧头朝右，眼睁开一线，嘴微张，一只手抬起一点像要抓人衣袖 | P1 |
| 阿满 | `normal` | 正面，笔直，直视，双手交叠 | P1 |
| 阿满 | `sorrow` | 三分之二朝左，往远处看，双手垂下 | P1 |
| 麻七 | `normal` | 三分之二朝右，歪头斜眼，短棍敲手心，似笑非笑 | P1 |
| 麻七 | `caught` | 正面，笑停住，眉头一挑，短棍停在半空 | P1 |

## 3. 定样（6 张，先画这 6 张）

### 3.1 `portrait_vani_normal`（P0）

- 内容：正面，双臂抱胸，一手搭刀柄，平视
- 原图 1024×1536，保留上部 1024×1280，交付 768×960，不透明。
- 风格参考：通过的定样立绘。这是该人物的基准图，先画这张。

```
[STYLE2]
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.

[AVOID2]
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT2]
Vertical half-length portrait from the waist up, showing the hands and the objects the person carries. Top of the head about 6% below the top edge; the face, from hairline to chin, takes about a quarter of the image height, so it stays readable when the picture is shown very small. One key light from the side the face is turned to; the other side sinks into an opaque, mottled, dark painted background with no environment. Restrained expression carried by posture, gaze, shoulders and hands: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
VANI: a big broad-shouldered woman in her early thirties, the tallest and heaviest of the group, with a square jaw, wide cheekbones, wind-chapped ruddy skin with freckles, a nose once broken, a thin old scar cutting through her left eyebrow, and short, roughly cropped dark-blond hair; she wears a rust-red quilted padded soldier's coat laced at the front, under a scuffed dark leather jerkin, a heavy straight-backed single-edged long knife in a plain leather scabbard on her left hip, and a leather purse divided into two separate pouches on her belt.

[THIS IMAGE]
State: normal. She faces the viewer squarely, shoulders level, chin level, looking straight ahead with a steady, appraising gaze, as if pricing what she sees. Her arms are folded across her chest; her right hand rests on the grip of the long knife at her left hip. The two-pouch purse is visible on her belt. Light from the left. Light colour: warm firelight. Background: dark rust brown mottled with green-black.
```

### 3.2 `portrait_vani_hurt`（P0）

- 内容：正面但重心偏，一侧肩膀和上臂缠着渗暗红的布条，咬着牙，一手扶着刀
- 原图 1024×1536，保留上部 1024×1280，交付 768×960，不透明。
- 风格参考：通过的定样立绘。人物参考：portrait_vani_normal（同一张脸、发型、疤、衣物）。

```
[STYLE2]
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.

[AVOID2]
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT2]
Vertical half-length portrait from the waist up, showing the hands and the objects the person carries. Top of the head about 6% below the top edge; the face, from hairline to chin, takes about a quarter of the image height, so it stays readable when the picture is shown very small. One key light from the side the face is turned to; the other side sinks into an opaque, mottled, dark painted background with no environment. Restrained expression carried by posture, gaze, shoulders and hands: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
VANI: a big broad-shouldered woman in her early thirties, the tallest and heaviest of the group, with a square jaw, wide cheekbones, wind-chapped ruddy skin with freckles, a nose once broken, a thin old scar cutting through her left eyebrow, and short, roughly cropped dark-blond hair; she wears a rust-red quilted padded soldier's coat laced at the front, under a scuffed dark leather jerkin, a heavy straight-backed single-edged long knife in a plain leather scabbard on her left hip, and a leather purse divided into two separate pouches on her belt.

[THIS IMAGE]
Same person as the reference image: same face, same hair, same marks, same clothes. State: hurt, but still standing. Her weight has shifted onto one leg so her shoulders tilt; she faces the viewer but her head is turned a little to her right and slightly lowered, jaw clenched. Her left shoulder and upper arm are bound with a strip of grey linen soaked through with a dark dull red patch the size of a palm; a little dried blood on the binding, nothing more. Her right hand grips the knife grip at her hip for balance; her left arm hangs close to her body. A smear of dirt and a small cut on her cheekbone. Restrained, not gory. Light from the right. Light colour: warm firelight. Background: dark rust brown mottled with green-black.
```

### 3.3 `portrait_scar_press`（P0）

- 内容：正面，略仰视，下巴抬，锤柄扛在肩上，眼往下看人
- 原图 1024×1536，保留上部 1024×1280，交付 768×960，不透明。
- 风格参考：通过的定样立绘。这是该人物的基准图，先画这张。

```
[STYLE2]
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.

[AVOID2]
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT2]
Vertical half-length portrait from the waist up, showing the hands and the objects the person carries. Top of the head about 6% below the top edge; the face, from hairline to chin, takes about a quarter of the image height, so it stays readable when the picture is shown very small. One key light from the side the face is turned to; the other side sinks into an opaque, mottled, dark painted background with no environment. Restrained expression carried by posture, gaze, shoulders and hands: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
SCAR: a heavyset ferryman in his mid-thirties, with a thick neck, a broad flat face, close-cropped dark hair, wind-reddened skin, stubble, and small pale watchful eyes that seem to be counting the people in front of him; a long pale scar runs from his right temple diagonally across his right cheek to the jaw; he wears a tar-blackened canvas oilcloth coat over a sleeveless leather vest, his thick forearms bare, and carries a heavy iron sledgehammer.

[THIS IMAGE]
State: pressing. Seen from slightly below, as if the viewer stands lower than him on the riverbank. He faces the viewer, chin raised, looking down along his nose. The sledgehammer handle rests on his right shoulder, his right hand around it near the head; his left hand hangs loose with the fingers slightly curled. His body fills the frame and feels heavy and close. The scar catches the light. Light from the left. Light colour: cold grey-cyan light off water. Background: dark tar-black green mottled with brown.
```

### 3.4 `scene_inn`（P0）

- 内容：驿站：木桁架墙上钉满空白欠条，老板娘按钉子。
- 原图 1536×1024，居中裁切。裁成 1536×864，交付 1920×1080，不透明。
- 定样，无参考图。

```
[STYLE2]
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.

[AVOID2]
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[SCENE2]
Wide landscape composition, eye-level view, as if standing at the roadside. Keep every figure, every face, the brightest light and every key object inside the left 55% of the image. The right 40% of the image is a quiet, darker, low-detail area of sky, water, ground, wall or shadow, with no faces and no bright light, because an interface panel will cover it. Leave about 8% calm margin at the top and the bottom. Large areas of water, cloud, fire, mist and grass are painted as whole, continuous masses, not broken into small pieces. Figures are small, under 40% of the image height, readable by body shape, clothing colour and the objects they carry.

[THIS IMAGE]
Interior of a poor northern roadside inn on a grey wet morning. A low room with a timber-framed wall: dark oak posts and beams with panels of pale clay daub between them. On that wall, left of centre, dozens of small blank scraps of paper and parchment are nailed up in uneven rows, curling and yellowed, every one completely blank. In front of the wall stands the innkeeper, pressing a nail into one blank scrap with her thumb: INNKEEPER: a stout woman in her late forties, with a round flushed face, small shrewd eyes and greying brown hair tucked under a linen kerchief, sleeves rolled up, a stained linen apron over a brown wool dress.. On a heavy plank table at left-centre burns a small clay oil lamp, the one warm accent in the room, muted ochre-orange. Through an open plank door at the far left, a wooden signboard hangs from an iron bracket outside, painted only with a simple picture of a pillow; beyond it a muddy lane in the rain and a turf-roofed cottage. Cold grey daylight from the door, dirty green-brown shadows in the corners, a low beam across the top. The right 40% is a dim plank wall, a bench and an earthen floor in shadow, low detail.
```

### 3.5 `scene_ferry`（P0）

- 内容：渡口：疤脸站在渡船上，低日逆光。
- 原图 1536×1024，居中裁切。裁成 1536×864，交付 1920×1080，不透明。
- 定样，无参考图。

```
[STYLE2]
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.

[AVOID2]
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[SCENE2]
Wide landscape composition, eye-level view, as if standing at the roadside. Keep every figure, every face, the brightest light and every key object inside the left 55% of the image. The right 40% of the image is a quiet, darker, low-detail area of sky, water, ground, wall or shadow, with no faces and no bright light, because an interface panel will cover it. Leave about 8% calm margin at the top and the bottom. Large areas of water, cloud, fire, mist and grass are painted as whole, continuous masses, not broken into small pieces. Figures are small, under 40% of the image height, readable by body shape, clothing colour and the objects they carry.

[THIS IMAGE]
Dusk at a wide, slow northern river under a low grey sky. On the left, a rough jetty of grey weathered planks and thick posts, and one heavy flat-bottomed wooden ferry barge moored by thick tarred ropes. Standing on the barge, facing the viewer, the sledgehammer hanging from one hand: SCAR: a heavyset ferryman in his mid-thirties, with a thick neck, a broad flat face, close-cropped dark hair, wind-reddened skin, stubble, and small pale watchful eyes that seem to be counting the people in front of him; a long pale scar runs from his right temple diagonally across his right cheek to the jaw; he wears a tar-blackened canvas oilcloth coat over a sleeveless leather vest, his thick forearms bare, and carries a heavy iron sledgehammer.. Two heavy boatmen in dark oilcloth with long boat hooks stand behind him. The low sun sits behind thick cloud near the horizon at the left: a dull, muted ochre-orange glow, not a vivid sunset, reflected as one broad continuous band on the water; the rest of the water is grey-green and slate, painted in long, uneven, continuous strokes. On the far bank, faint small silhouettes of people waiting, and low turf-roofed huts. Mist lies over the water as one soft continuous mass. The right 40% is open dark water and the far bank in shadow, low detail.
```

### 3.6 `icon_coin`（P1）

- 内容：定样。一枚无孔无字的锤打铜片。
- 原图 1024×1024，不裁，交付 128×128，透明。
- 定样，无参考图。

```
[STYLE2]
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.

[AVOID2]
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[ICON2]
A single object, centred, filling about 70% of a square canvas, seen slightly from above, painted with the same broad loose impasto strokes as a full painting (strokes large relative to the object, not finely rendered). One key light from the upper left. Transparent background if possible, otherwise a flat plain #808080 grey background. Nothing else in the image.

[THIS IMAGE]
One crude hand-hammered copper coin: a roughly round, slightly uneven flat disc with an irregular edge, NO hole of any kind in it, its face completely smooth and blank, dull brown copper with green patina in the low spots and one warm ochre highlight on the raised rim. Painted in a few broad strokes.
```

## 4. 定样验收（6 张并排，全部满足才开批量）

1. 6 张放在一起像同一个画家同一时期画的：笔触尺度（按各自短边算）、明度范围、饱和上限一致；没有一张更细、更艳或更像滤镜（style-guide 第 5 节逐条）。
2. ferry 的晚霞是暗而克制的赭橙，不比 inn 的灯更艳；水面是连续的大笔，不是成排锯齿。
3. 瓦妮两张是同一个人：脸型、断鼻、左眉疤、短发、锈红垫衣、两格钱袋都对得上；带伤那张姿态确实变了（重心、头、手），缩到 108×135 一眼看出带伤。
4. 疤脸压人：仰视、锤扛肩、疤在右脸；不像海盗、不像武侠人物。
5. 没有任何中式元素（style-guide 第 2 节清单），没有字；铜子没有孔。
6. 人物脸不是动漫脸，手指数正确。
7. inn 的墙是木桁架加抹泥，招牌只画枕头，门外是北方的泥路和草顶屋。

通过后我会写明「以哪几张为风格参考」，再交批量提示词和对照表。

## 5. 批量（定样通过后再画）

### 5.1 立绘

#### 5.1.1 `portrait_you_normal`（P0）

- 内容：三分之二朝右，眼从眉下往上看，头略低略歪，一手攥包袱带
- 原图 1024×1536，保留上部 1024×1280，交付 768×960，不透明。
- 风格参考：通过的定样立绘。这是该人物的基准图，先画这张。

```
[STYLE2]
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.

[AVOID2]
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT2]
Vertical half-length portrait from the waist up, showing the hands and the objects the person carries. Top of the head about 6% below the top edge; the face, from hairline to chin, takes about a quarter of the image height, so it stays readable when the picture is shown very small. One key light from the side the face is turned to; the other side sinks into an opaque, mottled, dark painted background with no environment. Restrained expression carried by posture, gaze, shoulders and hands: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
YOU: a man in his early forties, medium height and lean, with a long narrow weathered face, hollow cheeks, heavy eyelids over pale grey-blue eyes, short untidy ash-brown hair greying at the temples, and a short grey-flecked beard; he wears a faded grey-blue wool hood-and-cowl wrapped around his neck and shoulders, a brown coarse wool tunic belted with plain leather, and a rolled bedroll bundle tied with leather straps slung across his back, its strap crossing his chest.

[THIS IMAGE]
State: normal, listening. His body is turned three-quarters toward the right of the frame; his head is slightly lowered and tilted, and he looks up at the viewer from under his brows, wary but quiet. One hand grips the strap of the bedroll across his chest. Light from the right. Light colour: cold grey-blue light. Background: dark slate blue-grey mottled with green and violet.
```

#### 5.1.2 `portrait_you_wary`（P0）

- 内容：正面，身子后撤半步，下巴收紧，眼睛眯着斜看左边
- 原图 1024×1536，保留上部 1024×1280，交付 768×960，不透明。
- 风格参考：通过的定样立绘。人物参考：portrait_you_normal（同一张脸、发型、疤、衣物）。

```
[STYLE2]
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.

[AVOID2]
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT2]
Vertical half-length portrait from the waist up, showing the hands and the objects the person carries. Top of the head about 6% below the top edge; the face, from hairline to chin, takes about a quarter of the image height, so it stays readable when the picture is shown very small. One key light from the side the face is turned to; the other side sinks into an opaque, mottled, dark painted background with no environment. Restrained expression carried by posture, gaze, shoulders and hands: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
YOU: a man in his early forties, medium height and lean, with a long narrow weathered face, hollow cheeks, heavy eyelids over pale grey-blue eyes, short untidy ash-brown hair greying at the temples, and a short grey-flecked beard; he wears a faded grey-blue wool hood-and-cowl wrapped around his neck and shoulders, a brown coarse wool tunic belted with plain leather, and a rolled bedroll bundle tied with leather straps slung across his back, its strap crossing his chest.

[THIS IMAGE]
Same person as the reference image: same face, same hair, same marks, same clothes. State: wary. He faces the viewer but his weight has drawn back half a step, chin tucked in, eyes narrowed and sliding sideways toward the left of the frame, as if checking who else is listening. Both hands are low and still. Light from the left. Light colour: cold grey-blue light. Background: dark slate blue-grey mottled with green and violet.
```

#### 5.1.3 `portrait_you_guilty`（P0）

- 内容：朝左低头，视线落在地上，一手摸后颈
- 原图 1024×1536，保留上部 1024×1280，交付 768×960，不透明。
- 风格参考：通过的定样立绘。人物参考：portrait_you_normal（同一张脸、发型、疤、衣物）。

```
[STYLE2]
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.

[AVOID2]
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT2]
Vertical half-length portrait from the waist up, showing the hands and the objects the person carries. Top of the head about 6% below the top edge; the face, from hairline to chin, takes about a quarter of the image height, so it stays readable when the picture is shown very small. One key light from the side the face is turned to; the other side sinks into an opaque, mottled, dark painted background with no environment. Restrained expression carried by posture, gaze, shoulders and hands: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
YOU: a man in his early forties, medium height and lean, with a long narrow weathered face, hollow cheeks, heavy eyelids over pale grey-blue eyes, short untidy ash-brown hair greying at the temples, and a short grey-flecked beard; he wears a faded grey-blue wool hood-and-cowl wrapped around his neck and shoulders, a brown coarse wool tunic belted with plain leather, and a rolled bedroll bundle tied with leather straps slung across his back, its strap crossing his chest.

[THIS IMAGE]
Same person as the reference image: same face, same hair, same marks, same clothes. State: guilty, caught in an old lie. His body is turned toward the left of the frame, head bowed, gaze dropped to the ground; one hand rubs the back of his neck under the hood. Shoulders slightly hunched. Light from the left, falling on the top of his head and his hand, his eyes in shadow. Light colour: cold grey-blue light. Background: dark slate blue-grey mottled with green and violet.
```

#### 5.1.4 `portrait_you_hard`（P0）

- 内容：正面挺直，直视观者，双手松开垂在身侧
- 原图 1024×1536，保留上部 1024×1280，交付 768×960，不透明。
- 风格参考：通过的定样立绘。人物参考：portrait_you_normal（同一张脸、发型、疤、衣物）。

```
[STYLE2]
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.

[AVOID2]
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT2]
Vertical half-length portrait from the waist up, showing the hands and the objects the person carries. Top of the head about 6% below the top edge; the face, from hairline to chin, takes about a quarter of the image height, so it stays readable when the picture is shown very small. One key light from the side the face is turned to; the other side sinks into an opaque, mottled, dark painted background with no environment. Restrained expression carried by posture, gaze, shoulders and hands: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
YOU: a man in his early forties, medium height and lean, with a long narrow weathered face, hollow cheeks, heavy eyelids over pale grey-blue eyes, short untidy ash-brown hair greying at the temples, and a short grey-flecked beard; he wears a faded grey-blue wool hood-and-cowl wrapped around his neck and shoulders, a brown coarse wool tunic belted with plain leather, and a rolled bedroll bundle tied with leather straps slung across his back, its strap crossing his chest.

[THIS IMAGE]
Same person as the reference image: same face, same hair, same marks, same clothes. State: firm, owning his word. He stands square to the viewer, back straight, chin level, looking straight at the viewer; both hands hang open at his sides. The hood is pushed back from his face. Light from the front left. Light colour: cold grey-blue light. Background: dark slate blue-grey mottled with green and violet.
```

#### 5.1.5 `portrait_you_hurt`（P0）

- 内容：三分之二朝右，弓着身，一手按着缠了布的肋下，布上一小块暗红
- 原图 1024×1536，保留上部 1024×1280，交付 768×960，不透明。
- 风格参考：通过的定样立绘。人物参考：portrait_you_normal（同一张脸、发型、疤、衣物）。

```
[STYLE2]
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.

[AVOID2]
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT2]
Vertical half-length portrait from the waist up, showing the hands and the objects the person carries. Top of the head about 6% below the top edge; the face, from hairline to chin, takes about a quarter of the image height, so it stays readable when the picture is shown very small. One key light from the side the face is turned to; the other side sinks into an opaque, mottled, dark painted background with no environment. Restrained expression carried by posture, gaze, shoulders and hands: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
YOU: a man in his early forties, medium height and lean, with a long narrow weathered face, hollow cheeks, heavy eyelids over pale grey-blue eyes, short untidy ash-brown hair greying at the temples, and a short grey-flecked beard; he wears a faded grey-blue wool hood-and-cowl wrapped around his neck and shoulders, a brown coarse wool tunic belted with plain leather, and a rolled bedroll bundle tied with leather straps slung across his back, its strap crossing his chest.

[THIS IMAGE]
Same person as the reference image: same face, same hair, same marks, same clothes. State: hurt. Body three-quarters toward the right, bent forward a little around his side; one hand presses on a grey linen binding wrapped around his ribs, with one dull dark-red patch the size of a palm on it. Face drawn and pale, lips pressed together, a scrape on his temple. Restrained, not gory. Light from the right. Light colour: cold grey-blue light. Background: dark slate blue-grey mottled with green and violet.
```

#### 5.1.6 `portrait_you_down`（P0）

- 内容：侧躺或靠坐在地上，头歪向一侧，眼半闭，包袱滑落在身边
- 原图 1024×1536，保留上部 1024×1280，交付 768×960，不透明。
- 风格参考：通过的定样立绘。人物参考：portrait_you_normal（同一张脸、发型、疤、衣物）。

```
[STYLE2]
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.

[AVOID2]
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT2]
Vertical half-length portrait from the waist up, showing the hands and the objects the person carries. Top of the head about 6% below the top edge; the face, from hairline to chin, takes about a quarter of the image height, so it stays readable when the picture is shown very small. One key light from the side the face is turned to; the other side sinks into an opaque, mottled, dark painted background with no environment. Restrained expression carried by posture, gaze, shoulders and hands: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
YOU: a man in his early forties, medium height and lean, with a long narrow weathered face, hollow cheeks, heavy eyelids over pale grey-blue eyes, short untidy ash-brown hair greying at the temples, and a short grey-flecked beard; he wears a faded grey-blue wool hood-and-cowl wrapped around his neck and shoulders, a brown coarse wool tunic belted with plain leather, and a rolled bedroll bundle tied with leather straps slung across his back, its strap crossing his chest.

[THIS IMAGE]
Same person as the reference image: same face, same hair, same marks, same clothes. State: down, barely conscious. He sits slumped against something low, sliding toward the ground, head fallen to one side, eyes half closed; the bedroll has slipped off his shoulder and lies beside him; one arm lies limp in his lap. Grey linen binding on his side with a dull dark stain. Colours drained and greyer than his other pictures. Restrained, not gory. Light from above left, weak. Light colour: cold grey-blue light. Background: dark slate blue-grey mottled with green and violet.
```

#### 5.1.7 `portrait_vani_wary`（P0）

- 内容：三分之二朝右，侧过肩把刀挪到靠观者的一边，回头盯着观者
- 原图 1024×1536，保留上部 1024×1280，交付 768×960，不透明。
- 风格参考：通过的定样立绘。人物参考：portrait_vani_normal（同一张脸、发型、疤、衣物）。

```
[STYLE2]
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.

[AVOID2]
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT2]
Vertical half-length portrait from the waist up, showing the hands and the objects the person carries. Top of the head about 6% below the top edge; the face, from hairline to chin, takes about a quarter of the image height, so it stays readable when the picture is shown very small. One key light from the side the face is turned to; the other side sinks into an opaque, mottled, dark painted background with no environment. Restrained expression carried by posture, gaze, shoulders and hands: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
VANI: a big broad-shouldered woman in her early thirties, the tallest and heaviest of the group, with a square jaw, wide cheekbones, wind-chapped ruddy skin with freckles, a nose once broken, a thin old scar cutting through her left eyebrow, and short, roughly cropped dark-blond hair; she wears a rust-red quilted padded soldier's coat laced at the front, under a scuffed dark leather jerkin, a heavy straight-backed single-edged long knife in a plain leather scabbard on her left hip, and a leather purse divided into two separate pouches on her belt.

[THIS IMAGE]
Same person as the reference image: same face, same hair, same marks, same clothes. State: wary. Her body is turned three-quarters toward the right of the frame, one shoulder forward; she has shifted the long knife round to the side nearest the viewer and her hand is on its grip. She looks back over her shoulder at the viewer, eyes hard and narrowed, mouth shut. Light from the right. Light colour: warm firelight. Background: dark rust brown mottled with green-black.
```

#### 5.1.8 `portrait_vani_shaken`（P0）

- 内容：朝左低头，坐着，手肘撑膝，手里攥着钱袋
- 原图 1024×1536，保留上部 1024×1280，交付 768×960，不透明。
- 风格参考：通过的定样立绘。人物参考：portrait_vani_normal（同一张脸、发型、疤、衣物）。

```
[STYLE2]
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.

[AVOID2]
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT2]
Vertical half-length portrait from the waist up, showing the hands and the objects the person carries. Top of the head about 6% below the top edge; the face, from hairline to chin, takes about a quarter of the image height, so it stays readable when the picture is shown very small. One key light from the side the face is turned to; the other side sinks into an opaque, mottled, dark painted background with no environment. Restrained expression carried by posture, gaze, shoulders and hands: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
VANI: a big broad-shouldered woman in her early thirties, the tallest and heaviest of the group, with a square jaw, wide cheekbones, wind-chapped ruddy skin with freckles, a nose once broken, a thin old scar cutting through her left eyebrow, and short, roughly cropped dark-blond hair; she wears a rust-red quilted padded soldier's coat laced at the front, under a scuffed dark leather jerkin, a heavy straight-backed single-edged long knife in a plain leather scabbard on her left hip, and a leather purse divided into two separate pouches on her belt.

[THIS IMAGE]
Same person as the reference image: same face, same hair, same marks, same clothes. State: shaken, an old memory surfacing. She sits, turned toward the left of the frame, leaning forward with her elbows on her knees, head lowered; both hands hold the two-pouch purse loosely between her knees. Her face is half in shadow, the jaw no longer set. Light from the left, low. Light colour: warm firelight. Background: dark rust brown mottled with green-black.
```

#### 5.1.9 `portrait_vani_hard`（P0）

- 内容：前倾逼近，正面，一手指着观者，下巴压低
- 原图 1024×1536，保留上部 1024×1280，交付 768×960，不透明。
- 风格参考：通过的定样立绘。人物参考：portrait_vani_normal（同一张脸、发型、疤、衣物）。

```
[STYLE2]
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.

[AVOID2]
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT2]
Vertical half-length portrait from the waist up, showing the hands and the objects the person carries. Top of the head about 6% below the top edge; the face, from hairline to chin, takes about a quarter of the image height, so it stays readable when the picture is shown very small. One key light from the side the face is turned to; the other side sinks into an opaque, mottled, dark painted background with no environment. Restrained expression carried by posture, gaze, shoulders and hands: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
VANI: a big broad-shouldered woman in her early thirties, the tallest and heaviest of the group, with a square jaw, wide cheekbones, wind-chapped ruddy skin with freckles, a nose once broken, a thin old scar cutting through her left eyebrow, and short, roughly cropped dark-blond hair; she wears a rust-red quilted padded soldier's coat laced at the front, under a scuffed dark leather jerkin, a heavy straight-backed single-edged long knife in a plain leather scabbard on her left hip, and a leather purse divided into two separate pouches on her belt.

[THIS IMAGE]
Same person as the reference image: same face, same hair, same marks, same clothes. State: hard, calling in a debt. She leans toward the viewer, filling the frame, chin lowered, eyes level and cold; one hand is raised, pointing two fingers at the viewer; the other rests on the knife grip. Light from the left, hard. Light colour: warm firelight. Background: dark rust brown mottled with green-black.
```

#### 5.1.10 `portrait_vani_down`（P0）

- 内容：单膝跪地，头垂下，一手撑地，刀落在一边
- 原图 1024×1536，保留上部 1024×1280，交付 768×960，不透明。
- 风格参考：通过的定样立绘。人物参考：portrait_vani_normal（同一张脸、发型、疤、衣物）。

```
[STYLE2]
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.

[AVOID2]
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT2]
Vertical half-length portrait from the waist up, showing the hands and the objects the person carries. Top of the head about 6% below the top edge; the face, from hairline to chin, takes about a quarter of the image height, so it stays readable when the picture is shown very small. One key light from the side the face is turned to; the other side sinks into an opaque, mottled, dark painted background with no environment. Restrained expression carried by posture, gaze, shoulders and hands: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
VANI: a big broad-shouldered woman in her early thirties, the tallest and heaviest of the group, with a square jaw, wide cheekbones, wind-chapped ruddy skin with freckles, a nose once broken, a thin old scar cutting through her left eyebrow, and short, roughly cropped dark-blond hair; she wears a rust-red quilted padded soldier's coat laced at the front, under a scuffed dark leather jerkin, a heavy straight-backed single-edged long knife in a plain leather scabbard on her left hip, and a leather purse divided into two separate pouches on her belt.

[THIS IMAGE]
Same person as the reference image: same face, same hair, same marks, same clothes. State: down. She has dropped to one knee, head hanging, short hair falling forward over her face; one hand is braced flat on the ground, the other arm bound with stained grey linen hangs limp; the long knife lies on the ground beside her, out of its scabbard. Colours drained and greyer than her other pictures. Restrained, not gory. Light from above right, weak. Light colour: warm firelight. Background: dark rust brown mottled with green-black.
```

#### 5.1.11 `portrait_monk_normal`（P0）

- 内容：正侧面朝左，低头看手里的绳结，两手在胸前
- 原图 1024×1536，保留上部 1024×1280，交付 768×960，不透明。
- 风格参考：通过的定样立绘。这是该人物的基准图，先画这张。

```
[STYLE2]
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.

[AVOID2]
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT2]
Vertical half-length portrait from the waist up, showing the hands and the objects the person carries. Top of the head about 6% below the top edge; the face, from hairline to chin, takes about a quarter of the image height, so it stays readable when the picture is shown very small. One key light from the side the face is turned to; the other side sinks into an opaque, mottled, dark painted background with no environment. Restrained expression carried by posture, gaze, shoulders and hands: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
MONK: a thin, tall, slightly stooped man of about fifty, with a long gaunt face, a high hooked nose, deep-set pale grey eyes, a shaved head with grey stubble growing back, grey stubble on his jaw and hollow cheeks; he wears a coarse undyed grey-brown wool monk's habit with the hood down on his shoulders and a plain hemp rope belt, a long black cord tied with many knots of different sizes wound around his left wrist and forearm, and a cloth pouch at his belt from which a small stone mortar and wooden pestle show; his fingertips are stained green-brown by herbs.

[THIS IMAGE]
State: normal. Seen in clean profile facing the left of the frame, head bowed, he looks down at the knotted black cord held between both hands at his chest, thumb on one knot, counting. Light from the left on his profile. Light colour: pale grey-green light, cold. Background: dark teal-grey mottled with brown and violet.
```

#### 5.1.12 `portrait_monk_wary`（P0）

- 内容：三分之二朝右，抬头，眼从上方看观者，手停在绳结上
- 原图 1024×1536，保留上部 1024×1280，交付 768×960，不透明。
- 风格参考：通过的定样立绘。人物参考：portrait_monk_normal（同一张脸、发型、疤、衣物）。

```
[STYLE2]
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.

[AVOID2]
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT2]
Vertical half-length portrait from the waist up, showing the hands and the objects the person carries. Top of the head about 6% below the top edge; the face, from hairline to chin, takes about a quarter of the image height, so it stays readable when the picture is shown very small. One key light from the side the face is turned to; the other side sinks into an opaque, mottled, dark painted background with no environment. Restrained expression carried by posture, gaze, shoulders and hands: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
MONK: a thin, tall, slightly stooped man of about fifty, with a long gaunt face, a high hooked nose, deep-set pale grey eyes, a shaved head with grey stubble growing back, grey stubble on his jaw and hollow cheeks; he wears a coarse undyed grey-brown wool monk's habit with the hood down on his shoulders and a plain hemp rope belt, a long black cord tied with many knots of different sizes wound around his left wrist and forearm, and a cloth pouch at his belt from which a small stone mortar and wooden pestle show; his fingertips are stained green-brown by herbs.

[THIS IMAGE]
Same person as the reference image: same face, same hair, same marks, same clothes. State: wary. His body is turned three-quarters toward the right of the frame; he has raised his head and looks at the viewer from above, over the high nose, eyes narrowed; his fingers have stopped on one knot of the cord. Light from the right. Light colour: pale grey-green light, cold. Background: dark teal-grey mottled with brown and violet.
```

#### 5.1.13 `portrait_monk_shaken`（P0）

- 内容：正面，闭眼仰起一点，一手抓着胸口的袍子
- 原图 1024×1536，保留上部 1024×1280，交付 768×960，不透明。
- 风格参考：通过的定样立绘。人物参考：portrait_monk_normal（同一张脸、发型、疤、衣物）。

```
[STYLE2]
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.

[AVOID2]
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT2]
Vertical half-length portrait from the waist up, showing the hands and the objects the person carries. Top of the head about 6% below the top edge; the face, from hairline to chin, takes about a quarter of the image height, so it stays readable when the picture is shown very small. One key light from the side the face is turned to; the other side sinks into an opaque, mottled, dark painted background with no environment. Restrained expression carried by posture, gaze, shoulders and hands: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
MONK: a thin, tall, slightly stooped man of about fifty, with a long gaunt face, a high hooked nose, deep-set pale grey eyes, a shaved head with grey stubble growing back, grey stubble on his jaw and hollow cheeks; he wears a coarse undyed grey-brown wool monk's habit with the hood down on his shoulders and a plain hemp rope belt, a long black cord tied with many knots of different sizes wound around his left wrist and forearm, and a cloth pouch at his belt from which a small stone mortar and wooden pestle show; his fingertips are stained green-brown by herbs.

[THIS IMAGE]
Same person as the reference image: same face, same hair, same marks, same clothes. State: shaken. He faces the viewer, head tipped back a little, eyes closed; one hand clutches the wool of his habit over his chest, the knotted cord hanging loose from that wrist. Mouth slightly open as if breathing out. Light from above, cold. Light colour: pale grey-green light, cold. Background: dark teal-grey mottled with brown and violet.
```

#### 5.1.14 `portrait_monk_hard`（P0）

- 内容：正面直立，下巴平，双手垂下，绳结那只手握成拳
- 原图 1024×1536，保留上部 1024×1280，交付 768×960，不透明。
- 风格参考：通过的定样立绘。人物参考：portrait_monk_normal（同一张脸、发型、疤、衣物）。

```
[STYLE2]
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.

[AVOID2]
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT2]
Vertical half-length portrait from the waist up, showing the hands and the objects the person carries. Top of the head about 6% below the top edge; the face, from hairline to chin, takes about a quarter of the image height, so it stays readable when the picture is shown very small. One key light from the side the face is turned to; the other side sinks into an opaque, mottled, dark painted background with no environment. Restrained expression carried by posture, gaze, shoulders and hands: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
MONK: a thin, tall, slightly stooped man of about fifty, with a long gaunt face, a high hooked nose, deep-set pale grey eyes, a shaved head with grey stubble growing back, grey stubble on his jaw and hollow cheeks; he wears a coarse undyed grey-brown wool monk's habit with the hood down on his shoulders and a plain hemp rope belt, a long black cord tied with many knots of different sizes wound around his left wrist and forearm, and a cloth pouch at his belt from which a small stone mortar and wooden pestle show; his fingertips are stained green-brown by herbs.

[THIS IMAGE]
Same person as the reference image: same face, same hair, same marks, same clothes. State: hard, refusing. He stands straight and faces the viewer, chin level, eyes steady and flat; both arms hang down, and the left hand, wound with the knotted cord, is clenched into a fist. Light from the left, hard. Light colour: pale grey-green light, cold. Background: dark teal-grey mottled with brown and violet.
```

#### 5.1.15 `portrait_monk_hurt`（P0）

- 内容：朝左，坐着，自己往小臂上缠布，额角一道擦伤
- 原图 1024×1536，保留上部 1024×1280，交付 768×960，不透明。
- 风格参考：通过的定样立绘。人物参考：portrait_monk_normal（同一张脸、发型、疤、衣物）。

```
[STYLE2]
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.

[AVOID2]
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT2]
Vertical half-length portrait from the waist up, showing the hands and the objects the person carries. Top of the head about 6% below the top edge; the face, from hairline to chin, takes about a quarter of the image height, so it stays readable when the picture is shown very small. One key light from the side the face is turned to; the other side sinks into an opaque, mottled, dark painted background with no environment. Restrained expression carried by posture, gaze, shoulders and hands: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
MONK: a thin, tall, slightly stooped man of about fifty, with a long gaunt face, a high hooked nose, deep-set pale grey eyes, a shaved head with grey stubble growing back, grey stubble on his jaw and hollow cheeks; he wears a coarse undyed grey-brown wool monk's habit with the hood down on his shoulders and a plain hemp rope belt, a long black cord tied with many knots of different sizes wound around his left wrist and forearm, and a cloth pouch at his belt from which a small stone mortar and wooden pestle show; his fingertips are stained green-brown by herbs.

[THIS IMAGE]
Same person as the reference image: same face, same hair, same marks, same clothes. State: hurt. He sits turned toward the left of the frame, binding his own right forearm with a strip of grey linen, holding one end in his teeth; a dull dark-red patch shows through the cloth; a scrape across his temple. His face is calm but grey with tiredness. Restrained, not gory. Light from the left. Light colour: pale grey-green light, cold. Background: dark teal-grey mottled with brown and violet.
```

#### 5.1.16 `portrait_monk_down`（P0）

- 内容：向后靠倒，头偏向右，眼半闭，绳结散在膝上
- 原图 1024×1536，保留上部 1024×1280，交付 768×960，不透明。
- 风格参考：通过的定样立绘。人物参考：portrait_monk_normal（同一张脸、发型、疤、衣物）。

```
[STYLE2]
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.

[AVOID2]
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT2]
Vertical half-length portrait from the waist up, showing the hands and the objects the person carries. Top of the head about 6% below the top edge; the face, from hairline to chin, takes about a quarter of the image height, so it stays readable when the picture is shown very small. One key light from the side the face is turned to; the other side sinks into an opaque, mottled, dark painted background with no environment. Restrained expression carried by posture, gaze, shoulders and hands: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
MONK: a thin, tall, slightly stooped man of about fifty, with a long gaunt face, a high hooked nose, deep-set pale grey eyes, a shaved head with grey stubble growing back, grey stubble on his jaw and hollow cheeks; he wears a coarse undyed grey-brown wool monk's habit with the hood down on his shoulders and a plain hemp rope belt, a long black cord tied with many knots of different sizes wound around his left wrist and forearm, and a cloth pouch at his belt from which a small stone mortar and wooden pestle show; his fingertips are stained green-brown by herbs.

[THIS IMAGE]
Same person as the reference image: same face, same hair, same marks, same clothes. State: down. He has slumped backwards against something, head fallen to the right, eyes half closed, mouth slack; the knotted cord has come loose and lies coiled in his lap; one hand lies open beside it. A stained linen binding on his forearm. Colours drained and greyer than his other pictures. Restrained, not gory. Light from the right, weak. Light colour: pale grey-green light, cold. Background: dark teal-grey mottled with brown and violet.
```

#### 5.1.17 `portrait_kid_normal`（P0）

- 内容：身体朝右背过去，回头看观者，一手藏袖里按胸口
- 原图 1024×1536，保留上部 1024×1280，交付 768×960，不透明。
- 风格参考：通过的定样立绘。这是该人物的基准图，先画这张。

```
[STYLE2]
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.

[AVOID2]
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT2]
Vertical half-length portrait from the waist up, showing the hands and the objects the person carries. Top of the head about 6% below the top edge; the face, from hairline to chin, takes about a quarter of the image height, so it stays readable when the picture is shown very small. One key light from the side the face is turned to; the other side sinks into an opaque, mottled, dark painted background with no environment. Restrained expression carried by posture, gaze, shoulders and hands: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
KID: an ordinary fourteen-year-old boy, small and thin for his age, with a narrow freckled face, a pointed chin, large wary hazel eyes, messy unevenly cut dirty red-brown hair and a small chipped front tooth; he wears a patched mustard-yellow wool coat far too big for him with sleeves hanging past his hands, a buttoned linen shirt underneath, a rope for a belt, patched wool hose and worn leather shoes, with a small iron awl tucked in the rope belt; one hand is often pressed flat against his chest, where something is hidden. Fully and decently clothed.

[THIS IMAGE]
State: normal. His body is turned away toward the right of the frame and he looks back over his shoulder at the viewer, chin tucked, eyes quick and wary; one hand, hidden in the long mustard sleeve, is pressed against his chest. Light from the left. Light colour: sickly mustard-yellow light. Background: dark olive brown mottled with green-black and violet.
```

#### 5.1.18 `portrait_kid_wary`（P0）

- 内容：正面，往后缩，两手都缩进袖子交叉在胸前，眼往上翻看观者
- 原图 1024×1536，保留上部 1024×1280，交付 768×960，不透明。
- 风格参考：通过的定样立绘。人物参考：portrait_kid_normal（同一张脸、发型、疤、衣物）。

```
[STYLE2]
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.

[AVOID2]
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT2]
Vertical half-length portrait from the waist up, showing the hands and the objects the person carries. Top of the head about 6% below the top edge; the face, from hairline to chin, takes about a quarter of the image height, so it stays readable when the picture is shown very small. One key light from the side the face is turned to; the other side sinks into an opaque, mottled, dark painted background with no environment. Restrained expression carried by posture, gaze, shoulders and hands: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
KID: an ordinary fourteen-year-old boy, small and thin for his age, with a narrow freckled face, a pointed chin, large wary hazel eyes, messy unevenly cut dirty red-brown hair and a small chipped front tooth; he wears a patched mustard-yellow wool coat far too big for him with sleeves hanging past his hands, a buttoned linen shirt underneath, a rope for a belt, patched wool hose and worn leather shoes, with a small iron awl tucked in the rope belt; one hand is often pressed flat against his chest, where something is hidden. Fully and decently clothed.

[THIS IMAGE]
Same person as the reference image: same face, same hair, same marks, same clothes. State: wary, denying. He faces the viewer but shrinks back, both hands pulled into the long sleeves and crossed over his chest, head lowered, looking up at the viewer from under his fringe. Light from the right. Light colour: sickly mustard-yellow light. Background: dark olive brown mottled with green-black and violet.
```

#### 5.1.19 `portrait_kid_shaken`（P0）

- 内容：朝左低头，坐着抱膝，下巴抵在膝上，眼往旁边瞟
- 原图 1024×1536，保留上部 1024×1280，交付 768×960，不透明。
- 风格参考：通过的定样立绘。人物参考：portrait_kid_normal（同一张脸、发型、疤、衣物）。

```
[STYLE2]
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.

[AVOID2]
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT2]
Vertical half-length portrait from the waist up, showing the hands and the objects the person carries. Top of the head about 6% below the top edge; the face, from hairline to chin, takes about a quarter of the image height, so it stays readable when the picture is shown very small. One key light from the side the face is turned to; the other side sinks into an opaque, mottled, dark painted background with no environment. Restrained expression carried by posture, gaze, shoulders and hands: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
KID: an ordinary fourteen-year-old boy, small and thin for his age, with a narrow freckled face, a pointed chin, large wary hazel eyes, messy unevenly cut dirty red-brown hair and a small chipped front tooth; he wears a patched mustard-yellow wool coat far too big for him with sleeves hanging past his hands, a buttoned linen shirt underneath, a rope for a belt, patched wool hose and worn leather shoes, with a small iron awl tucked in the rope belt; one hand is often pressed flat against his chest, where something is hidden. Fully and decently clothed.

[THIS IMAGE]
Same person as the reference image: same face, same hair, same marks, same clothes. State: shaken, having just confessed. He sits turned toward the left of the frame, knees drawn up, arms wrapped round them, chin resting on his knees; his eyes slide sideways, not meeting anyone. Light from the left, low. Light colour: sickly mustard-yellow light. Background: dark olive brown mottled with green-black and violet.
```

#### 5.1.20 `portrait_kid_hard`（P0）

- 内容：三分之二朝右，往前探，下巴抬起，一手握着小铁锥垂在身侧
- 原图 1024×1536，保留上部 1024×1280，交付 768×960，不透明。
- 风格参考：通过的定样立绘。人物参考：portrait_kid_normal（同一张脸、发型、疤、衣物）。

```
[STYLE2]
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.

[AVOID2]
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT2]
Vertical half-length portrait from the waist up, showing the hands and the objects the person carries. Top of the head about 6% below the top edge; the face, from hairline to chin, takes about a quarter of the image height, so it stays readable when the picture is shown very small. One key light from the side the face is turned to; the other side sinks into an opaque, mottled, dark painted background with no environment. Restrained expression carried by posture, gaze, shoulders and hands: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
KID: an ordinary fourteen-year-old boy, small and thin for his age, with a narrow freckled face, a pointed chin, large wary hazel eyes, messy unevenly cut dirty red-brown hair and a small chipped front tooth; he wears a patched mustard-yellow wool coat far too big for him with sleeves hanging past his hands, a buttoned linen shirt underneath, a rope for a belt, patched wool hose and worn leather shoes, with a small iron awl tucked in the rope belt; one hand is often pressed flat against his chest, where something is hidden. Fully and decently clothed.

[THIS IMAGE]
Same person as the reference image: same face, same hair, same marks, same clothes. State: hard, showing off his nerve. Three-quarters toward the right of the frame, he leans forward with his chin up and a stubborn set mouth; one hand holds the small iron awl low at his side, pointed down. Light from the right. Light colour: sickly mustard-yellow light. Background: dark olive brown mottled with green-black and violet.
```

#### 5.1.21 `portrait_kid_hurt`（P0）

- 内容：正面，一只小臂缠着干净布条，脸颊擦伤，嘴抿着，装作没事
- 原图 1024×1536，保留上部 1024×1280，交付 768×960，不透明。
- 风格参考：通过的定样立绘。人物参考：portrait_kid_normal（同一张脸、发型、疤、衣物）。

```
[STYLE2]
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.

[AVOID2]
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT2]
Vertical half-length portrait from the waist up, showing the hands and the objects the person carries. Top of the head about 6% below the top edge; the face, from hairline to chin, takes about a quarter of the image height, so it stays readable when the picture is shown very small. One key light from the side the face is turned to; the other side sinks into an opaque, mottled, dark painted background with no environment. Restrained expression carried by posture, gaze, shoulders and hands: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
KID: an ordinary fourteen-year-old boy, small and thin for his age, with a narrow freckled face, a pointed chin, large wary hazel eyes, messy unevenly cut dirty red-brown hair and a small chipped front tooth; he wears a patched mustard-yellow wool coat far too big for him with sleeves hanging past his hands, a buttoned linen shirt underneath, a rope for a belt, patched wool hose and worn leather shoes, with a small iron awl tucked in the rope belt; one hand is often pressed flat against his chest, where something is hidden. Fully and decently clothed.

[THIS IMAGE]
Same person as the reference image: same face, same hair, same marks, same clothes. State: hurt, pretending he is fine. He faces the viewer, shoulders squared too hard; one forearm is wrapped in a clean strip of linen, with only a small faint stain; a scrape on his cheek; his mouth is pressed tight. Fully clothed, a child. No blood beyond the small stain. Light from the left. Light colour: sickly mustard-yellow light. Background: dark olive brown mottled with green-black and violet.
```

#### 5.1.22 `portrait_kid_down`（P0）

- 内容：侧躺蜷着，头枕在自己手臂上，眼闭，身上盖着一件旧外衣（只露头和肩）；不画血
- 原图 1024×1536，保留上部 1024×1280，交付 768×960，不透明。
- 风格参考：通过的定样立绘。人物参考：portrait_kid_normal（同一张脸、发型、疤、衣物）。

```
[STYLE2]
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.

[AVOID2]
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT2]
Vertical half-length portrait from the waist up, showing the hands and the objects the person carries. Top of the head about 6% below the top edge; the face, from hairline to chin, takes about a quarter of the image height, so it stays readable when the picture is shown very small. One key light from the side the face is turned to; the other side sinks into an opaque, mottled, dark painted background with no environment. Restrained expression carried by posture, gaze, shoulders and hands: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
KID: an ordinary fourteen-year-old boy, small and thin for his age, with a narrow freckled face, a pointed chin, large wary hazel eyes, messy unevenly cut dirty red-brown hair and a small chipped front tooth; he wears a patched mustard-yellow wool coat far too big for him with sleeves hanging past his hands, a buttoned linen shirt underneath, a rope for a belt, patched wool hose and worn leather shoes, with a small iron awl tucked in the rope belt; one hand is often pressed flat against his chest, where something is hidden. Fully and decently clothed.

[THIS IMAGE]
Same person as the reference image: same face, same hair, same marks, same clothes. State: down, asleep from exhaustion. He lies curled on his side, his head resting on his own arm, eyes closed, a worn brown wool coat laid over him up to his shoulders, so only his head, one shoulder and the mustard collar show. No blood, no wound visible. Peaceful but drained, colours greyer than his other pictures. A child, fully covered. Light from above, soft and weak. Light colour: sickly mustard-yellow light. Background: dark olive brown mottled with green-black and violet.
```

#### 5.1.23 `portrait_scar_struck`（P0）

- 内容：三分之二朝左，锤子停在半空，头微侧像在听，眼睛失了焦
- 原图 1024×1536，保留上部 1024×1280，交付 768×960，不透明。
- 风格参考：通过的定样立绘。人物参考：portrait_scar_press（同一张脸、发型、疤、衣物）。

```
[STYLE2]
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.

[AVOID2]
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT2]
Vertical half-length portrait from the waist up, showing the hands and the objects the person carries. Top of the head about 6% below the top edge; the face, from hairline to chin, takes about a quarter of the image height, so it stays readable when the picture is shown very small. One key light from the side the face is turned to; the other side sinks into an opaque, mottled, dark painted background with no environment. Restrained expression carried by posture, gaze, shoulders and hands: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
SCAR: a heavyset ferryman in his mid-thirties, with a thick neck, a broad flat face, close-cropped dark hair, wind-reddened skin, stubble, and small pale watchful eyes that seem to be counting the people in front of him; a long pale scar runs from his right temple diagonally across his right cheek to the jaw; he wears a tar-blackened canvas oilcloth coat over a sleeveless leather vest, his thick forearms bare, and carries a heavy iron sledgehammer.

[THIS IMAGE]
Same person as the reference image: same face, same hair, same marks, same clothes. State: struck by the words. His body is turned three-quarters toward the left of the frame; the hammer is raised in both hands but stopped in mid-air; his head is tilted a little as if listening to something far away; his eyes have lost their focus. Light from the left. Light colour: cold grey-cyan light off water. Background: dark tar-black green mottled with brown.
```

#### 5.1.24 `portrait_scar_stopped`（P0）

- 内容：朝右低头，锤头杵在地上，两手压在锤柄上
- 原图 1024×1536，保留上部 1024×1280，交付 768×960，不透明。
- 风格参考：通过的定样立绘。人物参考：portrait_scar_press（同一张脸、发型、疤、衣物）。

```
[STYLE2]
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.

[AVOID2]
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT2]
Vertical half-length portrait from the waist up, showing the hands and the objects the person carries. Top of the head about 6% below the top edge; the face, from hairline to chin, takes about a quarter of the image height, so it stays readable when the picture is shown very small. One key light from the side the face is turned to; the other side sinks into an opaque, mottled, dark painted background with no environment. Restrained expression carried by posture, gaze, shoulders and hands: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
SCAR: a heavyset ferryman in his mid-thirties, with a thick neck, a broad flat face, close-cropped dark hair, wind-reddened skin, stubble, and small pale watchful eyes that seem to be counting the people in front of him; a long pale scar runs from his right temple diagonally across his right cheek to the jaw; he wears a tar-blackened canvas oilcloth coat over a sleeveless leather vest, his thick forearms bare, and carries a heavy iron sledgehammer.

[THIS IMAGE]
Same person as the reference image: same face, same hair, same marks, same clothes. State: stopped. He is turned toward the right of the frame, head bowed; the hammer head rests on the ground in front of him and both his hands are folded on top of the handle, his weight leaning on it. The heaviness has gone out of his shoulders. Light from the right, cool and soft. Light colour: cold grey-cyan light off water. Background: dark tar-black green mottled with brown.
```

#### 5.1.25 `portrait_scar_held`（P0）

- 内容：被压低的角度，侧脸贴近地面方向，一侧肩被一只别人的手按着（只画手），额上一道血痕
- 原图 1024×1536，保留上部 1024×1280，交付 768×960，不透明。
- 风格参考：通过的定样立绘。人物参考：portrait_scar_press（同一张脸、发型、疤、衣物）。

```
[STYLE2]
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.

[AVOID2]
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT2]
Vertical half-length portrait from the waist up, showing the hands and the objects the person carries. Top of the head about 6% below the top edge; the face, from hairline to chin, takes about a quarter of the image height, so it stays readable when the picture is shown very small. One key light from the side the face is turned to; the other side sinks into an opaque, mottled, dark painted background with no environment. Restrained expression carried by posture, gaze, shoulders and hands: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
SCAR: a heavyset ferryman in his mid-thirties, with a thick neck, a broad flat face, close-cropped dark hair, wind-reddened skin, stubble, and small pale watchful eyes that seem to be counting the people in front of him; a long pale scar runs from his right temple diagonally across his right cheek to the jaw; he wears a tar-blackened canvas oilcloth coat over a sleeveless leather vest, his thick forearms bare, and carries a heavy iron sledgehammer.

[THIS IMAGE]
Same person as the reference image: same face, same hair, same marks, same clothes. State: held down. Seen from close to the deck: he is pinned low, his cheek turned toward the planks, one eye looking up at the viewer; a large hand belonging to someone outside the frame presses down on his shoulder; his own hand lies open and empty, the hammer gone. A thin line of dried blood on his forehead. Restrained, not gory. Light from above, cold. Light colour: cold grey-cyan light off water. Background: dark tar-black green mottled with brown.
```

#### 5.1.26 `portrait_innkeeper_normal`（P1）

- 内容：三分之二朝左，前倾，斜眼看观者，在围裙上擦手
- 原图 1024×1536，保留上部 1024×1280，交付 768×960，不透明。
- 风格参考：通过的定样立绘。这是该人物的基准图，先画这张。

```
[STYLE2]
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.

[AVOID2]
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT2]
Vertical half-length portrait from the waist up, showing the hands and the objects the person carries. Top of the head about 6% below the top edge; the face, from hairline to chin, takes about a quarter of the image height, so it stays readable when the picture is shown very small. One key light from the side the face is turned to; the other side sinks into an opaque, mottled, dark painted background with no environment. Restrained expression carried by posture, gaze, shoulders and hands: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
INNKEEPER: a stout woman in her late forties, with a round flushed face, small shrewd eyes and greying brown hair tucked under a linen kerchief, sleeves rolled up, a stained linen apron over a brown wool dress.

[THIS IMAGE]
State: normal, dry humour. Body three-quarters toward the left of the frame, leaning forward, she glances sideways at the viewer with a shrewd half-look while wiping her hands on her apron. Light from the left. Light colour: warm oil-lamp light. Background: dark earthen brown mottled with green.
```

#### 5.1.27 `portrait_innkeeper_rueful`（P1）

- 内容：正面，往下看，一手按在墙上（空白欠条的位置，画面外）
- 原图 1024×1536，保留上部 1024×1280，交付 768×960，不透明。
- 风格参考：通过的定样立绘。人物参考：portrait_innkeeper_normal（同一张脸、发型、疤、衣物）。

```
[STYLE2]
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.

[AVOID2]
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT2]
Vertical half-length portrait from the waist up, showing the hands and the objects the person carries. Top of the head about 6% below the top edge; the face, from hairline to chin, takes about a quarter of the image height, so it stays readable when the picture is shown very small. One key light from the side the face is turned to; the other side sinks into an opaque, mottled, dark painted background with no environment. Restrained expression carried by posture, gaze, shoulders and hands: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
INNKEEPER: a stout woman in her late forties, with a round flushed face, small shrewd eyes and greying brown hair tucked under a linen kerchief, sleeves rolled up, a stained linen apron over a brown wool dress.

[THIS IMAGE]
Same person as the reference image: same face, same hair, same marks, same clothes. State: rueful. She faces the viewer, eyes lowered, one hand raised and pressed flat against a wall just outside the edge of the frame, as if pressing a nail home; her mouth is set and quiet. Light from the right. Light colour: warm oil-lamp light. Background: dark earthen brown mottled with green.
```

#### 5.1.28 `portrait_laocheng_dying`（P1）

- 内容：躺着，头在枕上，眼闭，一只枯手搭在被沿
- 原图 1024×1536，保留上部 1024×1280，交付 768×960，不透明。
- 风格参考：通过的定样立绘。这是该人物的基准图，先画这张。

```
[STYLE2]
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.

[AVOID2]
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT2]
Vertical half-length portrait from the waist up, showing the hands and the objects the person carries. Top of the head about 6% below the top edge; the face, from hairline to chin, takes about a quarter of the image height, so it stays readable when the picture is shown very small. One key light from the side the face is turned to; the other side sinks into an opaque, mottled, dark painted background with no environment. Restrained expression carried by posture, gaze, shoulders and hands: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
LAOCHENG: a very old, very thin man with a long sunken face, sparse white hair and a thin white beard, deep lines and cloudy pale eyes, in a worn grey wool shirt.

[THIS IMAGE]
State: dying, eyes closed. Seen from beside the bed, slightly from above: he lies with his head sunk in a grey pillow, eyes closed, mouth slightly open; one thin hand rests on the edge of the blanket. Light from the left. Light colour: weak, low oil-lamp light. Background: very dark brown-violet, mottled; a hint of a grey pillow and blanket edge is allowed.
```

#### 5.1.29 `portrait_laocheng_teaching`（P1）

- 内容：侧头朝右，眼睁开一线，嘴微张，一只手抬起一点像要抓人衣袖
- 原图 1024×1536，保留上部 1024×1280，交付 768×960，不透明。
- 风格参考：通过的定样立绘。人物参考：portrait_laocheng_dying（同一张脸、发型、疤、衣物）。

```
[STYLE2]
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.

[AVOID2]
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT2]
Vertical half-length portrait from the waist up, showing the hands and the objects the person carries. Top of the head about 6% below the top edge; the face, from hairline to chin, takes about a quarter of the image height, so it stays readable when the picture is shown very small. One key light from the side the face is turned to; the other side sinks into an opaque, mottled, dark painted background with no environment. Restrained expression carried by posture, gaze, shoulders and hands: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
LAOCHENG: a very old, very thin man with a long sunken face, sparse white hair and a thin white beard, deep lines and cloudy pale eyes, in a worn grey wool shirt.

[THIS IMAGE]
Same person as the reference image: same face, same hair, same marks, same clothes. State: teaching, speaking his last words. Still lying in bed, he has turned his head toward the right of the frame, eyes opened to a slit, lips parted mid-word; one thin hand is lifted a little off the blanket, fingers reaching as if to catch someone by the sleeve. Light from the right. Light colour: weak, low oil-lamp light. Background: very dark brown-violet, mottled; a hint of a grey pillow and blanket edge is allowed.
```

#### 5.1.30 `portrait_aman_normal`（P1）

- 内容：正面，笔直，直视，双手交叠
- 原图 1024×1536，保留上部 1024×1280，交付 768×960，不透明。
- 风格参考：通过的定样立绘。这是该人物的基准图，先画这张。

```
[STYLE2]
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.

[AVOID2]
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT2]
Vertical half-length portrait from the waist up, showing the hands and the objects the person carries. Top of the head about 6% below the top edge; the face, from hairline to chin, takes about a quarter of the image height, so it stays readable when the picture is shown very small. One key light from the side the face is turned to; the other side sinks into an opaque, mottled, dark painted background with no environment. Restrained expression carried by posture, gaze, shoulders and hands: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
AMAN: an old woman in her seventies with a long face and deep lines like her late brother, white hair wrapped in a white linen head-cloth, a very straight back, a plain dark wool cloak, and a calm, hard, attentive gaze.

[THIS IMAGE]
State: normal, listening as a witness. She faces the viewer squarely, back very straight, looking directly at the viewer; her hands are folded together in front of her. Light from the left. Light colour: hard cold pale morning light. Background: dark grey-green mottled with cold blue.
```

#### 5.1.31 `portrait_aman_sorrow`（P1）

- 内容：三分之二朝左，往远处看，双手垂下
- 原图 1024×1536，保留上部 1024×1280，交付 768×960，不透明。
- 风格参考：通过的定样立绘。人物参考：portrait_aman_normal（同一张脸、发型、疤、衣物）。

```
[STYLE2]
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.

[AVOID2]
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT2]
Vertical half-length portrait from the waist up, showing the hands and the objects the person carries. Top of the head about 6% below the top edge; the face, from hairline to chin, takes about a quarter of the image height, so it stays readable when the picture is shown very small. One key light from the side the face is turned to; the other side sinks into an opaque, mottled, dark painted background with no environment. Restrained expression carried by posture, gaze, shoulders and hands: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
AMAN: an old woman in her seventies with a long face and deep lines like her late brother, white hair wrapped in a white linen head-cloth, a very straight back, a plain dark wool cloak, and a calm, hard, attentive gaze.

[THIS IMAGE]
Same person as the reference image: same face, same hair, same marks, same clothes. State: sorrow, an empty answer. Her body is turned three-quarters toward the left of the frame; she looks away into the distance past the viewer; her hands have come apart and hang at her sides. Her straight back has bent a little. Light from the left, fading. Light colour: hard cold pale morning light. Background: dark grey-green mottled with cold blue.
```

#### 5.1.32 `portrait_maqi_normal`（P1）

- 内容：三分之二朝右，歪头斜眼，短棍敲手心，似笑非笑
- 原图 1024×1536，保留上部 1024×1280，交付 768×960，不透明。
- 风格参考：通过的定样立绘。这是该人物的基准图，先画这张。

```
[STYLE2]
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.

[AVOID2]
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT2]
Vertical half-length portrait from the waist up, showing the hands and the objects the person carries. Top of the head about 6% below the top edge; the face, from hairline to chin, takes about a quarter of the image height, so it stays readable when the picture is shown very small. One key light from the side the face is turned to; the other side sinks into an opaque, mottled, dark painted background with no environment. Restrained expression carried by posture, gaze, shoulders and hands: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
MAQI: a wiry man in his forties with a narrow pockmarked face, a sly half-grin missing one canine tooth, greasy dark shoulder-length hair held back with a rag, a tar-stained oilcloth coat, a short knife at his belt and a short cudgel in his hand.

[THIS IMAGE]
State: normal, taunting. Three-quarters toward the right of the frame, head cocked to one side, he eyes the viewer sideways with a sly half-grin showing the gap of his missing tooth; he taps the short cudgel against his open palm. Light from the right. Light colour: dirty sickly yellow-green light. Background: dark muddy brown-green, mottled.
```

#### 5.1.33 `portrait_maqi_caught`（P1）

- 内容：正面，笑停住，眉头一挑，短棍停在半空
- 原图 1024×1536，保留上部 1024×1280，交付 768×960，不透明。
- 风格参考：通过的定样立绘。人物参考：portrait_maqi_normal（同一张脸、发型、疤、衣物）。

```
[STYLE2]
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.

[AVOID2]
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[PORTRAIT2]
Vertical half-length portrait from the waist up, showing the hands and the objects the person carries. Top of the head about 6% below the top edge; the face, from hairline to chin, takes about a quarter of the image height, so it stays readable when the picture is shown very small. One key light from the side the face is turned to; the other side sinks into an opaque, mottled, dark painted background with no environment. Restrained expression carried by posture, gaze, shoulders and hands: no laughing, no crying, no shouting, no posing for the viewer.

[ANCHOR]
MAQI: a wiry man in his forties with a narrow pockmarked face, a sly half-grin missing one canine tooth, greasy dark shoulder-length hair held back with a rag, a tar-stained oilcloth coat, a short knife at his belt and a short cudgel in his hand.

[THIS IMAGE]
Same person as the reference image: same face, same hair, same marks, same clothes. State: caught off guard. He faces the viewer, the grin stopped half-way, eyebrows lifted, eyes a little wider; the cudgel has stopped in mid-air above his palm. Light from the left. Light colour: dirty sickly yellow-green light. Background: dark muddy brown-green, mottled.
```

### 5.2 场景和标题

#### 5.2.1 `title_bg`（P0）

- 内容：标题：四人背影走向河和渡船。
- 原图 1536×1024，裁切偏下：上去 40、下去 120。左上大片暗天留给游戏名，右侧留给菜单。裁成 1536×864，交付 1920×1080，不透明。
- 风格参考：通过的定样 scene_ferry、scene_inn。人物参考：图中出现的人用其立绘基准图。

```
[STYLE2]
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.

[AVOID2]
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[SCENE2]
Wide landscape composition, eye-level view, as if standing at the roadside. Keep every figure, every face, the brightest light and every key object inside the left 55% of the image. The right 40% of the image is a quiet, darker, low-detail area of sky, water, ground, wall or shadow, with no faces and no bright light, because an interface panel will cover it. Leave about 8% calm margin at the top and the bottom. Large areas of water, cloud, fire, mist and grass are painted as whole, continuous masses, not broken into small pieces. Figures are small, under 40% of the image height, readable by body shape, clothing colour and the objects they carry.

[THIS IMAGE]
Title image. Dusk on a wide, slow northern river plain under a heavy low sky. A muddy cart track runs from the lower-left foreground toward the river in the middle distance, where one heavy flat-bottomed wooden ferry barge waits at a plank jetty. Four small travellers walk away from the viewer along the track, seen from behind, in the lower-left third:
- YOU: a man in his early forties, medium height and lean, with a long narrow weathered face, hollow cheeks, heavy eyelids over pale grey-blue eyes, short untidy ash-brown hair greying at the temples, and a short grey-flecked beard; he wears a faded grey-blue wool hood-and-cowl wrapped around his neck and shoulders, a brown coarse wool tunic belted with plain leather, and a rolled bedroll bundle tied with leather straps slung across his back, its strap crossing his chest.
- VANI: a big broad-shouldered woman in her early thirties, the tallest and heaviest of the group, with a square jaw, wide cheekbones, wind-chapped ruddy skin with freckles, a nose once broken, a thin old scar cutting through her left eyebrow, and short, roughly cropped dark-blond hair; she wears a rust-red quilted padded soldier's coat laced at the front, under a scuffed dark leather jerkin, a heavy straight-backed single-edged long knife in a plain leather scabbard on her left hip, and a leather purse divided into two separate pouches on her belt.
- MONK: a thin, tall, slightly stooped man of about fifty, with a long gaunt face, a high hooked nose, deep-set pale grey eyes, a shaved head with grey stubble growing back, grey stubble on his jaw and hollow cheeks; he wears a coarse undyed grey-brown wool monk's habit with the hood down on his shoulders and a plain hemp rope belt, a long black cord tied with many knots of different sizes wound around his left wrist and forearm, and a cloth pouch at his belt from which a small stone mortar and wooden pestle show; his fingertips are stained green-brown by herbs.
- KID: an ordinary fourteen-year-old boy, small and thin for his age, with a narrow freckled face, a pointed chin, large wary hazel eyes, messy unevenly cut dirty red-brown hair and a small chipped front tooth; he wears a patched mustard-yellow wool coat far too big for him with sleeves hanging past his hands, a buttoned linen shirt underneath, a rope for a belt, patched wool hose and worn leather shoes, with a small iron awl tucked in the rope belt; one hand is often pressed flat against his chest, where something is hidden. Fully and decently clothed.
The upper-left 40% is a dark, heavy mass of cloud in violet, green-grey and brown, painted as one continuous moving sky, calm and empty for the title. A thin, muted ochre line of light lies low on the horizon at the left, dull, not a vivid sunset. Reeds and wet grass along the track as continuous masses. The right 40% is dark empty riverbank and dim sky, low detail.
```

#### 5.2.2 `scene_backroom`（P1）

- 内容：序：老秤床前，四人俯身听。
- 原图 1536×1024，居中裁切。裁成 1536×864，交付 1920×1080，不透明。
- 风格参考：通过的定样 scene_ferry、scene_inn。人物参考：图中出现的人用其立绘基准图。

```
[STYLE2]
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.

[AVOID2]
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[SCENE2]
Wide landscape composition, eye-level view, as if standing at the roadside. Keep every figure, every face, the brightest light and every key object inside the left 55% of the image. The right 40% of the image is a quiet, darker, low-detail area of sky, water, ground, wall or shadow, with no faces and no bright light, because an interface panel will cover it. Leave about 8% calm margin at the top and the bottom. Large areas of water, cloud, fire, mist and grass are painted as whole, continuous masses, not broken into small pieces. Figures are small, under 40% of the image height, readable by body shape, clothing colour and the objects they carry.

[THIS IMAGE]
Night, the cramped back room of a poor northern inn: low timber-framed walls of dark posts and clay daub, a low beamed ceiling. On the left, a dying old man lies in a low wooden box bed under a grey wool blanket: LAOCHENG: a very old, very thin man with a long sunken face, sparse white hair and a thin white beard, deep lines and cloudy pale eyes, in a worn grey wool shirt.. On the wall above the bed hangs his steelyard balance from a nail: a plain iron beam with a hook, its sliding counterweight missing, no marks on the beam. A single small clay oil lamp on a stool beside the bed is the only light, muted ochre-orange. Four people lean in around the bed, small in the frame, faces only rough strokes:
- YOU: a man in his early forties, medium height and lean, with a long narrow weathered face, hollow cheeks, heavy eyelids over pale grey-blue eyes, short untidy ash-brown hair greying at the temples, and a short grey-flecked beard; he wears a faded grey-blue wool hood-and-cowl wrapped around his neck and shoulders, a brown coarse wool tunic belted with plain leather, and a rolled bedroll bundle tied with leather straps slung across his back, its strap crossing his chest., bending down with his ear to the old man's mouth
- VANI: a big broad-shouldered woman in her early thirties, the tallest and heaviest of the group, with a square jaw, wide cheekbones, wind-chapped ruddy skin with freckles, a nose once broken, a thin old scar cutting through her left eyebrow, and short, roughly cropped dark-blond hair; she wears a rust-red quilted padded soldier's coat laced at the front, under a scuffed dark leather jerkin, a heavy straight-backed single-edged long knife in a plain leather scabbard on her left hip, and a leather purse divided into two separate pouches on her belt.
- MONK: a thin, tall, slightly stooped man of about fifty, with a long gaunt face, a high hooked nose, deep-set pale grey eyes, a shaved head with grey stubble growing back, grey stubble on his jaw and hollow cheeks; he wears a coarse undyed grey-brown wool monk's habit with the hood down on his shoulders and a plain hemp rope belt, a long black cord tied with many knots of different sizes wound around his left wrist and forearm, and a cloth pouch at his belt from which a small stone mortar and wooden pestle show; his fingertips are stained green-brown by herbs.
- KID: an ordinary fourteen-year-old boy, small and thin for his age, with a narrow freckled face, a pointed chin, large wary hazel eyes, messy unevenly cut dirty red-brown hair and a small chipped front tooth; he wears a patched mustard-yellow wool coat far too big for him with sleeves hanging past his hands, a buttoned linen shirt underneath, a rope for a belt, patched wool hose and worn leather shoes, with a small iron awl tucked in the rope belt; one hand is often pressed flat against his chest, where something is hidden. Fully and decently clothed., standing half behind the others near the door
Heavy dirty shadows of brown, green and violet. The right 40% is a dark plank wall and a closed plank door in shadow, low detail.
```

#### 5.2.3 `scene_road`（P0）

- 内容：路上：凹陷的泥路岔口，空白路牌。
- 原图 1536×1024，居中裁切。不画人。裁成 1536×864，交付 1920×1080，不透明。
- 风格参考：通过的定样 scene_ferry、scene_inn。人物参考：图中出现的人用其立绘基准图。

```
[STYLE2]
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.

[AVOID2]
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[SCENE2]
Wide landscape composition, eye-level view, as if standing at the roadside. Keep every figure, every face, the brightest light and every key object inside the left 55% of the image. The right 40% of the image is a quiet, darker, low-detail area of sky, water, ground, wall or shadow, with no faces and no bright light, because an interface panel will cover it. Leave about 8% calm margin at the top and the bottom. Large areas of water, cloud, fire, mist and grass are painted as whole, continuous masses, not broken into small pieces. Figures are small, under 40% of the image height, readable by body shape, clothing colour and the objects they carry.

[THIS IMAGE]
A sunken muddy lane between low earth banks and dry-stone field walls under a heavy overcast northern sky, no people. At left-centre the lane forks; at the fork stands a leaning wooden signpost with three arms, every board completely blank and bleached pale, the one light accent of the image. Deep cart ruts and long puddles reflecting the grey sky, dead brown grass and heather bent by the wind as continuous masses, a single bare wind-bent tree on the bank. The sky is one continuous mass of low moving cloud. The right 40% is the lane receding into grey-brown moor and mist, low detail.
```

#### 5.2.4 `scene_ditch`（P1）

- 内容：泥沟：积水的沟，麻七蹲在土坎上，两个刀手涉水走来。
- 原图 1536×1024，居中裁切。裁成 1536×864，交付 1920×1080，不透明。
- 风格参考：通过的定样 scene_ferry、scene_inn。人物参考：图中出现的人用其立绘基准图。

```
[STYLE2]
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.

[AVOID2]
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[SCENE2]
Wide landscape composition, eye-level view, as if standing at the roadside. Keep every figure, every face, the brightest light and every key object inside the left 55% of the image. The right 40% of the image is a quiet, darker, low-detail area of sky, water, ground, wall or shadow, with no faces and no bright light, because an interface panel will cover it. Leave about 8% calm margin at the top and the bottom. Large areas of water, cloud, fire, mist and grass are painted as whole, continuous masses, not broken into small pieces. Figures are small, under 40% of the image height, readable by body shape, clothing colour and the objects they carry.

[THIS IMAGE]
A flooded gully between steep grassy banks under a dark rain sky. Brown water lies along the whole gully floor as one long continuous sheet, rain-dimpled. On the left bank a man crouches, watching the viewer: MAQI: a wiry man in his forties with a narrow pockmarked face, a sly half-grin missing one canine tooth, greasy dark shoulder-length hair held back with a rag, a tar-stained oilcloth coat, a short knife at his belt and a short cudgel in his hand.. Further down the gully, two rough men in dark oilcloth wade toward the viewer with short knives and cudgels. Tall wet reeds and grass on the banks bend in the wind as continuous masses. The right 40% is the empty gully and its far bank fading into rain, low detail.
```

#### 5.2.5 `scene_campfire`（P0）

- 内容：第一夜：荒野篝火，四人围坐。
- 原图 1536×1024，居中裁切。两夜共用。裁成 1536×864，交付 1920×1080，不透明。
- 风格参考：通过的定样 scene_ferry、scene_inn。人物参考：图中出现的人用其立绘基准图。

```
[STYLE2]
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.

[AVOID2]
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[SCENE2]
Wide landscape composition, eye-level view, as if standing at the roadside. Keep every figure, every face, the brightest light and every key object inside the left 55% of the image. The right 40% of the image is a quiet, darker, low-detail area of sky, water, ground, wall or shadow, with no faces and no bright light, because an interface panel will cover it. Leave about 8% calm margin at the top and the bottom. Large areas of water, cloud, fire, mist and grass are painted as whole, continuous masses, not broken into small pieces. Figures are small, under 40% of the image height, readable by body shape, clothing colour and the objects they carry.

[THIS IMAGE]
Night on open northern heath. A small campfire burns on bare ground at left-centre, the only light source, a warm muted ochre-orange core, the flames painted as one continuous mass. Four travellers sit around it, small in the frame, lit from below, their far sides sinking into darkness:
- YOU: a man in his early forties, medium height and lean, with a long narrow weathered face, hollow cheeks, heavy eyelids over pale grey-blue eyes, short untidy ash-brown hair greying at the temples, and a short grey-flecked beard; he wears a faded grey-blue wool hood-and-cowl wrapped around his neck and shoulders, a brown coarse wool tunic belted with plain leather, and a rolled bedroll bundle tied with leather straps slung across his back, its strap crossing his chest., sitting on the near side, seen partly from behind
- VANI: a big broad-shouldered woman in her early thirties, the tallest and heaviest of the group, with a square jaw, wide cheekbones, wind-chapped ruddy skin with freckles, a nose once broken, a thin old scar cutting through her left eyebrow, and short, roughly cropped dark-blond hair; she wears a rust-red quilted padded soldier's coat laced at the front, under a scuffed dark leather jerkin, a heavy straight-backed single-edged long knife in a plain leather scabbard on her left hip, and a leather purse divided into two separate pouches on her belt., sitting nearest the dark with the long knife across her knees
- MONK: a thin, tall, slightly stooped man of about fifty, with a long gaunt face, a high hooked nose, deep-set pale grey eyes, a shaved head with grey stubble growing back, grey stubble on his jaw and hollow cheeks; he wears a coarse undyed grey-brown wool monk's habit with the hood down on his shoulders and a plain hemp rope belt, a long black cord tied with many knots of different sizes wound around his left wrist and forearm, and a cloth pouch at his belt from which a small stone mortar and wooden pestle show; his fingertips are stained green-brown by herbs., sitting upright, working the knots of his cord
- KID: an ordinary fourteen-year-old boy, small and thin for his age, with a narrow freckled face, a pointed chin, large wary hazel eyes, messy unevenly cut dirty red-brown hair and a small chipped front tooth; he wears a patched mustard-yellow wool coat far too big for him with sleeves hanging past his hands, a buttoned linen shirt underneath, a rope for a belt, patched wool hose and worn leather shoes, with a small iron awl tucked in the rope belt; one hand is often pressed flat against his chest, where something is hidden. Fully and decently clothed., curled up between the big woman and the fire
Faces are only a few rough strokes. Around them a deep dirty darkness of green, violet and brown, heather and one low boulder in silhouette; smoke rising as one continuous soft mass. The right 40% is almost dark: faint ground and night sky, low detail.
```

#### 5.2.6 `scene_campfire_rock`（P1）

- 内容：第二夜：巨石下的火，四人，一人站在火光边上。
- 原图 1536×1024，居中裁切。裁成 1536×864，交付 1920×1080，不透明。
- 风格参考：通过的定样 scene_ferry、scene_inn。人物参考：图中出现的人用其立绘基准图。

```
[STYLE2]
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.

[AVOID2]
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[SCENE2]
Wide landscape composition, eye-level view, as if standing at the roadside. Keep every figure, every face, the brightest light and every key object inside the left 55% of the image. The right 40% of the image is a quiet, darker, low-detail area of sky, water, ground, wall or shadow, with no faces and no bright light, because an interface panel will cover it. Leave about 8% calm margin at the top and the bottom. Large areas of water, cloud, fire, mist and grass are painted as whole, continuous masses, not broken into small pieces. Figures are small, under 40% of the image height, readable by body shape, clothing colour and the objects they carry.

[THIS IMAGE]
Night. A campfire built in the shelter of a huge dark boulder at left, the firelight thrown up across the rough rock face in muted ochre-orange. Four travellers sit close to the fire, small in the frame, faces only rough strokes:
- YOU: a man in his early forties, medium height and lean, with a long narrow weathered face, hollow cheeks, heavy eyelids over pale grey-blue eyes, short untidy ash-brown hair greying at the temples, and a short grey-flecked beard; he wears a faded grey-blue wool hood-and-cowl wrapped around his neck and shoulders, a brown coarse wool tunic belted with plain leather, and a rolled bedroll bundle tied with leather straps slung across his back, its strap crossing his chest.
- VANI: a big broad-shouldered woman in her early thirties, the tallest and heaviest of the group, with a square jaw, wide cheekbones, wind-chapped ruddy skin with freckles, a nose once broken, a thin old scar cutting through her left eyebrow, and short, roughly cropped dark-blond hair; she wears a rust-red quilted padded soldier's coat laced at the front, under a scuffed dark leather jerkin, a heavy straight-backed single-edged long knife in a plain leather scabbard on her left hip, and a leather purse divided into two separate pouches on her belt.
- MONK: a thin, tall, slightly stooped man of about fifty, with a long gaunt face, a high hooked nose, deep-set pale grey eyes, a shaved head with grey stubble growing back, grey stubble on his jaw and hollow cheeks; he wears a coarse undyed grey-brown wool monk's habit with the hood down on his shoulders and a plain hemp rope belt, a long black cord tied with many knots of different sizes wound around his left wrist and forearm, and a cloth pouch at his belt from which a small stone mortar and wooden pestle show; his fingertips are stained green-brown by herbs., standing a little apart at the edge of the light
- KID: an ordinary fourteen-year-old boy, small and thin for his age, with a narrow freckled face, a pointed chin, large wary hazel eyes, messy unevenly cut dirty red-brown hair and a small chipped front tooth; he wears a patched mustard-yellow wool coat far too big for him with sleeves hanging past his hands, a buttoned linen shirt underneath, a rope for a belt, patched wool hose and worn leather shoes, with a small iron awl tucked in the rope belt; one hand is often pressed flat against his chest, where something is hidden. Fully and decently clothed.
Beyond the boulder a deep dirty darkness of green, violet and brown; smoke and the fire as continuous masses. The right 40% is dark ground and night sky, low detail.
```

#### 5.2.7 `scene_campfire_rock_empty`（P1）

- 内容：第二夜空景：同一块巨石和火，没有人，只有铺盖卷和布袋。
- 原图 1536×1024，居中裁切。构图、视角、石头和火的位置与 scene_campfire_rock 完全一致，只是没有人。以 scene_campfire_rock 作参考图。裁成 1536×864，交付 1920×1080，不透明。
- 风格参考：通过的定样 scene_ferry、scene_inn。人物参考：图中出现的人用其立绘基准图。

```
[STYLE2]
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.

[AVOID2]
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[SCENE2]
Wide landscape composition, eye-level view, as if standing at the roadside. Keep every figure, every face, the brightest light and every key object inside the left 55% of the image. The right 40% of the image is a quiet, darker, low-detail area of sky, water, ground, wall or shadow, with no faces and no bright light, because an interface panel will cover it. Leave about 8% calm margin at the top and the bottom. Large areas of water, cloud, fire, mist and grass are painted as whole, continuous masses, not broken into small pieces. Figures are small, under 40% of the image height, readable by body shape, clothing colour and the objects they carry.

[THIS IMAGE]
Exactly the same place, viewpoint and composition as the reference image: the campfire in the shelter of a huge dark boulder at left, the firelight thrown across the rock face in muted ochre-orange. Nobody is there. By the fire lie a rolled bedroll tied with leather straps and a dark cloth sack. Smoke and fire as continuous masses. Deep dirty darkness of green, violet and brown beyond. The right 40% is dark ground and night sky, low detail.
```

#### 5.2.8 `scene_morning`（P1）

- 内容：第一天清晨：路边，货郎站着递出一个小木盒。
- 原图 1536×1024，居中裁切。裁成 1536×864，交付 1920×1080，不透明。
- 风格参考：通过的定样 scene_ferry、scene_inn。人物参考：图中出现的人用其立绘基准图。

```
[STYLE2]
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.

[AVOID2]
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[SCENE2]
Wide landscape composition, eye-level view, as if standing at the roadside. Keep every figure, every face, the brightest light and every key object inside the left 55% of the image. The right 40% of the image is a quiet, darker, low-detail area of sky, water, ground, wall or shadow, with no faces and no bright light, because an interface panel will cover it. Leave about 8% calm margin at the top and the bottom. Large areas of water, cloud, fire, mist and grass are painted as whole, continuous masses, not broken into small pieces. Figures are small, under 40% of the image height, readable by body shape, clothing colour and the objects they carry.

[THIS IMAGE]
Dawn at the edge of a muddy country lane, cold grey-blue light, frost on dead grass and heather. At left-centre a travelling pedlar stands beside a tall wooden carrying frame he has set down, loaded with bundles of cloth, coils of rope and small wooden boxes; he is a lean bearded man in a hooded brown wool cloak and leather boots, holding out a small round wooden salve box. A thin line of smoke rises from last night's dead fire. The one light accent is the first pale light on the wet lane. The sky is one continuous mass of thin cloud and mist. The right 40% is the empty lane and grey fields fading into mist, low detail.
```

#### 5.2.9 `scene_slope`（P0）

- 内容：石坡：一排无字立石，坡顶弓手，妇人跪在石前。
- 原图 1536×1024，居中裁切。裁成 1536×864，交付 1920×1080，不透明。
- 风格参考：通过的定样 scene_ferry、scene_inn。人物参考：图中出现的人用其立绘基准图。

```
[STYLE2]
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.

[AVOID2]
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[SCENE2]
Wide landscape composition, eye-level view, as if standing at the roadside. Keep every figure, every face, the brightest light and every key object inside the left 55% of the image. The right 40% of the image is a quiet, darker, low-detail area of sky, water, ground, wall or shadow, with no faces and no bright light, because an interface panel will cover it. Leave about 8% calm margin at the top and the bottom. Large areas of water, cloud, fire, mist and grass are painted as whole, continuous masses, not broken into small pieces. Figures are small, under 40% of the image height, readable by body shape, clothing colour and the objects they carry.

[THIS IMAGE]
A bleak northern hillside on an overcast afternoon. A narrow stony path climbs from the lower left toward the upper left. Along the slope stands a row of rough upright standing stones of different heights, their faces worn completely smooth and blank, no carving of any kind; the nearest stone catches a pale highlight. At the top of the slope, small dark silhouettes of three archers with longbows against a strip of pale, sickly yellow-grey sky. Halfway up, a tiny woman in a dark shawl kneels before one of the stones. Wind-bent grass and heather as continuous masses, low cloud as one continuous mass. The right 40% is bare grey slope falling away into fog, low detail.
```

#### 5.2.10 `scene_soup`（P1）

- 内容：汤摊：河边木板棚，三脚架吊铁锅，长凳上坐着等船的人。
- 原图 1536×1024，居中裁切。裁成 1536×864，交付 1920×1080，不透明。
- 风格参考：通过的定样 scene_ferry、scene_inn。人物参考：图中出现的人用其立绘基准图。

```
[STYLE2]
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.

[AVOID2]
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[SCENE2]
Wide landscape composition, eye-level view, as if standing at the roadside. Keep every figure, every face, the brightest light and every key object inside the left 55% of the image. The right 40% of the image is a quiet, darker, low-detail area of sky, water, ground, wall or shadow, with no faces and no bright light, because an interface panel will cover it. Leave about 8% calm margin at the top and the bottom. Large areas of water, cloud, fire, mist and grass are painted as whole, continuous masses, not broken into small pieces. Figures are small, under 40% of the image height, readable by body shape, clothing colour and the objects they carry.

[THIS IMAGE]
Early morning on a northern riverbank near a ferry landing. At left-centre, a poor soup stall: a lean-to of rough planks with a turf roof, an iron cauldron hanging from a tripod over an open fire, thick white steam rising as one continuous mass, a few wooden bowls on a plank. Two or three waiting travellers in hooded wool cloaks sit hunched on a bench with bowls. No banners, no flags, no signs. The one warm accent is the fire under the cauldron, muted ochre. Cold grey-blue light on the river behind, the water as one continuous mass. The right 40% is the misty river and the far bank, low detail.
```

#### 5.2.11 `scene_end_shore`（P0）

- 内容：结尾北岸：阿满站在岸上，渡船刚靠岸，山上破修院。
- 原图 1536×1024，居中裁切。所有过了河、疤脸停手的结尾共用。裁成 1536×864，交付 1920×1080，不透明。
- 风格参考：通过的定样 scene_ferry、scene_inn。人物参考：图中出现的人用其立绘基准图。

```
[STYLE2]
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.

[AVOID2]
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[SCENE2]
Wide landscape composition, eye-level view, as if standing at the roadside. Keep every figure, every face, the brightest light and every key object inside the left 55% of the image. The right 40% of the image is a quiet, darker, low-detail area of sky, water, ground, wall or shadow, with no faces and no bright light, because an interface panel will cover it. Leave about 8% calm margin at the top and the bottom. Large areas of water, cloud, fire, mist and grass are painted as whole, continuous masses, not broken into small pieces. Figures are small, under 40% of the image height, readable by body shape, clothing colour and the objects they carry.

[THIS IMAGE]
Early morning on the north bank of a wide river, cold pale light. At left, a muddy landing where the heavy flat ferry barge has just pulled in, ropes slack in the water. On the bank stands an old woman, waiting, hands folded, small in the frame: AMAN: an old woman in her seventies with a long face and deep lines like her late brother, white hair wrapped in a white linen head-cloth, a very straight back, a plain dark wool cloak, and a calm, hard, attentive gaze.. Behind her a low dry-stone wall and, on a hill, the broken grey stone walls of a ruined monastery with one plain round-arched doorway and a squat square bell tower without a roof; no gate tower, no upturned eaves, no inscriptions. Cold grey-blue light on the water and wet mud. Mist over the river as one continuous mass. The right 40% is river mist and pale water, low detail.
```

#### 5.2.12 `scene_end_held`（P1）

- 内容：结尾·制住：南岸码头，疤脸被按在船板上，锤子踢开，远处北岸山上小小的阿满。
- 原图 1536×1024，居中裁切。裁成 1536×864，交付 1920×1080，不透明。
- 风格参考：通过的定样 scene_ferry、scene_inn。人物参考：图中出现的人用其立绘基准图。

```
[STYLE2]
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.

[AVOID2]
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[SCENE2]
Wide landscape composition, eye-level view, as if standing at the roadside. Keep every figure, every face, the brightest light and every key object inside the left 55% of the image. The right 40% of the image is a quiet, darker, low-detail area of sky, water, ground, wall or shadow, with no faces and no bright light, because an interface panel will cover it. Leave about 8% calm margin at the top and the bottom. Large areas of water, cloud, fire, mist and grass are painted as whole, continuous masses, not broken into small pieces. Figures are small, under 40% of the image height, readable by body shape, clothing colour and the objects they carry.

[THIS IMAGE]
Grey dusk at the south bank. At left, the heavy flat ferry barge moored at a plank jetty. On its deck, seen from a little distance, a heavyset man in a tar-blackened coat is pinned face-down by another kneeling man pressing on his shoulders; the iron sledgehammer lies kicked away at the edge of the deck. The pinned man: SCAR: a heavyset ferryman in his mid-thirties, with a thick neck, a broad flat face, close-cropped dark hair, wind-reddened skin, stubble, and small pale watchful eyes that seem to be counting the people in front of him; a long pale scar runs from his right temple diagonally across his right cheek to the jaw; he wears a tar-blackened canvas oilcloth coat over a sleeveless leather vest, his thick forearms bare, and carries a heavy iron sledgehammer.. Across the water, very small on the far hill, the upright figure of an old woman in a pale head-cloth stands watching. The river is one continuous mass of dark green-grey water with a cold band of light. The right 40% is open dark water and the far bank in mist, low detail.
```

#### 5.2.13 `scene_end_sail`（P1）

- 内容：结尾·独航：雾里疤脸独自撑船离开，近处空码头。
- 原图 1536×1024，居中裁切。裁成 1536×864，交付 1920×1080，不透明。
- 风格参考：通过的定样 scene_ferry、scene_inn。人物参考：图中出现的人用其立绘基准图。

```
[STYLE2]
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.

[AVOID2]
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[SCENE2]
Wide landscape composition, eye-level view, as if standing at the roadside. Keep every figure, every face, the brightest light and every key object inside the left 55% of the image. The right 40% of the image is a quiet, darker, low-detail area of sky, water, ground, wall or shadow, with no faces and no bright light, because an interface panel will cover it. Leave about 8% calm margin at the top and the bottom. Large areas of water, cloud, fire, mist and grass are painted as whole, continuous masses, not broken into small pieces. Figures are small, under 40% of the image height, readable by body shape, clothing colour and the objects they carry.

[THIS IMAGE]
A misty grey morning on a wide river. In the foreground at lower left, an empty plank jetty with a slack mooring rope trailing into the water. In the middle distance, left of centre, the heavy flat ferry barge moves away, poled by one man alone, his back to the viewer, leaning on a long pole: SCAR: a heavyset ferryman in his mid-thirties, with a thick neck, a broad flat face, close-cropped dark hair, wind-reddened skin, stubble, and small pale watchful eyes that seem to be counting the people in front of him; a long pale scar runs from his right temple diagonally across his right cheek to the jaw; he wears a tar-blackened canvas oilcloth coat over a sleeveless leather vest, his thick forearms bare, and carries a heavy iron sledgehammer.. Reeds along the near bank. Water and mist as continuous masses. The right 40% is open grey water and mist, low detail.
```

#### 5.2.14 `scene_end_night`（P1）

- 内容：结尾·没过河：夜，南岸空码头和渡船，对岸一点灯火。
- 原图 1536×1024，居中裁切。裁成 1536×864，交付 1920×1080，不透明。
- 风格参考：通过的定样 scene_ferry、scene_inn。人物参考：图中出现的人用其立绘基准图。

```
[STYLE2]
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.

[AVOID2]
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[SCENE2]
Wide landscape composition, eye-level view, as if standing at the roadside. Keep every figure, every face, the brightest light and every key object inside the left 55% of the image. The right 40% of the image is a quiet, darker, low-detail area of sky, water, ground, wall or shadow, with no faces and no bright light, because an interface panel will cover it. Leave about 8% calm margin at the top and the bottom. Large areas of water, cloud, fire, mist and grass are painted as whole, continuous masses, not broken into small pieces. Figures are small, under 40% of the image height, readable by body shape, clothing colour and the objects they carry.

[THIS IMAGE]
Night at a wide river, seen from the south bank. At left, an empty plank jetty and the moored ferry barge, dark and still, nobody on it. Across the water on the far bank, a few small warm lamp lights, muted ochre points, reflected as broken streaks on the black water; the water is one continuous mass. Low cloud overhead, deep dirty darkness of green, violet and brown. The right 40% is black water and night sky, low detail.
```

#### 5.2.15 `scene_end_deck`（P1）

- 内容：结尾·疤脸死了：渡船板上一个人仰躺不动，锤子在一旁。
- 原图 1536×1024，居中裁切。裁成 1536×864，交付 1920×1080，不透明。
- 风格参考：通过的定样 scene_ferry、scene_inn。人物参考：图中出现的人用其立绘基准图。

```
[STYLE2]
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.

[AVOID2]
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[SCENE2]
Wide landscape composition, eye-level view, as if standing at the roadside. Keep every figure, every face, the brightest light and every key object inside the left 55% of the image. The right 40% of the image is a quiet, darker, low-detail area of sky, water, ground, wall or shadow, with no faces and no bright light, because an interface panel will cover it. Leave about 8% calm margin at the top and the bottom. Large areas of water, cloud, fire, mist and grass are painted as whole, continuous masses, not broken into small pieces. Figures are small, under 40% of the image height, readable by body shape, clothing colour and the objects they carry.

[THIS IMAGE]
Grey dusk. The heavy flat ferry barge is moored at a plank jetty at left. On its deck, seen from a distance, a heavyset man in a tar-blackened coat lies still on his back, small in the frame, face not visible; the iron sledgehammer lies apart from him on the planks. A dark stain on the wet wood, not graphic. No other people. A cold grey band of light on the water beside the barge; the river is one continuous mass. The right 40% is dark open water and fog, low detail.
```

### 5.3 图标

#### 5.3.1 `icon_knot`（P1）

- 内容：绳结账：一段打满结的黑粗绳。
- 原图 1024×1024，不裁，交付 128×128，透明。
- 风格参考：通过的定样 icon_coin。

```
[STYLE2]
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.

[AVOID2]
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[ICON2]
A single object, centred, filling about 70% of a square canvas, seen slightly from above, painted with the same broad loose impasto strokes as a full painting (strokes large relative to the object, not finely rendered). One key light from the upper left. Transparent background if possible, otherwise a flat plain #808080 grey background. Nothing else in the image.

[THIS IMAGE]
A short length of thick black cord tied with a row of five knots of different sizes, loosely curled in an S shape, the frayed ends showing, a cold grey-green highlight along its top. Painted in a few broad strokes, not finely rendered fibres.
```

#### 5.3.2 `icon_weight`（P1）

- 内容：秤砣：铁铸钟形秤锤，顶上一个环，底沿磕掉一角，正面朝向观者。
- 原图 1024×1024，不裁，交付 128×128，透明。
- 风格参考：通过的定样 icon_coin。

```
[STYLE2]
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.

[AVOID2]
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[ICON2]
A single object, centred, filling about 70% of a square canvas, seen slightly from above, painted with the same broad loose impasto strokes as a full painting (strokes large relative to the object, not finely rendered). One key light from the upper left. Transparent background if possible, otherwise a flat plain #808080 grey background. Nothing else in the image.

[THIS IMAGE]
One old cast-iron steelyard counterweight: a heavy pear-shaped or bell-shaped weight with a small iron ring on top, one corner of its base clearly chipped off and facing the viewer, its surface completely blank with no marks, dark rusty iron with one warm ochre highlight. Painted in a few broad strokes.
```

#### 5.3.3 `icon_pact`（P1）

- 内容：约定：火光里两只握着的手。
- 原图 1024×1024，不裁，交付 128×128，透明。
- 风格参考：通过的定样 icon_coin。

```
[STYLE2]
Painted in one consistent manner: loose, broad, confident impasto oil painting on coarse canvas. Large flat brush and palette-knife strokes, the smallest stroke no narrower than about one sixtieth of the image's short side; forms simplified into a few big planes, a face built from roughly six to twelve distinct patches of colour; strokes follow the form and vary in length and direction. Expressionist distortion of shape and colour, used to characterise people. Dirty, restrained colour: shadows mixed from deep green, violet and brown, never pure black; midtones of mud grey, moss grey, ochre and slate; saturation kept low everywhere except one small glaring accent. One single key light from one side, coloured shadows, no glow. Edges lost in the shadows, only one or two sharp edges at the focal point. Bold omission: unimportant areas left as a few big strokes.

[AVOID2]
Avoid: fine detailed realism, individual hair strands, skin pores, fabric weave texture; smooth digital airbrush; anime or manga faces (big eyes, tiny nose, pointed chin, glossy highlights); cel shading; 3D render; photograph; photo with an oil-paint filter; watercolour; pixel art; flat vector; clean line art; regular rows of identical zigzag, sawtooth or fish-scale strokes; neon or oversaturated sunset orange and red; rim light, bloom, lens flare, glow. Avoid any East Asian or Chinese cultural markers: square-holed coins, topknots or long hair tied up on men, crossed-collar wrap robes with wide sleeves, wrist and shin bindings, straw sandals, broad curved sabres or wuxia sword poses, hanging cloth shop banners, pagoda or city-gate towers, upturned eaves and roof tiles, squatting street vendors with clay jars. Also avoid fairy-tale villages, knights in plate armour, heraldry, Viking-film costumes and horned helmets, Gothic cathedrals, pirates. No border, no frame, no signature, no watermark.

[NOTEXT]
Absolutely no text anywhere in the image: no letters, no numbers, no runes, no symbols, no glyph-like strokes, no inscriptions, no carvings that look like writing, no seals, no heraldry, no logos. Every sign, paper, stone, board, scale beam and coin is completely blank.

[ICON2]
A single object, centred, filling about 70% of a square canvas, seen slightly from above, painted with the same broad loose impasto strokes as a full painting (strokes large relative to the object, not finely rendered). One key light from the upper left. Transparent background if possible, otherwise a flat plain #808080 grey background. Nothing else in the image.

[THIS IMAGE]
Two rough, weathered hands clasped firmly in a handshake, seen close, lit from below by muted ochre-orange firelight, the wrists disappearing into shadow and plain wool sleeves. No rings, no bracelets, no bindings. Painted in a few broad strokes.
```
