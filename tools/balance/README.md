# 《星屿守望》整局平衡实验

结果只描述脚本策略在指定地图和种子下的表现，不能推算玩家胜率。使用 Godot 4.3，首次运行前用编辑器导入项目。在仓库根目录执行以下命令，输出文件会被覆盖。

```sh
godot --headless --path godot -s res://tests/balance_lab.gd -- --preset=quick --out=/tmp/quick.jsonl
godot --headless --path godot -s res://tests/balance_lab.gd -- --preset=full --out=/tmp/base.jsonl
godot --headless --path godot -s res://tests/balance_lab.gd -- --levels=4,106 --strategies=opening,arrow,rush --seeds=0,3 --out=/tmp/check.jsonl
python3 tools/balance/summarize.py /tmp/base.jsonl --by=both
```

默认读取 `Stage.Data.LEVELS` 中编号小于 200 的冒险关。默认 `quick` 只跑种子 0，`small` 跑 0–3，`full` 跑 0–11。逗号列表覆盖相应默认项。省略输出路径时写入 `user://balance_lab.jsonl`。参数错误返回 2，模拟异常返回 1，正常战败照常记录。

## 同一关怎么比较

|策略|行为|
|---|---|
|opening|首夜按箭塔策略布阵，此后只选赐福，不增援、不施法|
|arrow|每夜开战前只建、升箭塔，和 opening 共享首夜|
|spread|无田，优先铺开多座防御塔，随解锁混搭箭、霜、炮|
|mixed|使用 spread 的布防规则，首夜在能留出两座箭塔的钱时先种一块田|
|frost|无田，优先升级霜塔，搭配重炮，未解锁或预算不足时用可用塔|
|rush|首日尽量种满，至少预留一座箭塔的钱。还有两次破晓时，每日最多拿一半预算升级田|
|active|先种一块，有余钱扩田、积极升级，战中每 2 秒尝试一次购塔或升级，每半秒检查密集敌群、首领与即将漏过的目标，满足条件时放雷击|

每局用初始资源和真实 `CampaignTrial`、导航、建造价格、赐福、技能及 60 Hz 物理步。固定机关初态，滑轨升高，光桥选地面路程最长的视角，战中不转桥、不卖塔。沿用 `farm_balance.gd` 的普通无加成模拟田位，不绘制地形，不验证地块能否点选。脚本知道当夜各路敌人的种类和数量，按实际射程、飞行路线和高台计算覆盖率。选址有固定偏差，种子除以 4 的余数依次对应 0%、±18%、±37%、±64% 的评分扰动上限。选址使用独立随机数，游戏随机种子每局重置为 `seed × 1009 + stage`，可单独重放。

## 指标和回归

每行 JSON 记录一局。`game` 标识主要战斗、关卡和导航脚本的内容，`lab` 标识实验脚本。每夜 `nights` 中的 `orders` 按时间顺序记录实际花费，`site` 从 1 开始，田位排在塔位之后，`tick=0` 代表开战前。金币账目满足以下关系。

```text
gold_ready = purse + gift − 开战前订单
gold_end   = purse + gift − spent_guns − spent_farm
             + bounties + farm_tick + farm_dawn + dawn_other
```

`purse` 为选赐福前余额，`gift` 为即时获金，`dawn_other` 含破晓基础收入与利息。终夜没有破晓收入。区分终夜开战前余额和结算余额，后者还包含战中掉落与战中消费。`damage` 记录扣除减免后的实际耐久损失，破晓回血和赐福可能使漏怪局仍得三星。

`p90` 是当夜已击杀或漏过敌人所走路线比例的第 90 百分位，每只按自身路线成本计，漏过计 1。`boss_max` 取首领最大进度。战败时未解决的敌人不参加统计。较低值表示多数敌人在靠前位置被击杀，受道路与出怪位置影响，应优先比较同一关。

调参后以相同实验脚本另存一份结果，再执行下列命令。汇总表为 TSV，只对比两份文件共有的关卡、策略和种子。新关单独汇总。

```sh
python3 tools/balance/summarize.py /tmp/base.jsonl /tmp/new.jsonl --by=strategy
python3 tools/balance/summarize.py /tmp/new.jsonl --by=stage --strategies=mixed,active
```

`runs` 至 `reached_last` 均为局数，`clean` 为全程零漏且通关，`leaked_first` 为首夜有漏怪。`stars` 含失败局的零星。后续列只对各版本通关局取平均，通关样本变化时须结合通关数判断。两列 P90 分别取首夜和末夜的单局分位数再求平均。`spent_ready`、`farm_net_ready`、`maxed_ready` 和 `gold_ready` 分别是末夜开战前的累计防御投入、农田净收入、满级塔数和可用余额。`last_income` 仅含末夜战中收入。

## 独立挑战的验证方法

[201 的布阵实验](./budget_lab.md)按真实造价检验 330 金能否守完三夜。202 的 `challenges.gd` 实测信标顺序、停留时间、暂停、失败与重开。203 使用下列无尽对照，另有 `overload.gd` 以三个塔种的实际开火帧检查加速和到期恢复。204 的放盾、点火和开局实验见下文[双灯海堤](#204-双灯海堤)。205–207 的光带布阵与转向时机见[追光群岛](#追光群岛)。

```sh
godot --headless --path godot -s "$PWD/tools/balance/tide_lab.gd" -- \
  --preset=full --out=/tmp/tide.jsonl
python3 tools/balance/summarize_tide.py /tmp/tide.jsonl
godot --headless --path godot -s "$PWD/tools/balance/tide_lab.gd" -- \
  --seeds=12,13,14,15,16,17,18,19,20,21,22,23 \
  --strategies=active,active-first,active-burst,rush,rush-first,rush-burst --out=/tmp/tide-check.jsonl
python3 tools/balance/summarize_tide.py /tmp/tide-check.jsonl
```

无尽统计守过的完整夜数，失败当夜不计入。上限为 60 夜，若触顶请单列。策略后缀 `-first` 表示有合适目标就启动，`-burst` 等待至少半波已经出发、射程内有多只怪或出现即将漏怪的紧急情况。两种脚本都会等 12 个台座全部满级，单独测有余钱时的效果。玩家只须把一座塔升到 3 级。203 的金币账还需扣掉 `spent_overload`。

## 远海版本的测量结果

普通关测试包含 18 关 × 7 套策略 × 12 组种子，共 1,512 局。其中与改动前的 10 关逐局配对的是 840 局。下表每行取同一套策略在这 10 关的 120 局。脚本了解出怪表，通关数和伤害不能直接换算为真人胜率。

| 对照 | 调整前 | 调整后 |
| --- | ---: | ---: |
| 仅首夜布阵的通关局数 | 118 | 24 |
| 仅首夜布阵且全程零漏的通关局数 | 88 | 0 |
| 主动增援与雷击的通关局数 | 120 | 120 |
| 主动打法首夜平均路线 P90 | 30.1% | 45.1% |
| 主动打法末夜平均路线 P90 | 8.7% | 56.7% |
| 主动打法末夜开战前平均满级塔数 | 5.96 | 0.76 |
| 主动打法末夜开战前平均可用金币 | 76.68 | 13.29 |
| 主动打法的平均结算金币 | 280.49 | 39.38 |

第一关保留容错。8 关战役逐关排除只在首夜建塔的基准组后，各有 72 局，通关局数为 72、70、72、66、66、57、58、44。第 4 关是近海首领战，第 5 关换海域后有一段缓冲。高难关的首日全种田打法风险很高，优先关注新玩家能否提前判断防空和重甲需求。

- 首夜满种另枚举 2,012 种站位。月轮水镜沿长阶出发，不施法或转桥。首夜 15 只地面敌人时，箭塔配重炮 84/90 组零漏，箭塔配霜星塔 0/90。改为错峰出发的 8 只史莱姆、5 只哥布林和 2 只飞蝠后，箭塔配重炮 20/90、箭塔配霜星塔 2/90、双箭塔 16/45 组零漏。该关只买两塔且种满时，霜星塔仍然最挑站位。
- 翡翠三重奏同样满种，固定箭塔配霜星塔。Q0 接通东桥捷径时 90 种站位都漏怪，转至 Q2 走西侧石阶有 51 种零漏。只换观察方向和对应路线，敌人和预算相同。
- 201 共测 3,002 局。取 627 种相同的终夜阵型，从头固定守住 50 局。前两夜铺开七座低级箭塔再重布，守住 300 局，其中 33 局三星。
- 203 先测 132 局，再用另外一批种子测 72 局。两批共 2,389 次夜战。主动打法的 24 对样本中，等敌群过载比不开多守一夜或更多的有 5 对，其余 19 对相同，平均多守 0.33 夜。首批 12 对平均结余从 1,242 金降到 251 金。第二批仅 1 对多守一夜，余钱消耗比生存提升更稳定。
- 第 17 号种子的同操作回放可用来检查时机。第 19 夜开战时耐久 52，升满级的 9 号重炮在第 570 个物理步前启动，金币从 1,354 变成 1,114。保持布阵、赐福和三次雷击相同，未启动时拦截 29、漏 5 后失守，启动后拦截 43、零漏。

### 第 19 夜实机复现

`night19.json` 记录第 17 号种子的建造、赐福、施法和每夜资源。脚本从初始资金开始重演前 18 夜，逐项校验开销、剩余金币、耐久和战斗时长。缺少 `--preview=203` 时会退出。默认在第 19 夜白昼把控制权还给玩家，入夜后由玩家自行施法。使用 `--hold` 或 `--burst` 才会自动跑完对照并退出，两组都在第 210、630 和 1050 步施放同样的雷击。

```sh
godot --path godot --script "$PWD/tools/balance/night19.gd" -- --preview=203
godot --headless --path godot --fixed-fps 60 --script "$PWD/tools/balance/night19.gd" -- --preview=203 --hold
godot --headless --path godot --fixed-fps 60 --script "$PWD/tools/balance/night19.gd" -- --preview=203 --burst
```

## 204 双灯海堤

从仓库根目录运行下列命令。第一次运行先按下节的命令导入项目。

```sh
godot --headless --path godot --fixed-fps 60 --script res://tests/breakwater.gd
godot --headless --path godot --fixed-fps 60 --script res://tests/breakwater_balance.gd
godot --headless --path godot --fixed-fps 60 --script res://tests/breakwater_balance.gd -- --all
godot --headless --path godot --fixed-fps 60 --script "$PWD/tools/balance/breakwater_stress.gd"
```

`breakwater` 用真实海图、鼠标、键盘和触屏输入验证放盾、出售、补建、点火、暂停与重试。示范局不转桥，从 175 金开始。首夜在 1、3 号放箭塔，2 号放灯塔，在北门到岔口间靠近岔口的盾位放盾。第二夜升级 1 号，在靠门的另一个位置补盾。第三夜再升 1 号，在 9 号加箭塔。三夜共 55 只，星核剩 85 / 85，结余 98 金，点燃 118 支箭，盾承受 31 次攻击。

`breakwater_balance` 使用同一套导航、弹道、敌人属性和每秒 60 步的战斗逻辑。它保留敌人的瞄准坐标，省略战斗单位的装饰网格。先分别在各条路的可用位置单放一面盾，检查长队在弯道、桥前和桥后是否重叠或卡死。三个方向共 21 次，合计覆盖 16 个位置。

接着只考察首夜。开局花 155 金买两座箭塔、一座灯塔和一面盾。保留 20 金，之后不操作。默认固定 1、3 号箭塔，枚举 8 个剩余台座和 16 个盾位。加 `--all` 后枚举全部 45 对箭塔，包含预先放在其他路线上、当夜接触不到敌人的盾。每条路 5,760 种开局，合计 17,280 种。末尾追加 `--route=0`、`--route=1` 或 `--route=3` 可单独复测。Q2 与 Q1 共用同一条石阶。

| 固定视角 | 星核仍有耐久 | 占比 | 零漏怪 | 占比 |
| --- | ---: | ---: | ---: | ---: |
| Q0 东堤 | 3,297 | 57.2% | 1,178 | 20.5% |
| Q1 中湾石阶 | 4,303 | 74.7% | 2,071 | 36.0% |
| Q3 西堤 | 3,473 | 60.3% | 887 | 15.4% |

按 2026-12-29 的队距 0.68 和耐久 100 实测。东堤示范开局只把灯塔从 2 号挪到 4 号，漏怪数从 0 变为 4。相同造价下，箭是否穿过灯火会直接影响结果。表中比例衡量这组固定开局的容错空间，无法推算玩家胜率或整场三夜的通关率。

`breakwater_stress.gd` 固定种子 204191，交替从三个夜次和四个朝向开始。每次用初始资金测试单个夜晚，包含多盾长队、夜里补盾、三路分流三种布阵。180 个样例共 3,300 只来敌、2,016 次转向、657 只怪经过传送门、963 次倍速切换。允许战败。脚本检查能否结算、建造扣费、耐久变化、飞行单位、单个攻击者和过桥规则。

## 追光群岛

三座岛分别让玩家选择光带方向、调度两座浮台、在接桥时改变队伍和光带的方向。下列对照用正式关卡、塔价、敌人、伤害和路线规则，在 Godot 4.3 中以每秒 60 个物理帧运行。实验只在内存中推进战斗。

```sh
godot --headless --path godot --fixed-fps 60 -s res://tests/prism.gd
for experiment in --routes --all --budget --timing
do
  godot --headless --path godot --fixed-fps 60 -s "$PWD/tools/balance/light_lab.gd" -- "$experiment"
done
```

可追加 `--id=206` 单测一岛。用 `--all --csv=/tmp/first-light.csv` 导出首夜明细，文件名需尚未使用。完整购买队列见 [light_lab.gd](./light_lab.gd) 的 `PLANS`。负数建棱光塔，正数建造或升级箭塔，数字绝对值是台座编号，0 种田。白天按队列花钱，买不起就等下个白天。整局对照用种子 1234，首个破晓默认选余晖琥珀，以后优先穿云破甲，未出现时取第一项。

### 首夜能否守住

`--all` 覆盖 3,680 局首夜。下表取默认 Q0、不转向、不在夜间补塔的子集。每格依次给出**守住阵型数 / 枚举阵型总数**，括号内为星核无损的阵型数。位置组合等权，数据不代表玩家胜率。

| 岛屿 | 三座一级箭塔，135 金 | 一座棱光塔与两座一级箭塔，155 金 |
| --- | ---: | ---: |
| 205 雾灯浅湾 | 46 / 56（0） | 103 / 168（43） |
| 206 逐光船坞 | 0 / 120（0） | 46 / 360（27） |
| 207 虹顶天阶 | 60 / 120（0） | 155 / 360（42） |

`--budget` 另枚举 Q0 下买塔后余款不足 45 金的 3,384 种开局，含二、三级箭塔，未投资灵田。这个集合与上表有重合。以 206 的 195 金为例，四箭塔有 31 / 210 种守住且全部漏怪，两棱光一箭塔有 56 / 360 种守住，其中 31 种无损。三棱光的 120 种摆法全败。要同时看光带能扫多远，以及箭塔能否在开壳后接上。

### 何时转向

`--routes` 跑 13 条整局路线，共 43 夜。以下各组首夜均为 Q0，动作从第二夜起执行。

| 岛屿 | 同一购买队列下的对照 | 无损结果 |
| --- | --- | --- |
| 205 | 1 号棱光与 3、4 号箭塔开局。选余晖琥珀后，每夜停在 Q0 会在第二夜失守。每夜从 Q0 在第 11 秒转 Q1 可三星。改选琉璃广角镜，保持 Q0 同样能三星。 | 第 11 秒转向时击败 59 只，折射 16 次，剩余耐久 80 |
| 206 | 9 号棱光与 4、5 号箭塔开局。次日把 9 号调往南门，第三天把 10 号调往北门，维持 Q0。完全不调度会败于第二夜，只调 9 号会败于第三夜。 | 击败 90 只，剩余耐久 95 |
| 207 | 8、9 号棱光与 10 号箭塔开局。每夜从 Q3 在第 14 秒转到 Q2 接西桥。提前到第 10 秒会在第三夜失守，始终留在 Q0 则败于第四夜。 | 击败 127 只，折射 47 次，剩余耐久 105 |

`--timing` 跑 90 局、315 个实际战斗夜。205 和 207 对三种镜片逐秒测第 7–20 秒，206 对比每种镜片下调一座或两座浮台。选余晖琥珀时，205 第 11–17 秒和 207 第 14–17 秒的整秒采样点均能三星。实验把相机吸附时长设为零，记录的是转向生效时刻。秒数从入夜起按模拟时间计，暂停不计时，2 倍速时等待减半。实玩时镜头还需要约 0.22 秒转到位，优先看「转向可折射」计数和怪群位置。

## 回归命令

从仓库根目录运行。GPU 用例需图形窗口。逻辑用例和 Web 归档可直接在命令行运行。所有试玩和渲染测试均应使用独立进度。

```sh
set -e
godot --headless --path godot --import
for t in phase1 phase2 modes music pig arsenal locomotion model_preview almanac boon_effects voyage forecast stairs held_actions archipelago challenges breakwater breakwater_balance prism overload farm_balance rotation_stress fullscreen android_navigation island_cache
do
  godot --headless --path godot --fixed-fps 60 --script "res://tests/$t.gd"
done
for t in phase1_render phase2_render modes_render pig_render arsenal model_preview archipelago_render stairs_render breakwater voyage held_actions
do
  godot --path godot --resolution 1280x720 --audio-driver Dummy --fixed-fps 60 --script "res://tests/$t.gd"
done
node godot/tests/web_regression.mjs
```

`pig` 和 `pig_render` 检查四套小猪动作、镜头范围、落水点、音效触发、暂停和跨关轮换。`arsenal` 可在无头和图形窗口中运行，覆盖防御塔起射、弹道、灵田收成、断桥传送以及暂停恢复。`locomotion` 用相同的物理位移检查 11 种造型在 30、60、120 和 144 Hz 下的步态，另查停止、传送和复用模型时的姿势。`model_preview` 通过实际的图鉴按键、鼠标及多指输入，验证战场暂停、旋转、换装、升级演示和释放预览视口。图形窗口还会检查模型四面在动态演示中的可见范围。

`stairs` 核对 152 级踏面与单位落脚高度、镜头边界、鼠标与触摸手势。它还逐帧检查俯看时按 Q/E 转向的构图，验证起手轻微偏移不会误判手势。`stairs_render` 在四个停留方向上放满箭塔，逐级比较隐藏与显示敌人时的画面。改过模型或镜头后，可用下列命令每隔 15° 检查一次，覆盖旋转途中的遮挡。

```sh
godot --path godot --resolution 1280x720 --audio-driver Dummy --fixed-fps 60 --script res://tests/stairs_render.gd -- --sweep
# 103–108、204 和 207 的 136 级踏面另跑夜战光照，练习场没有夜战。
godot --path godot --resolution 1280x720 --audio-driver Dummy --fixed-fps 60 --script res://tests/stairs_render.gd -- --sweep --night
```
