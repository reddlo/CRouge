"""一场压板。run_battle 是唯一入口：读两边阵容，逐拍算到分出胜负。没有随机数，没有小数。

板上的事在 plank.py，水和口在 water.py，这里管次序、连锁、数数和收场。
一拍里的顺序（§2）：
  1 状态到点  2 水面  3 漏气  4 圆块滚  5 接雨  6 接满的响  7 看歪没歪  8 数数  9 收场
"""
from collections import deque

from .actions import ACTIONS, Ev
from .board import Board
from .log import EventLog, NoLog, pile_ref
from .plank import PlankOps
from .rules import GS, POSTURE_NAMES, RULES, load_json
from .triggers import CONDITIONS, TRIGGERS
from .units import build_planks, build_side, link_fronts, order_key
from .water import WaterOps

TIE_NAMES = load_json("tie_names.json")["names"]   # 英文名 → 原来的中文名：重量一样谁先手，照改名以前比
LONG = 1_000_000                               # 比任何一场都长的拍数
LEAD_FROM, LEAD_TO = 80, 120                   # 统计用：第 8 到 12 秒谁领先。不影响胜负


class Result:
    """一场的结果。winner：0 我，1 对面，-1 平。"""
    __slots__ = ("winner", "reason", "ticks", "events", "breaks", "calls", "lead", "diffs",
                 "pressure", "rings", "board")

    def __init__(self, battle):
        self.winner, self.reason, self.ticks = battle.winner, battle.reason, battle.t
        self.events = battle.log.events
        self.breaks = battle.breaks            # 每次数断时，已经数到第几声
        self.calls = battle.calls_log          # (拍, 边, 第几声)
        self.lead = battle.lead                # 第 80 到 120 拍的压力差之和，正数是我领先
        self.diffs = battle.diffs              # 每拍末的压力差（只在 trace 时记）
        self.pressure = battle.board.pressures()
        self.rings = [[(u.c.id, u.rings) for u in side] for side in battle.units]
        self.board = battle.board


RAMP_UNIT = 600


class Battle(PlankOps, WaterOps):
    def __init__(self, me, foe, line, catalog, rules=RULES, nails=0, log=False, trace=False,
                 call_ticks=None):
        self.rules, self.catalog = rules, catalog
        self.line = line                       # 离水值
        self.log = EventLog() if log else NoLog()
        self.units = [build_side(0, me, catalog, rules), build_side(1, foe, catalog, rules)]
        link_fronts(*self.units)
        self.planks = [build_planks(0, me, catalog, rules), build_planks(1, foe, catalog, rules)]
        # 找「沿」用：物品和板材按格排，同格物品在前
        self.guards = [sorted(self.units[s] + self.planks[s], key=lambda u: order_key(u, 0)) for s in (0, 1)]
        self.board = Board([list(me.get("arms", rules.arms)), list(foe.get("arms", rules.arms))])
        self.setups = (me, foe)
        self.need = [me.get("calls_need", rules.calls_need), foe.get("calls_need", rules.calls_need)]
        self.call_ticks = call_ticks or rules.call_ticks
        # 一边阵容里写了 call_ticks 就盖过整场的，只管这边沾水时数得多快（§19）
        self.side_ticks = [me.get("call_ticks") or self.call_ticks, foe.get("call_ticks") or self.call_ticks]
        # 每桶最短时间（§13）：一桶按 RAMP_UNIT 份记；开关或阵容改了一声几拍的，逐桶秒数按同样比例放慢或加快
        self.ramp_side = [bool(rules.call_ramp)] * 2
        self.ramp_pct = [t * 100 // max(1, rules.call_ticks) for t in self.side_ticks]
        for side in (0, 1):
            if self.ramp_side[side]:
                self.side_ticks[side] = RAMP_UNIT
        self.t = 0
        self.next_due = LONG                   # 最早到点的状态是哪一拍
        self.rained = 0                        # 雨已经算到第几拍
        self.chain_id = self.chain = self.layer = 0
        self.cause = -1
        self.out = []                          # 这一下里发生的事，等着别人响应
        self.first = 0                         # 这一拍谁先手
        self._tie = None                       # 压力一样大时谁先手（按两边架子算一次）
        self.posture = 0                       # 1 我低，-1 我高，0 平
        self.tilt_run = 0
        self.shift, self.rise = 0, 0
        self.water_line = line
        self.touching, self.streak, self.called = -1, 0, 0
        self.nails, self.popped = nails, 0
        self.breaks, self.calls_log, self.lead = [], [], 0
        self.diffs = [] if trace else None
        self.winner, self.reason = None, ""
        self.last_press = (0, 0)
        self.borrowed = False                  # 正在替别人做（套着的、照做的）
        self.flips = 0
        self.drowned = [0, 0]                  # 这一场每边掉进水里的总分量，捞从这里扣
        self.flags = [set(), set()]            # 每边定下的性子：gas_keep、fish_any
        self.lift = [0, 0]                     # 这一边要沾水得多压出离水线的百分之几
        self.pins = [[-1, -1, -1], [-1, -1, -1]]   # 按住到第几拍（-1 是没按）
        self.nest = 0                          # 照做、抖、催套了几层
        self.ringing = None
        self.rushed = [0, 0]                   # 每边这一场被抢了几拍
        self.banked = [0, 0]                   # 每边已经装满、锁住的桶数（第四轮试玩：装满的桶不会丢）
        self.dry_until = [0, 0]                # 每边到第几拍以前装不进水
        self.counted = False                   # 这一拍的 step_count 数过没有（装水日志的 done）
        self.announced = [0, 0]                # 每边已经喊过几声（多装补满的桶先锁住，声等下一拍再喊）
        self.rain_by = ""                      # 雨停时水一样多、看重量判的写「重」
        self.shields = []                      # 护着的块：(边, 段, 形状, 多少, 到第几拍)
        self.free_call = [max((x.free_call for x in us), default=0) for us in self.units]
        self.free_used = [False, False]
        self.gaps = [max(0, d["cells"] - sum(u.c.cells for u in us)) for d, us in zip((me, foe), self.units)]
        # 排队次序：最里一格小的先；同一格先手方先（§2.2）
        both = self.units[0] + self.units[1]
        self.order = [sorted(both + self.planks[0] + self.planks[1], key=lambda u: order_key(u, f)) for f in (0, 1)]
        self.rainy = [u for u in both if u.c.cap > 0]
        self.listen = [self._listeners(f) for f in (0, 1)]

    def _listeners(self, first):
        table = {}
        for u in self.order[first]:
            for ab in u.c.abils:
                if ab.on == "full":
                    continue
                kind, test = TRIGGERS[ab.on]
                table.setdefault(kind, []).append((u, ab, test))
        return table

    # ================= 主循环 =================

    def run(self):
        self.opening()
        while self.winner is None:
            self.t += 1
            self.counted = False
            self.step_expire()
            self.step_water_surface()
            if self.t % self.rules.ticks_per_sec == 0:
                self.step_gas_leak()
            self.step_roll()
            full = self.step_rain()
            self.step_ring(full)
            self.step_posture()
            self.step_count()
            self.step_close()
        return Result(self)

    def opening(self):
        """第 0 拍：没花的钱压板，然后做「开场」的动作。"""
        if self.log.on:
            for u in self.order[0]:
                if u.plank_seg:
                    self.log.add(0, "开场", u.ref, o=u.c.id, n=u.c.tier, cells=0, seg=u.plank_seg, name=u.c.name)
                else:
                    self.log.add(0, "开场", u.ref, o=u.c.id, n=u.c.tier, cells=u.c.cells)
                self.note_water(u)
        for side in (0, 1):
            coins = min(self.setups[side].get("money", 0), self.rules.money_max)
            if coins > 0:
                self.board.add(side, 0, 0, coins * self.rules.money_w)
                self._log_board("落", "钱", pile_ref(side, 0, "方"), coins * self.rules.money_w)
        self.system_chain([Ev("start", -1)])
        self.step_posture()

    def step_expire(self):
        """§9：状态到点。先揭盖，再掉糊，再合上敞口；按排队次序一件一件来。"""
        t = self.t
        self.first = self._who_first()
        if t <= self.next_due:                 # 最早的一个都没到点，省得每拍都扫
            return
        for u in self.order[self.first]:
            if u.lid_until and t > u.lid_until:
                self.unmouth(u, "盖", "到点")
            if u.goo_until and t > u.goo_until:
                self.unmouth(u, "糊", "到点")
            if u.open_until and t > u.open_until:
                self.unmouth(u, "敞", "到点")
        for side in (0, 1):
            for seg in range(3):
                for table, up in ((self.board.plus, 1), (self.board.minus, 0)):
                    if table[side][seg][0] and t > table[side][seg][1]:
                        self.board.set_lever(up, side, seg, 0, 0)
                        self._log_board("臂", "板", f"{side}/{seg + 1}", 0, up=up, until=0)
        self.flush()
        self.next_due = self._next_due()

    def _next_due(self):
        """还挂着的状态和临时的臂里，最早到点的是哪一拍。"""
        ends = [e for u in self.order[0] for e in (u.lid_until, u.goo_until, u.open_until) if e]
        ends += [cell[1] for table in (self.board.plus, self.board.minus) for row in table for cell in row if cell[0]]
        return min(ends, default=LONG)

    def step_water_surface(self):
        """§14：水面一截一截涨。退潮时水面会落回去。一拍最多动一截。"""
        r, wt = self.rules, self.t + self.shift
        want = 0 if wt < r.rise_start else min(r.rise_n, (wt - r.rise_start) // r.rise_step + 1)
        if want == self.rise:
            return
        up = want > self.rise
        self.rise += 1 if up else -1
        self.water_line = max(1, self.line * (r.rise_n - self.rise) // r.rise_n)
        i = self.log.add(self.t, "涨", "水面", n=self.rise, line=self.water_line)
        if up:
            self.system_chain([Ev("rise", -1, self.rise, id=i)])

    def step_gas_leak(self):
        """§10：每满一秒，每堆气漏掉 5%，向下取整，至少漏 1。顺带发「每两秒」的钟点。"""
        w = self.board.w
        for side in (self.first, 1 - self.first):
            if "gas_keep" in self.flags[1 - side]:     # 顶过去的那边定了「气不漏」
                continue
            for seg in range(3):
                have = w[side][seg][GS]
                if have:
                    n = max(1, have * self.rules.gas_leak_pct // 100)
                    self.board.remove(side, seg, GS, n)
                    self._log_board("减", "板", pile_ref(side, seg, "气"), n, how="漏")
        if self.t % 20 == 0 and "tick2" in self.listen[0]:
            self.system_chain([Ev("tick2", -1)])

    def step_roll(self):
        """§8：板子朝同一边歪满 2 秒，圆块滚一段，然后重新计时。"""
        if self.posture and self.tilt_run >= self.rules.roll_ticks:
            self.tilt_run = 0
            low = 0 if self.posture > 0 else 1
            self.begin_system()
            self.roll((low, 1 - low), None)
            self.flush()

    def step_rain(self):
        """§6：每件接一拍的雨。雨从正中往外下，每往外一格晚一拍。返回这一拍该响的物品，次序在这里就定死。"""
        cap_rate = self.rules.rate_cap
        t, due = self.t, False
        self.rained = t
        for u in self.rainy:
            cap = u.c.cap
            if u.water < cap and not u.done and t > u.starts:
                u.water += u.c.cells * u.rate(cap_rate)
                if u.water > cap:
                    u.water = cap
            if u.water >= cap and u.c.mode == "ring":
                due = True
        if not due:
            return ()
        ready = []
        for u in self.order[self.first]:
            if u.c.mode != "ring" or u.water < u.c.cap or u.done or u.lid_until:
                continue
            gap = (u.c.base_ticks * 100 + self.rules.rate_cap - 1) // self.rules.rate_cap
            if t - u.last_ring >= gap:
                ready.append(u)
            elif not u.warned:
                u.warned = True
                self.log.add(t, "到头", u.ref, why="太快")
        return ready

    def step_ring(self, full):
        for u in full:
            if u.lid_until or u.water < u.c.cap or u.done:     # 轮到它之前被盖住、被抽水了
                continue
            self.ring(u)

    def step_posture(self):
        """§7：看板子歪没歪。只在这一步更新姿态，一拍一次。"""
        diff = self.board.diff()
        if self.diffs is not None:
            self.diffs.append(diff)
        if self.nails:
            self._check_nails(diff)
            return
        lean = max(1, min(self.line // self.rules.tilt_div, self.water_line))
        now = 1 if diff >= lean else (-1 if diff <= -lean else 0)
        if now == self.posture:
            self.tilt_run = self.tilt_run + 1 if now else 0
            return
        self.posture = now
        if self.t > 0:
            self.flips += 1                    # 这一场姿态变过几回，开场那次不算
        self.tilt_run = 1 if now else 0
        i = self.log.add(self.t, "姿态", "板", n=now, me=POSTURE_NAMES[now], diff=diff)
        self.system_chain([Ev("tilt", -1, now, id=i)])

    def _check_nails(self, diff):
        """§15：第八晚的钉子。每一拍最多崩一根，崩了不会钉回去。"""
        step = self.line * (self.popped + 1)
        if diff * self.rules.nail_div >= step:
            self.popped += 1
            self.nails -= 1
            self.log.add(self.t, "崩", "板", n=self.nails, diff=diff)

    def step_count(self):
        """§13：看谁沾水，数一声。被数着的一边断了（换人或没人沾，之前喊过声），开一条链放出「断了」。"""
        self.counted = True
        was, before = self.touching, self.called
        self._count()
        if before and was >= 0 and self.touching != was and self.winner is None and "break" in self.listen[0]:
            self.system_chain([Ev("break", was, before)])      # 没人听就不开链，链号不动

    def _count(self):
        diff = self.board.diff()
        if LEAD_FROM <= self.t <= LEAD_TO:
            self.lead += diff
        if self.nails:
            side = -1
        elif diff >= self.water_line * (100 + self.lift[0]) // 100:
            side = 0
        elif -diff >= self.water_line * (100 + self.lift[1]) // 100:
            side = 1
        else:
            side = -1
        if side != self.touching:
            if self.touching >= 0:
                self.log.add(self.t, "离", "板", o=str(self.touching), n=self.called, diff=diff,
                             w=self.banked[self.touching] * self.side_ticks[self.touching], done=1,
                             w0=self.banked[0] * self.side_ticks[0], w1=self.banked[1] * self.side_ticks[1])
                if self.called:
                    self.breaks.append(self.called)
            if side >= 0:
                self.log.add(self.t, "沾", "板", o=str(side), diff=diff,
                             line=self.water_line * (100 + self.lift[side]) // 100,
                             w=self.banked[side] * self.side_ticks[side], done=1,
                             w0=self.banked[0] * self.side_ticks[0], w1=self.banked[1] * self.side_ticks[1])
            self.touching = side
            self.called = self.announced[side] if side >= 0 else 0  # 从锁住的桶数接着装，没满的那一截丢了；喊过几声照记
            self.streak = self.banked[side] * self.side_ticks[side] if side >= 0 else 0
        if side < 0 or self.t <= self.rules.count_from:
            return
        if self.t < self.dry_until[side]:              # 装不进水：沾着也不涨
            return
        if self.streak == 0 and not self.free_used[side] and self.free_call[side]:
            self.streak = self.free_call[side] * self.bucket_inc(side)   # 头一回计数免掉几拍
            self.free_used[side] = True
        self.streak += self.bucket_inc(side)          # 逐桶最短时间：后半场每桶缩短，免得来回换着沾水耗满四十秒
        if self.streak // self.side_ticks[side] > self.called:
            self.called += 1                    # 一拍最多喊一声
            self.banked[side] = max(self.banked[side], self.called)   # 装满就锁住
            self.announced[side] = self.called
            self.calls_log.append((self.t, side, self.called))
            i = self.log.add(self.t, "声", "垫子", o=str(side), n=self.called, w=self.streak, done=1,
                              w0=self.water_of(0), w1=self.water_of(1))
            if self.called >= self.need[side]:
                self.finish(side, "数满")
                return
            self.system_chain([Ev("call", side, self.called, id=i)])

    def step_close(self):
        """§16：封口钉子的期限，以及雨停。"""
        if self.log.on:
            press = self.board.pressures()
            if press != self.last_press:
                self.last_press = press
                self.log.add(self.t, "压", "板", me=press[0], foe=press[1], line=self.water_line)
        if self.winner is not None:
            self.log.add(self.t, "完", "板", n=self.winner, why=self.reason)
            return
        if self.nails and self.t >= self.rules.nail_deadline:
            self.finish(1, "钉子没崩完")
        elif self.t >= self.rules.end_tick:          # 雨停：水多的一方赢，一样多看板子
            w0 = self.water_of(0) * self.side_ticks[1]
            w1 = self.water_of(1) * self.side_ticks[0]
            diff = self.board.diff()
            self.finish(0 if w0 > w1 else 1 if w1 > w0 else (0 if diff > 0 else (1 if diff < 0 else -1)), "雨停")
            if w0 == w1 and self.winner != -1:
                self.rain_by = "重"                    # 水一样多，看谁更重（横幅要写）
        if self.winner is not None:
            extra = {"w0": self.water_of(0), "w1": self.water_of(1)} if self.reason == "雨停" else {}
            if self.rain_by:
                extra["by"] = self.rain_by
            self.log.add(self.t, "完", "板", n=self.winner, why=self.reason, **extra)

    def water_of(self, side):
        """这一边桶里一共多少水（拍）：锁住的桶加上正在装的那一截。"""
        return self.streak if self.touching == side else self.banked[side] * self.side_ticks[side]

    def finish(self, winner, reason):
        self.winner, self.reason = winner, reason

    def _who_first(self):
        """§2.2：这一拍的先手。压力小的一边先；一样大比两边架子排成的字，小的先（左右对调结果一样）。"""
        d = self.board.diff()
        return 1 if d > 0 else (0 if d < 0 else self._tie_first())

    def _tie_first(self):
        if self._tie is None:
            keys = [",".join(f"{TIE_NAMES.get(u.c.name, u.c.name)}/{u.c.tier}/{u.cell}" for u in self.units[side]) for side in (0, 1)]
            self._tie = 1 if keys[1] < keys[0] else 0
        return self._tie

    def posture_of(self, side):
        return self.posture if side == 0 else -self.posture

    # ================= 连锁 =================

    def ring(self, u):
        """接满响一次。这是一条新连锁的第一层。"""
        u.water = 0
        u.last_ring = self.t
        u.rings += 1
        u.warned = False
        u.fresh = True
        self.chain_id += 1
        self.chain, self.layer = self.chain_id, 1
        self.cause = self.log.add(self.t, "响", u.ref, o=u.c.id, n=u.rings, ch=self.chain, lv=1)
        self.note_water(u)
        self.out = [Ev("ring", u.side, u.rings, u, None, -1, u.side)]   # 「里侧邻居响了」在它动手之前
        self.ringing = u                       # 空响、赊着只管这一段
        did = self.do_full_of(u, u.c, 100)
        self.ringing = None
        if u.inner:
            self.borrowed = True               # 套着的只算基础 × 力道，不吃加值（§4）
            self.do_full_of(u, u.inner, self.inner_power(u))
            self.borrowed = False
        if not did:
            self.miss(u, "没有能做的事")
        self._retire(u)
        self.expand({u}, 1)

    def inner_power(self, u):
        """肚里那件出多少力（§17）：它把宿主这一轮的时间都攒着，再打个对折；带「容」的按 nested_room_pct。"""
        if u.inner_pct:                        # 弯里弯：力道直接给定
            p = min(self.rules.nested_max, u.inner_pct)
        else:
            base = self.rules.nested_room_pct if "容" in u.tags else self.rules.nested_pct
            p = min(self.rules.nested_max, base * u.c.secs // u.inner.secs)
        if u.inner.cells > u.c.cells:          # 内件比宿主大（弯里弯放行的）：按格数比折
            p = p * u.c.cells // u.inner.cells
        return p

    def empty_bonus(self, u):
        """板材「包袱皮」：开口在它那段、肚里空着（没套、没托付、没攒）的，落块百分比多这么多。"""
        if u.inner is not None or u.stash or u.quest:
            return 0
        return sum(p.empty_belly_pct for p in self.planks[u.side] if p.empty_belly_pct and p.segs[0] in u.segs)

    def _retire(self, u):
        """接满时能做的事全用完了，就不再接雨，水从它旁边流过去。"""
        fulls = [ab for ab in u.c.abils if ab.on == "full"]
        if fulls and not u.inner and all(ab.max_uses and u.used.get(id(ab), 0) >= ab.max_uses for ab in fulls):
            u.done = True
            self.log.add(self.t, "到头", u.ref, why="用完了", ch=self.chain, lv=self.layer)
            self.note_water(u)                 # 水位从此不涨（rate 0），画面照这条画

    def do_full_of(self, u, compiled, pct, copied=False):
        """由 u 来做 compiled 接满时的那些事。照做的时候跳过「照做」本身。"""
        did = False
        for ab in compiled.abils:
            if ab.on != "full":
                continue
            if copied and any(a["a"] == "copy" for a in ab.acts):
                self.miss(u, "不能复制复制效果")
                continue
            did |= self.do_ability(u, ab, None, pct)
        return did

    def do_ability(self, u, ab, ev, pct=100):
        """条件、次数、轮次都过了就做。做了返回 True。"""
        if not self._can_do(u, ab, ev) or not self._my_turn(u, ab):
            return False
        self._perform(u, ab, ev, pct)
        return True

    def _can_do(self, u, ab, ev):
        if ab.max_uses and u.used.get(id(ab), 0) >= ab.max_uses:
            return False
        return all(CONDITIONS[name](self, u, ev) for name in ab.cond)

    @staticmethod
    def _my_turn(u, ab):
        """「每三次一回」：条件过了才计一次数，数到了才做。"""
        if not ab.mod:
            return True
        count = u.counts.get(id(ab), 0) + 1
        u.counts[id(ab)] = count
        return count % ab.mod[0] == ab.mod[1] % ab.mod[0]       # [3,3] 和 [3,0] 一样：第三次

    def _perform(self, u, ab, ev, pct):
        u.used[id(ab)] = u.used.get(id(ab), 0) + 1
        for act in ab.acts:
            if self.shields:
                self._shield(1 - u.side)
            ACTIONS[act["a"]](self, u, act, ev, pct)
        self.board.prot_side = -1
        if "water_full" in ab.cond:            # 憋满了才出手的：做完水清零，算响过一次
            u.water, u.last_ring = 0, self.t
            u.rings += 1
            self.note_water(u)

    def _shield(self, side):
        """对面动手之前：这一边还护着多少（当钉住的看，敲也敲不掉）。"""
        prot = [[0] * 4 for _ in range(3)]
        for s, seg, shape, n, until in self.shields:
            if s == side and until >= self.t:
                prot[seg][shape] += n
        for seg in range(3):
            for shape in range(4):
                left = self.board.w[side][seg][shape] - self.board.nail[side][seg][shape]
                prot[seg][shape] = min(prot[seg][shape], max(0, left))
        self.board.prot, self.board.prot_side = prot, side

    def begin_system(self):
        """板子自己动的事（滚、姿态、数数、涨水、状态到点）也开一条新连锁，算第一层。"""
        self.chain_id += 1
        self.chain, self.layer, self.cause = self.chain_id, 1, -1
        self.out = []

    def system_chain(self, events):
        self.begin_system()
        self.out = events
        self.expand(set(), 1)

    def flush(self):
        """把一步里攒下的事放出去让大家响应。"""
        if self.out:
            self.expand(set(), 1)
        self.chain = self.layer = 0
        self.cause = -1

    def expand(self, done, layer):
        """§12.1：先发生的先响应。一条连锁三层，一件物品只响应一次；
        同一件对同一件事挂着几条口，算这一次应，按次序都做，同链和两秒只在头一条查。"""
        queue = deque()
        took = {}                              # 件 → 它这回应的那件事；同一件事的几条口算一次应
        self._enqueue(queue, layer + 1)
        while queue:
            u, ab, ev, lv = queue.popleft()
            if not self._can_do(u, ab, ev):
                continue
            again = took.get(u) is ev
            stop = ("被封住了" if u.lid_until and ev.kind != "start" else "") if again else self._stopped(u, ev, lv, done)
            if stop:
                kind = "没成" if stop == "被封住了" else "到头"
                self.log.add(self.t, kind, u.ref, ev.id, ch=self.chain, lv=lv, why=stop)
                continue
            if not self._my_turn(u, ab):
                continue
            done.add(u)
            took[u] = ev
            if ev.kind != "start":
                u.last_react = self.t
            self.layer = lv
            u.fresh = True
            self.cause = self.log.add(self.t, "应", u.ref, ev.id, u.c.id, ch=self.chain, lv=lv, on=ab.on)
            self._perform(u, ab, ev, 100)
            self._enqueue(queue, lv + 1)
        self.chain = self.layer = 0
        self.cause = -1

    def _stopped(self, u, ev, lv, done):
        """本来该响应，却被哪条上限拦住了。空串表示没拦。开场那一下不看封住：两边同一拍做，左右对调要一样。"""
        if u.lid_until and ev.kind != "start":
            return "被封住了"
        if lv > self.rules.chain_max:
            return "三层"
        if ev.kind == "start":                 # 开场不查同链：一件可以有几条开场口
            return ""
        if u in done:
            return "同链"
        wait = self.rules.react_cd * (2 if u.goo_until else 1)
        return "两秒" if self.t - u.last_react < wait else ""

    def _enqueue(self, queue, layer):
        events, self.out = self.out, []
        table = self.listen[self.first]
        for ev in events:
            for u, ab, test in table.get(ev.kind, ()):
                if test(u, ev) and (not ab.nth or ab.nth == ev.n):
                    queue.append((u, ab, ev, layer))

    # ================= 记日志的小工具 =================

    def note(self, k, u, o, n, **x):
        return self.log.add(self.t, k, u.ref, self.cause, o, n, self.chain, self.layer, **x)

    def miss(self, u, why):
        self.log.add(self.t, "没成", u.ref, self.cause, ch=self.chain, lv=self.layer, why=why)

    # ================= 数数和水面 =================

    def bucket_ticks(self, side):
        """这一边眼下装一桶要几拍（按正在装的那一桶算，后半场按缩短后的算）。停装、多装都按它折。"""
        if not self.ramp_side[side]:
            return self.side_ticks[side]
        ramp = self.rules.call_ramp
        tk = ramp[min(self.announced[side], len(ramp) - 1)]
        late = self.rules.call_ramp_late
        if len(late) == 2 and self.t >= late[0]:
            tk = min(tk, late[1])
        return max(1, tk * self.ramp_pct[side] // 100)

    def bucket_inc(self, side):
        """一拍装进多少份（逐桶最短时间时是 RAMP_UNIT ÷ 这一桶的拍数，平常是 1）。"""
        return self.side_ticks[side] // self.bucket_ticks(side) if self.ramp_side[side] else 1

    def cut(self, side, ticks, u):
        """让那一边 N 拍装不进水（一桶的拍数按那边装一桶要几拍折，第四轮试玩：不再倒扣）。沾着也不涨。"""
        n = ticks * self.bucket_ticks(side) // 10      # ticks 按一桶 10 份记，折成这一边眼下装一桶的拍数
        self.dry_until[side] = max(self.dry_until[side], self.t + n)
        self.note("断", u, str(side), n, until=self.dry_until[side], w=self.water_of(side), done=1 if self.counted else 0,
                  w0=self.water_of(0), w1=self.water_of(1))
        return None

    RUSH_MAX = 10                              # 抢声每边每场合计至多几拍（第二轮）

    def rush(self, side, ticks, u):
        """抢声：每边每场合计至多 10 拍；最后一格不许靠抢声补满（至多抢到差一拍）。"""
        if self.touching != side or self.streak <= 0:
            return self.miss(u, "那边没在装水")
        if self.t < self.dry_until[side]:              # 装不进水的时候多装也不算（第四轮审查 8）
            return self.miss(u, "装不进水，没装上")
        per = self.bucket_inc(side)                    # 一拍折几份（逐桶最短时间时不止 1）
        room = (self.need[side] * self.side_ticks[side] - 1 - self.streak) // per
        n = min(ticks, self.RUSH_MAX - self.rushed[side], room)
        if n <= 0:
            return self.miss(u, "多装已到上限")
        self.rushed[side] += n
        self.streak += n * per
        self.banked[side] = max(self.banked[side], self.streak // self.side_ticks[side])   # 补满的那桶当拍锁住，喊声照旧等下一拍
        self.note("抢", u, str(side), n, left=self.streak, w=self.streak, done=1 if self.counted else 0,
                  w0=self.water_of(0), w1=self.water_of(1))
        return None

    def tide(self, ticks, u):
        """拨水面的钟（§14）。全场合计有上下限，不然退潮能把一场拖到雨停。"""
        want = self.shift + ticks
        self.shift, old = max(-self.rules.ebb_max, min(self.rules.flow_max, want)), self.shift
        self.note("潮", u, "水面", self.shift - old, shift=self.shift)
        if self.shift != want:
            self.log.add(self.t, "到头", u.ref, self.cause, ch=self.chain, lv=self.layer, why="拨到头")


def run_battle(me, foe, line, catalog, rules=RULES, **kw):
    return Battle(me, foe, line, catalog, rules, **kw).run()

