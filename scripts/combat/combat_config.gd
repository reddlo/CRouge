extends RefCounted
## 战斗相关的可调配置集中在这里。
## 纯常量脚本，规则层和画面层都通过 preload 引用它。

## 主角阵亡后的处理方式（设计未定稿，改下面 LEADER_DEATH_RULE 这一行即可切换）。
enum LeaderDeathRule {
	## 主角一死，本场战斗立即判负（本局结束）。
	END_RUN,
	## 主角阵亡后同伴继续作战，全队阵亡才判负。
	CONTINUE_WITH_COMPANIONS,
}

## 当前默认：主角阵亡即判负。
const LEADER_DEATH_RULE: LeaderDeathRule = LeaderDeathRule.END_RUN

## 战斗控制模式。
enum ControlMode {
	## 玩家手动控制全部我方单位。
	FULL_PARTY,
	## 玩家只控制主角，同伴由 AI 控制。
	LEADER_ONLY,
}

const DEFAULT_CONTROL_MODE: ControlMode = ControlMode.FULL_PARTY

## 一支队伍最多携带的同伴数（不含主角）。
const MAX_COMPANIONS := 3
