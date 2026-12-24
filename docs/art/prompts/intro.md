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
