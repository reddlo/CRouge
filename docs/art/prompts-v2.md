# 重画提示词（第二版）

> 2026-12-24 起的重画以这份为准；旧的 [prompts.md](prompts.md) 只留作对照。规范见 [style-guide.md](style-guide.md) 第 2、4.3、5、6.4、9 节。
> 这一批先交 **定样**（第 3 节，6 张）。定样验收通过后，再出立绘 36 张、场景和标题 17 张、图标的批量提示词。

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

> 旧脸不沿用（主人认为画风不统一、带中式色彩，9 张旧头像全部重画）。下表英文段是锚点，每条提示词原样带上；中文是给验收看的摘要。主色与界面名字颜色一致（style-guide 3.2）。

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

### 2.10 各状态的姿态（批量提示词按这张写；同一人各状态至少改两样：朝向、头、肩、手）

| 谁 | 状态 | 姿态 |
|---|---|---|
| 你 | normal | 三分之二朝右，眼从眉下往上看，头略低略歪，一手攥包袱带 |
| 你 | wary | 正面，身子后撤半步，下巴收紧，眼睛眯着斜看左边 |
| 你 | guilty | 朝左低头，视线落在地上，一手摸后颈 |
| 你 | hard | 正面挺直，直视观者，双手松开垂在身侧 |
| 你 | hurt | 三分之二朝右，弓着身，一手按着缠了布的肋下，布上一小块暗红 |
| 你 | down | 侧躺或靠坐在地上，头歪向一侧，眼半闭，包袱滑落在身边 |
| 瓦妮 | normal | 正面，双臂抱胸，一手搭刀柄，平视 |
| 瓦妮 | wary | 三分之二朝右，侧过肩把刀挪到靠观者的一边，回头盯着观者 |
| 瓦妮 | shaken | 朝左低头，坐着，手肘撑膝，手里攥着钱袋 |
| 瓦妮 | hard | 前倾逼近，正面，一手指着观者，下巴压低 |
| 瓦妮 | hurt | 正面但重心偏，一侧肩膀和上臂缠着渗暗红的布条，咬着牙，一手扶着刀 |
| 瓦妮 | down | 单膝跪地，头垂下，一手撑地，刀落在一边 |
| 修士 | normal | 正侧面朝左，低头看手里的绳结，两手在胸前 |
| 修士 | wary | 三分之二朝右，抬头，眼从上方看观者，手停在绳结上 |
| 修士 | shaken | 正面，闭眼仰起一点，一手抓着胸口的袍子 |
| 修士 | hard | 正面直立，下巴平，双手垂下，绳结那只手握成拳 |
| 修士 | hurt | 朝左，坐着，自己往小臂上缠布，额角一道擦伤 |
| 修士 | down | 向后靠倒，头偏向右，眼半闭，绳结散在膝上 |
| 小柯 | normal | 身体朝右背过去，回头看观者，一手藏袖里按胸口 |
| 小柯 | wary | 正面，往后缩，两手都缩进袖子交叉在胸前，眼往上翻看观者 |
| 小柯 | shaken | 朝左低头，坐着抱膝，下巴抵在膝上，眼往旁边瞟 |
| 小柯 | hard | 三分之二朝右，往前探，下巴抬起，一手握着小铁锥垂在身侧 |
| 小柯 | hurt | 正面，一只小臂缠着干净布条，脸颊擦伤，嘴抿着，装作没事 |
| 小柯 | down | 侧躺蜷着，头枕在自己手臂上，眼闭，身上盖着一件旧外衣（只露头和肩）；不画血 |
| 疤脸 | press | 正面，略仰视，下巴抬，锤柄扛在肩上，眼往下看人 |
| 疤脸 | struck | 三分之二朝左，锤子停在半空，头微侧像在听，眼睛失了焦 |
| 疤脸 | stopped | 朝右低头，锤头杵在地上，两手压在锤柄上 |
| 疤脸 | held | 被压低的角度，侧脸贴近地面方向，一侧肩被一只别人的手按着（只画手），额上一道血痕 |
| 老板娘 | normal | 三分之二朝左，前倾，斜眼看观者，在围裙上擦手 |
| 老板娘 | rueful | 正面，往下看，一手按在墙上（空白欠条的位置，画面外） |
| 老秤 | dying | 躺着，头在枕上，眼闭，一只枯手搭在被沿 |
| 老秤 | teaching | 侧头朝右，眼睁开一线，嘴微张，一只手抬起一点像要抓人衣袖 |
| 阿满 | normal | 正面，笔直，直视，双手交叠 |
| 阿满 | sorrow | 三分之二朝左，往远处看，双手垂下 |
| 麻七 | normal | 三分之二朝右，歪头斜眼，短棍敲手心，似笑非笑 |
| 麻七 | caught | 正面，笑停住，眉头一挑，短棍停在半空 |

## 3. 定样（6 张，先画这 6 张）

### 3.1 `portrait_vani_normal`（定样 1）

原图 1024×1536 → 裁上部 1024×1280 → 768×960，不透明。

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
State: normal. She faces the viewer squarely, shoulders level, chin level, looking straight ahead with a steady, appraising gaze, as if pricing what she sees. Her arms are folded across her chest; her right hand rests on the grip of the long knife at her left hip. The two-pouch purse is visible on her belt. Key light: warm firelight from the left. Background: dark rust brown mottled with green-black.
```

### 3.2 `portrait_vani_hurt`（定样 2，以定样 1 为人物参考图）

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
Same woman as the reference image, same face, same hair, same scar, same clothes. State: hurt, but still standing. Her weight has shifted onto one leg so her shoulders tilt; she faces the viewer but her head is turned a little to her right and slightly lowered, jaw clenched. Her left shoulder and upper arm are bound with a strip of grey linen soaked through with a dark dull red patch the size of a palm; a little dried blood on the binding, nothing more. Her right hand grips the knife grip at her hip for balance; her left arm hangs close to her body. A smear of dirt and a small cut on her cheekbone. Restrained, not gory. Key light: cold grey light from the right. Background: dark rust brown mottled with green-black.
```


### 3.3 `portrait_scar_press`（定样 3）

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
State: pressing. Seen from slightly below, as if the viewer stands lower than him on the riverbank. He faces the viewer, chin raised, looking down along his nose. The sledgehammer's handle rests on his right shoulder, his right hand around it near the head; his left hand hangs loose with the fingers slightly curled. His body fills the frame and feels heavy and close. The scar catches the light. Key light: cold grey-cyan light off water from the left. Background: dark tar-black green mottled with brown.
```

### 3.4 `scene_ferry`（定样 4）

原图 1536×1024 → 居中裁 1536×864 → 1920×1080。构图照旧图：左边码头和渡船，疤脸站在船上，后面两三个船工，低日逆光，远岸有等船的人，右四成是开阔的水。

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
Dusk at a wide, slow northern river under a low grey sky. On the left, a rough jetty of grey weathered planks and thick posts, and one heavy flat-bottomed wooden ferry barge moored by thick tarred ropes. Standing on the barge, facing the viewer, the sledgehammer hanging from one hand: SCAR: a heavyset ferryman in his mid-thirties, with a thick neck, a broad flat face, close-cropped dark hair, wind-reddened skin, stubble, and small pale watchful eyes that seem to be counting the people in front of him; a long pale scar runs from his right temple diagonally across his right cheek to the jaw; he wears a tar-blackened canvas oilcloth coat over a sleeveless leather vest, his thick forearms bare, and carries a heavy iron sledgehammer. Two heavy boatmen in dark oilcloth with long boat hooks stand behind him. The low sun sits behind thick cloud near the horizon at the left: a dull, muted ochre-orange glow, not a vivid sunset, reflected as one broad continuous band on the water; the rest of the water is grey-green and slate, painted in long, uneven, continuous strokes. On the far bank, faint small silhouettes of people waiting, and low turf-roofed huts. Mist lies over the water as one soft continuous mass. The right 40% is open dark water and the far bank in shadow, low detail.
```

### 3.5 `scene_inn`（定样 5）

构图照旧图：左边门洞外挂着枕头招牌、能看到下雨的泥路；中间是钉满空白欠条的墙，老板娘按钉子；桌上一盏灯；右四成是暗的墙和地。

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
Interior of a poor northern roadside inn on a grey wet morning. A low room with a timber-framed wall: dark oak posts and beams with panels of pale clay daub between them. On that wall, left of centre, dozens of small blank scraps of paper and parchment are nailed up in uneven rows, curling and yellowed, every one completely blank. In front of the wall stands the innkeeper, pressing a nail into one blank scrap with her thumb: INNKEEPER: a stout woman in her late forties, with a round flushed face, small shrewd eyes and greying brown hair tucked under a linen kerchief, sleeves rolled up, a stained linen apron over a brown wool dress. On a heavy plank table at left-centre burns a small clay oil lamp, the one warm accent in the room, muted ochre-orange. Through an open plank door at the far left, a wooden signboard hangs from an iron bracket outside, painted only with a simple picture of a pillow; beyond it a muddy lane in the rain and a turf-roofed cottage. Cold grey daylight from the door, dirty green-brown shadows in the corners, a low beam across the top. The right 40% is a dim plank wall, a bench and an earthen floor in shadow, low detail.
```

### 3.6 `icon_coin`（定样 6）

原图 1024×1024 → 128×128，透明。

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
