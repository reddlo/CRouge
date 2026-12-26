"""一行一件声音。peak 是压缩前的峰值 dBFS，limit 是同名发声上限。"""
from typing import NamedTuple


class Cue(NamedTuple):
    key: str
    trigger: str
    material: str
    seconds: float
    peak: int
    takes: int
    limit: int
    group: str

    def stem(self, take: int) -> str:
        return self.key if self.takes == 1 else f"{self.key}-{take}"


BATTLE = [
    Cue("rain", "开战至完", "稠雨砸水和空架，远近两层", 18, -12, 1, 1, "air"),
    Cue("timber", "压力差连续驱动", "长板的低吱呀，偏向沉的一头", 9, -10, 1, 1, "beam"),
    Cue("stress", "压力差或变化加大", "榫缝绷紧，细木刺错开", 7, -10, 1, 1, "beam"),
    Cue("ring", "响", "鼓起的肚皮弹回去", .16, -12, 4, 2, "detail"),
    Cue("answer", "应", "短木舌反弹一下", .13, -14, 3, 2, "detail"),
    Cue("plank", "应，来源为板材", "板底空榫传声", .32, -9, 3, 2, "action"),
    Cue("square", "落方", "平底闷敲，边角慢半步贴实", .34, -6, 4, 3, "hit"),
    Cue("round", "落圆", "圆腹着地，咕噜噜晃稳", .39, -6, 4, 3, "hit"),
    Cue("soft", "落软", "泥团摊开，湿啪叽", .30, -6, 4, 3, "hit"),
    Cue("gas", "落气", "短促吸进一口，窝在板底", .36, -8, 4, 3, "hit"),
    Cue("roll", "移·滚", "木轮越过节疤，越来越快", .38, -9, 3, 2, "action"),
    Cue("push", "移·推", "贴板搓过一截", .24, -10, 3, 2, "action"),
    Cue("split", "移·裂", "纤维从中间撕开", .30, -7, 3, 2, "hit"),
    Cue("join", "移·并", "两块闷在一起", .20, -10, 3, 2, "action"),
    Cue("cross", "移·换", "两件擦肩，外沿相磕", .28, -10, 3, 2, "action"),
    Cue("sink", "减·滚/推/敲/裂", "出板，扑通，水花往回落", .46, -8, 4, 2, "hit"),
    Cue("leak", "减·漏", "针眼放气", .16, -18, 3, 1, "detail"),
    Cue("pop", "减·戳", "绷膜破开，气短一下", .21, -9, 3, 2, "action"),
    Cue("carve", "变", "刻刀削两下", .25, -10, 3, 2, "action"),
    Cue("pin", "钉", "铁头敲入木头，钉尾急停", .32, -7, 3, 2, "hit"),
    Cue("block", "挡", "硬沿顶回一小下", .25, -8, 3, 2, "hit"),
    Cue("stick", "粘", "拉丝再收住", .29, -11, 3, 2, "action"),
    Cue("pour", "灌", "一股水打在空肚里", .39, -10, 4, 2, "action"),
    Cue("overflow", "溢", "水越过沿，分成几绺", .30, -12, 3, 2, "action"),
    Cue("waste", "白流", "几滴漏到远水里", .33, -15, 3, 1, "detail"),
    Cue("drain", "抽", "倒吸见底", .30, -11, 3, 2, "action"),
    Cue("smear", "口·糊", "糊在小口上抹平", .29, -9, 3, 2, "action"),
    Cue("lid", "口·盖", "盖沿一碰，腔声被截住", .22, -8, 3, 2, "hit"),
    Cue("open", "口·敞", "绷开口，木瓣弹开", .32, -10, 3, 2, "action"),
    Cue("peel", "揭", "掀起一角松手", .24, -14, 3, 2, "detail"),
    Cue("notch", "加", "刻一道浅槽", .16, -15, 3, 1, "detail"),
    Cue("store", "攒", "空肚子里添一粒", .21, -13, 3, 2, "detail"),
    Cue("gulp", "吞（减·吞只记分量）", "硬块滚进肚里，闷住", .32, -10, 3, 2, "action"),
    Cue("tip", "倒", "斗口翻过来", .23, -12, 3, 2, "action"),
    Cue("lever", "臂", "板底垫木卡住", .27, -11, 3, 2, "action"),
    Cue("tide", "潮", "水面摺动，浅浪回抽", .50, -14, 3, 1, "detail"),
    Cue("rise", "涨", "水线往上推，气泡攀高", .66, -11, 3, 1, "action"),
    Cue("dip", "沾", "斗沿入水，空腔咕咚", .45, -7, 3, 1, "bucket"),
    Cue("spill", "离", "斗斜了，整斗水摔开", .64, -6, 3, 1, "bucket"),
    Cue("steal", "抢", "额外舀一瓢，向上提", .27, -9, 3, 1, "bucket"),
    Cue("cut", "断", "一格水折回来", .33, -7, 3, 1, "bucket"),
    Cue("one", "声·1", "第一孔，单下，舀满一格", .30, -4, 3, 1, "count"),
    Cue("two", "声·2", "第二孔，双敲，舀满一格", .34, -4, 3, 1, "count"),
    Cue("three", "声·3", "第三孔，两短一实，满斗", .39, -4, 3, 1, "count"),
    Cue("four", "声·4（第四声托付）", "第四孔，三轻一沉", .44, -4, 3, 1, "count"),
    Cue("snap", "崩", "长钉迸出，弹过板边", .60, -5, 4, 2, "bucket"),
    Cue("miss", "没成", "钝头蹭空", .16, -13, 3, 1, "detail"),
    Cue("limit", "到头", "碰到尽头，短闩扣上", .15, -13, 3, 1, "detail"),
    Cue("win", "完·0", "斗满，水顺板流来，小木楔坐实", 1.48, -5, 2, 1, "result"),
    Cue("lose", "完·1", "架子一起垂下，露一声空响", 1.32, -6, 2, 1, "result"),
    Cue("draw", "完·−1", "两头各晃一次，干停", .88, -8, 2, 1, "result"),
]
