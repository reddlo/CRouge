"""入口。用法见 README.md；不带参数就跑自测。"""
import argparse
import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from heavy import experiments as X          # noqa: E402
from heavy import lineups as L              # noqa: E402
from heavy.lab import ctx, fight, random_set  # noqa: E402
from heavy.log import canon_text            # noqa: E402


def cmd_selftest(_args):
    from heavy.selftest import main
    return main()


def cmd_story(args):
    """随机挑两套阵容打一场，把日志念出来。"""
    from heavy.story import tell
    rules, catalog = ctx()
    a, b = random_set(args.seed, args.day, 2, catalog, rules)
    print("我　：", L.describe(a, catalog))
    print("对面：", L.describe(b, catalog))
    result = fight(a, b, args.day, log=True)
    print(canon_text(result.events) if args.raw else tell(result.events, catalog))
    return 0


def day_list(text):
    return tuple(int(x) for x in text.split(","))


def main():
    parser = argparse.ArgumentParser(description="《沉的那头》战斗原型")
    sub = parser.add_subparsers(dest="cmd")
    sub.add_parser("selftest", help="规则题、日志重放、左右对调、物品检查")
    story = sub.add_parser("story", help="念一场")
    story.add_argument("--day", type=int, default=3)
    story.add_argument("--seed", type=int, default=random.randrange(10_000))
    story.add_argument("--raw", action="store_true", help="打印规范日志")
    sub.add_parser("quizdoc", help="把 quiz.json 印成细则第 21 节的文字")
    tune = sub.add_parser("tune", help="批量校准，会改 data/items.json")
    tune.add_argument("how", choices=("margin", "evolve"))
    tune.add_argument("--rounds", type=int, default=1)
    tune.add_argument("--seed", type=int, default=0)
    tune.add_argument("--days", type=day_list, default=None)
    exp = sub.add_parser("exp", help="跑一个实验")
    exp.add_argument("name", choices=sorted(k[4:] for k in vars(X) if k.startswith("exp_")))
    exp.add_argument("--days", type=day_list, default=None)
    args = parser.parse_args()
    if args.cmd in (None, "selftest"):
        return cmd_selftest(args)
    if args.cmd == "story":
        return cmd_story(args)
    if args.cmd == "quizdoc":
        from heavy.quiz import markdown
        print(markdown())
        return 0
    if args.cmd == "tune":
        from heavy.tune import tune as run_tune
        run_tune(args.how, args.rounds, args.seed, args.days)
        return 0
    fn = getattr(X, "exp_" + args.name)
    fn(**({"days": args.days} if args.days else {}))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
