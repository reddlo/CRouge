from bench import *
import bench as B
D3 = ["daiqi", "furuan", "zhanzhu"]
def head():
    return [
     combo("1 秒杀 滚蛋厚+压舱厚里耳×2", 3, [I("gundan",1), I("yacangshi",0,m="k09"), I("yacangshi",0,m="k09")]),
     combo("1b 天5 同上厚", 5, [I("gundan",1), I("yacangshi",1,m="k09"), I("yacangshi",1,m="k09"), I("menkan",1), I("gundan",0)]),
     combo("2 单件通吃 实压舱涨口睡衬", 5, [None]*6+[I("yacangshi",2,m="k22",l="c20")]),
     combo("2b 天8 单件沉压舱涨口睡衬石头", 8, [None]*6+[I("yacangshi",3,m="k22",l="c20",q="bierenshitou",since=3)]),
     combo("2c 天5 三件厚压舱涨口睡衬", 5, [I("yacangshi",1,m="k22",l="c20") for _ in range(3)]),
     combo("3 早口+醒衬 吊桶×9", 5, [I("diaotong",1,m="k05",l="c19") for _ in range(9)]),
     combo("3b 天8", 8, [I("diaotong",2,m="k05",l="c19") for _ in range(9)]),
     combo("4 顶针敦实底×9", 5, [I("dingzhen",1,b="d01") for _ in range(9)]),
     combo("4b 天8", 8, [I("dingzhen",2,b="d01") for _ in range(9)]),
     combo("4c 对照 吊桶×9", 5, [I("diaotong",1) for _ in range(9)]),
     combo("5 钟口+带气服软站住 压舱", 5, [I("gundan",1), I("yacangshi",1,m="k20",d=D3), I("yacangshi",1,m="k20",d=D3), I("gundan",0), I("gundan",0)]),
     combo("5b 天3 钟口+带气服软带小", 3, [I("yacangshi",1,m="k20",d=["daiqi","furuan","daixiao"]), I("yacangshi",0,m="k20",d=["daiqi","furuan","daixiao"]), I("gundan",0)]),
     combo("6 瓶塞薄里耳×4 锁对面", 5, [I("gundan",2), I("pingsai",0,m="k09"), I("gundan",2), I("pingsai",0,m="k09"), I("gundan",1), I("pingsai",0,m="k09"), I("gundan",1), I("pingsai",0,m="k09"), I("diaotong",2)]),
     combo("7 合档带进 满衬+早口", 3, [I("shiniezi",1,l="c08",order=["lining","merge"],merge={"mouth":{"part":"k05"}}), I("yacangshi",0), I("gundan",0)]),
    ]
if __name__ == "__main__":
    P = Pool(3, init); init()
    evaluate(head(), P)
