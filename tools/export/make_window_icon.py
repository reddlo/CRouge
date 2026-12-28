"""窗口和任务栏的图标（assets/icon/handle-window.ico，16 到 64 五档）现在跟 exe 图标一起由 make_icon.py 出（统筹 12-28 定稿「甲」）。
这个入口留着，照旧能跑。

    PYTHONPATH=art/src/items/.scratch/lib py -3 tools/export/make_window_icon.py
"""
from make_icon import main

if __name__ == "__main__":
    main()
