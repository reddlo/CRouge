# 各线试做的新零件

物品线、功能系统线把自己试过的新零件写成 `ext/<线名>.py`，说明写在 `data/parts/req-<线名>.json`。
`heavy` 一加载就自动读这里的全部 `.py`（`_` 开头的不读），入库检查跟着认得。写法见 `heavy/ext.py` 顶上的注释。

规则引擎线把零件正式收进 `heavy/` 和 GDScript、并进 `data/parts/*.json`，两边核对过以后从这里删掉。
