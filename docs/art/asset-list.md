# 画面版素材清单

> 给程序和出图的人一起用。id 就是文件名（不含扩展名），小写英文加下划线。
> 风格、尺寸细则、验收标准见 [style-guide.md](style-guide.md)；每张图的提示词见 [prompts-v2.md](prompts-v2.md)（2026-12-24 起的重画；旧的 prompts.md 只留作对照）。
> 2026-12-24 重画：去掉中式、统一画风（style-guide 第 2、5 节），立绘按状态分张（第 4.3、6.4 节）。下表「处理」一栏写明每张保留、修改还是重画。主人已选定画风（style-guide 第 5 节）；scene_ferry、scene_inn 已通过，其余照 prompts-v2.md 出图，逐张验收用 review-checklist.md。
> 依据：文字版 `data/tp/lines.json` 的实际流程（序 → 驿站 → 路上/泥沟 → 第一夜 → 清晨 → 石坡 → 第二夜 → 汤摊 → 渡口 → 结尾）。

## 约定

- 图一律 PNG（sRGB，8 位）。音频一律 WAV（44.1 kHz，16 位，单声道），程序侧直接播放。
- 程序读文件时按 id 找；P1 缺图时按「缺了用什么顶」一栏回退，不要报错。
- 场景图铺满整屏（16:9），右侧约四成（1920 宽下 x ≥ 1170）会被对白长条盖住，见 style-guide 第 4 节。
- 生成原图尺寸（imagegen 只出 1536×1024 / 1024×1536 / 1024×1024）与交付尺寸不同，裁切和缩放办法见 style-guide 第 4.4 节。原图不进仓库。

## 1. 图

### 1.1 场景 `visual/assets/art/scenes`

| id | 尺寸 | 透明 | 用在哪里 | 优先级 | 缺了用什么顶 | 处理 |
|---|---|---|---|---|---|---|
| `title_bg` | 1920×1080 | 否 | 标题画面、开局菜单、见过的结尾 | P0 | — | 重画 |
| `scene_inn` | 1920×1080 | 否 | 序（`pro.*`）、驿站全部段落（`inn.*`） | P0 | — | 已通过（v4-scene/scene_inn） |
| `scene_road` | 1920×1080 | 否 | 午后歇脚（`road.*`、`tell.*`）、泥沟战斗与余波（`ditch.*`） | P0 | — | 重画 |
| `scene_ditch` | 1920×1080 | 否 | 无路牌的泥沟岔口，战斗与余波（`ditch.*`） | P1 | `scene_road` | 重画 |
| `scene_campfire` | 1920×1080 | 否 | 第一夜、第二夜篝火（`n1.*`、`n2.*`、`talk.*`、约定、劝说） | P0 | — | 重画 |
| `scene_slope` | 1920×1080 | 否 | 石坡：坡下田家儿子、战斗、妇人认坟、余波（`slope.*`） | P0 | — | 重画 |
| `scene_ferry` | 1920×1080 | 否 | 渡口战斗、开口、余波（`ferry.*`） | P0 | — | 已通过（v4-scene/scene_ferry_2） |
| `scene_end_shore` | 1920×1080 | 否 | 结尾：船靠北岸、阿满、疤脸三种下场、话不齐、结尾清单（`end.*`、`sum.*`） | P0 | — | 重画 |
| `scene_backroom` | 1920×1080 | 否 | 序：老秤床前教话（`pro.1`、`pro.2`） | P1 | `scene_inn` | 重画 |
| `scene_morning` | 1920×1080 | 否 | 第一天清晨：买药、货郎（`m1.*`、`peddler.*`、`med.*`） | P1 | `scene_road` | 重画 |
| `scene_campfire_rock` | 1920×1080 | 否 | 第二夜（「火生在一块大石头后面」） | P1 | `scene_campfire` | 重画 |
| `scene_soup` | 1920×1080 | 否 | 第三天清晨汤摊（`m2.*`） | P1 | `scene_ferry` | 重画 |
| `scene_end_night` | 1920×1080 | 否 | 结尾：天黑了没过河（`end.nocross`、`ending.title.retreat`） | P1 | `scene_ferry` 压暗 | 重画 |
| `scene_end_deck` | 1920×1080 | 否 | 结尾：疤脸死在船板上（`end.dead*`） | P1 | `scene_end_shore` 压暗 | 重画 |
| `scene_end_held` | 1920×1080 | 否 | 疤脸被按在南岸船板上，阿满隔河问 | P1 | — | 重画 |
| `scene_end_sail` | 1920×1080 | 否 | 疤脸独自撑船离去（`stop_leave`） | P1 | — | 重画 |
| `scene_campfire_rock_empty` | 1920×1080 | 否 | 同伴离队后的篝火空景 | P1 | — | 重画 |

### 1.2 立绘 `visual/assets/art/portraits`

每个人每个状态一张，全部重画（旧的 9 张 `portrait_<谁>.png` 在新图到齐后删除，过渡期程序可以拿它兜底）。不透明，背景是画出来的暗色底。哪句用哪张见 `data/visual/portrait_moods.json`，接入办法见 [portrait-integration.md](portrait-integration.md)。

| id | 尺寸 | 透明 | 谁 / 状态 | 优先级 | 缺了用什么顶 | 处理 |
|---|---|---|---|---|---|---|
| `portrait_you_normal` | 768×960 | 否 | 你 / 平常 | P0 | —（基准图） | 重画 |
| `portrait_you_wary` | 768×960 | 否 | 你 / 起疑 | P0 | `portrait_you_normal` | 重画 |
| `portrait_you_guilty` | 768×960 | 否 | 你 / 心虚 | P0 | `portrait_you_normal` | 重画 |
| `portrait_you_hard` | 768×960 | 否 | 你 / 强硬 | P0 | `portrait_you_normal` | 重画 |
| `portrait_you_hurt` | 768×960 | 否 | 你 / 带伤 | P0 | `portrait_you_normal` | 重画 |
| `portrait_you_down` | 768×960 | 否 | 你 / 倒下 | P0 | `portrait_you_normal` | 重画 |
| `portrait_vani_normal` | 768×960 | 否 | 瓦妮 / 平常 | P0 | —（基准图） | 重画 |
| `portrait_vani_wary` | 768×960 | 否 | 瓦妮 / 起疑 | P0 | `portrait_vani_normal` | 重画 |
| `portrait_vani_shaken` | 768×960 | 否 | 瓦妮 / 动摇 | P0 | `portrait_vani_normal` | 重画 |
| `portrait_vani_hard` | 768×960 | 否 | 瓦妮 / 强硬 | P0 | `portrait_vani_normal` | 重画 |
| `portrait_vani_hurt` | 768×960 | 否 | 瓦妮 / 带伤 | P0 | `portrait_vani_normal` | 重画 |
| `portrait_vani_down` | 768×960 | 否 | 瓦妮 / 倒下 | P0 | `portrait_vani_normal` | 重画 |
| `portrait_monk_normal` | 768×960 | 否 | 修士 / 平常 | P0 | —（基准图） | 重画 |
| `portrait_monk_wary` | 768×960 | 否 | 修士 / 起疑 | P0 | `portrait_monk_normal` | 重画 |
| `portrait_monk_shaken` | 768×960 | 否 | 修士 / 动摇 | P0 | `portrait_monk_normal` | 重画 |
| `portrait_monk_hard` | 768×960 | 否 | 修士 / 强硬 | P0 | `portrait_monk_normal` | 重画 |
| `portrait_monk_hurt` | 768×960 | 否 | 修士 / 带伤 | P0 | `portrait_monk_normal` | 重画 |
| `portrait_monk_down` | 768×960 | 否 | 修士 / 倒下 | P0 | `portrait_monk_normal` | 重画 |
| `portrait_kid_normal` | 768×960 | 否 | 小柯 / 平常 | P0 | —（基准图） | 重画 |
| `portrait_kid_wary` | 768×960 | 否 | 小柯 / 起疑 | P0 | `portrait_kid_normal` | 重画 |
| `portrait_kid_shaken` | 768×960 | 否 | 小柯 / 动摇 | P0 | `portrait_kid_normal` | 重画 |
| `portrait_kid_hard` | 768×960 | 否 | 小柯 / 强硬 | P0 | `portrait_kid_normal` | 重画 |
| `portrait_kid_hurt` | 768×960 | 否 | 小柯 / 带伤 | P0 | `portrait_kid_normal` | 重画 |
| `portrait_kid_down` | 768×960 | 否 | 小柯 / 倒下 | P0 | `portrait_kid_normal` | 重画 |
| `portrait_scar_press` | 768×960 | 否 | 疤脸 / 压人 | P0 | —（基准图） | 重画 |
| `portrait_scar_struck` | 768×960 | 否 | 疤脸 / 被说中 | P0 | `portrait_scar_press` | 重画 |
| `portrait_scar_stopped` | 768×960 | 否 | 疤脸 / 停手 | P0 | `portrait_scar_press` | 重画 |
| `portrait_scar_held` | 768×960 | 否 | 疤脸 / 受制 | P0 | `portrait_scar_press` | 重画 |
| `portrait_innkeeper_normal` | 768×960 | 否 | 老板娘 / 平常 | P1 | —（基准图） | 重画 |
| `portrait_innkeeper_rueful` | 768×960 | 否 | 老板娘 / 感伤 | P1 | `portrait_innkeeper_normal` | 重画 |
| `portrait_laocheng_dying` | 768×960 | 否 | 老秤 / 闭眼 | P1 | —（基准图） | 重画 |
| `portrait_laocheng_teaching` | 768×960 | 否 | 老秤 / 睁眼教话 | P1 | `portrait_laocheng_dying` | 重画 |
| `portrait_aman_normal` | 768×960 | 否 | 阿满 / 平常 | P1 | —（基准图） | 重画 |
| `portrait_aman_sorrow` | 768×960 | 否 | 阿满 / 落空 | P1 | `portrait_aman_normal` | 重画 |
| `portrait_maqi_normal` | 768×960 | 否 | 麻七 / 平常 | P1 | —（基准图） | 重画 |
| `portrait_maqi_caught` | 768×960 | 否 | 麻七 / 愣住 | P1 | `portrait_maqi_normal` | 重画 |

合计 36 张：P0 28 张（你、瓦妮、修士、小柯各 6，疤脸 4），P1 8 张（老板娘、老秤、阿满、麻七各 2）。

### 1.3 界面 `visual/assets/art/ui`

按钮、边框、卡片外框一律由程序用色板画（StyleBox），不出图。只出程序画不出来的笔触质感。

| id | 尺寸 | 透明 | 用在哪里 | 优先级 | 缺了用什么顶 | 处理 |
|---|---|---|---|---|---|---|
| `ui_panel_bg` | 750×1080 | 否 | 右侧对白长条的底（1280×720 下等比缩放） | P0 | 纯色 `#141316` | 保留（抽象底纹，合第 5 节） |
| `ui_brush_divider` | 660×24 | 是 | 对白里换场、换天的分隔线；约定卡标题下的线 | P1 | 1 像素线 `#5E5A4E` | 保留（抽象底纹，合第 5 节） |
| `ui_option_mark` | 48×48 | 是 | 选项悬停时左边的一笔短划 | P1 | 程序画的 4 像素竖条 `#E8A33D` | 保留（抽象底纹，合第 5 节） |
| `ui_card_bg` | 660×200 | 否 | 约定卡、战后清单条目的底 | P1 | 纯色 `#221F1E` | 保留（抽象底纹，合第 5 节） |
| `icon_coin` | 128×128 | 是 | 右侧栏钱数旁边：一枚无孔无字的锤打铜片 | P1 | 不显示图标 | 重画 |
| `icon_knot` | 128×128 | 是 | 右侧栏账：一段打结的黑绳 | P1 | 不显示图标 | 重画 |
| `icon_weight` | 128×128 | 是 | 秤砣（磕掉一角）出现时 | P1 | 不显示图标 | 重画 |
| `icon_pact` | 128×128 | 是 | 约定卡角上：火光里两只握着的手 | P1 | 不显示图标 | 重画 |

## 2. 声音

全部优先用代码合成（离线生成 WAV 提交进仓库，可重复生成）。合成办法提示见 style-guide 第 8.2 节。时长允许 ±20%。

### 2.1 音效 `visual/assets/audio/sfx`

| id | 时长 | 循环 | 触发时机 | 听感 | 优先级 |
|---|---|---|---|---|---|
| `sfx_line` | 0.06 s | 否 | 对白长条里新出现一行 | 极轻的纸面擦一下，几乎听不见；连续出十行也不烦 | P0 |
| `sfx_option_hover` | 0.04 s | 否 | 鼠标移到选项上 | 很低很短的木头轻碰 | P0 |
| `sfx_option_select` | 0.15 s | 否 | 点选项、点「继续」 | 指节敲旧木桌一下，闷，不清脆 | P0 |
| `sfx_scene_change` | 0.9 s | 否 | 换场景图（换地点、天亮、入夜） | 一阵低风掠过布帘，起得慢、收得快 | P0 |
| `sfx_pact_trigger` | 1.6 s | 否 | 战斗里约定触发、画面放慢、原话重放时 | 低音慢慢涨起来，像倒着吸的一口气，最后一下收住；不悦耳、不神圣 | P0 |
| `sfx_strike` | 0.35 s | 否 | 狠招落在人身上 | 一记沉闷的钝击，带一点骨头般的干裂，尾巴短 | P0 |
| `sfx_block` | 0.25 s | 否 | 有人挡下 | 铁碰铁，但被布裹着，发闷，带一点金属余振 | P0 |
| `sfx_heal` | 0.6 s | 否 | 修士包扎、敷药 | 布条撕开再勒紧，轻 | P0 |
| `sfx_fall` | 0.7 s | 否 | 有人倒下 | 身子砸进泥里的低闷一声，后面跟几粒碎石 | P0 |
| `sfx_coin` | 0.2 s | 否 | 数铜子、付钱，一枚一声（连数时间隔 0.12 s） | 一枚旧铜子落在木头上，短，偏暗，不叮当 | P0 |
| `sfx_pull` | 0.3 s | 否 | 有人把别人拉开 | 粗布被猛一拽 | P1 |
| `sfx_stab` | 0.2 s | 否 | 小柯捅人 | 短促的一下闷刺，没有金属光彩 | P1 |
| `sfx_knot` | 0.4 s | 否 | 修士打结、解结 | 粗绳勒紧时的吱一声 | P1 |
| `sfx_scar_stop` | 2.5 s | 否 | 渡口四段说齐、疤脸的锤子停在半空 | 先把一切环境声掐断 0.4 s 的静，然后一个很低的长音慢慢浮起来 | P1 |
| `sfx_ending_sting` | 3.0 s | 否 | 结尾清单出现 | 一个低沉的和音，缓缓散掉；好结局和坏结局都用这一个 | P1 |

### 2.2 环境声 `visual/assets/audio/ambience`

| id | 时长 | 循环 | 触发时机 | 听感 | 优先级 |
|---|---|---|---|---|---|
| `amb_fire` | 20 s | 是，首尾无缝 | 两夜篝火全程 | 柴火噼啪，不规则；底下一层很低的火的呼呼声 | P0 |
| `amb_wind` | 20 s | 是 | 路上、泥沟、石坡、清晨 | 野地里的风，忽强忽弱，偏冷，没有鸟叫 | P0 |
| `amb_river` | 20 s | 是 | 渡口、汤摊、结尾 | 宽而缓的河水，近处有水拍船板 | P0 |
| `amb_inn` | 20 s | 是 | 驿站、序 | 室内的低底噪，偶尔木头吱一声、远处一点碗碰碗；不要人声说话 | P1，缺了用 `amb_wind` 降 12 dB |

### 2.3 音乐 `visual/assets/audio/music`

| id | 时长 | 循环 | 触发时机 | 听感 | 优先级 |
|---|---|---|---|---|---|
| `mus_title` | 60 s | 是 | 标题、开局菜单 | 低沉的持续音铺底，偶尔一两下拨弦，不成旋律；冷、脏、有点走调 | P1 |
| `mus_ending` | 45 s | 否 | 结尾段落到结尾清单 | 和 `mus_title` 同一组音，稍亮一点，最后停在一个不完全解决的和音上 | P1 |

## 3. 数量

| | P0 | P1 |
|---|---|---|
| 场景 | 7 | 6 |
| 头像 | 4 | 5 |
| 界面 | 1 | 7 |
| 音效 | 10 | 5 |
| 环境声 | 3 | 1 |
| 音乐 | 0 | 2 |
| **合计** | **25**（图 12、声音 13） | **26**（图 18、声音 8） |
