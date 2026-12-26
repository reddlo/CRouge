# 许可清单

游戏里用到的、别人写的东西，和它们的许可。出包时整个目录拷到 exe 旁边。

| 东西 | 用在哪 | 许可 | 全文 |
|---|---|---|---|
| Godot Engine 4.8 | 引擎（exe 本身） | MIT | `Godot-Engine.txt` |
| Godot 打包进去的第三方组件（FreeType、HarfBuzz、ICU、libpng、zlib、Vulkan 加载器等） | 引擎内 | 各自见文件（MIT、BSD、zlib、Apache-2.0、FTL 等） | `Godot-third-party.txt` |
| CRougeCut 字体 | 标题、按钮、物品名 | SIL OFL 1.1（由思源黑体 Source Han Sans 改出，保留字体名 Source 未使用） | `CRougeCut-OFL.txt` |

`Godot-*.txt` 由 `tools/export/licenses.gd` 从引擎自己吐出来，换引擎版本后重跑：

    godot --headless --path . -s res://tools/export/licenses.gd -- <仓库>/LICENSES

## 还没进来、进来时要补的

- 正文字体（思源黑体子集，`assets/font/`）：现在界面正文用系统字体（微软雅黑等），**没有随包发布**，所以不用写许可；改成随包发布时补 OFL 全文。
- 声音（`assets/audio/`）：每个音源的来源和许可，进来一条记一条。
- 任何下载的库、音源、字体：来源网址、作者、许可名、全文。

## 我们自己的东西

美术、文字、代码由本项目制作，不对外授权。AI 参与生成的内容见 `docs/release/owner-todo.md` 的「AI 生成内容披露」。
