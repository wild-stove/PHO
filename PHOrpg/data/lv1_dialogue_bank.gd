class_name Lv1DialogueBank
extends RefCounted
## 第 1 章《惯性牢笼》17 个战斗单位的正式台词与按轮寻思剧本库（严格按 PHO/Lv1/Lv1_文案定稿.md 落盘）。
## 支持每轮独立 prompt、2~4 个选项、多个正确项、按选项独立 reply、持有物品条件选项（requires_item），
## 以及独立的 understand_outro / defeat_outro / ready / missing_req / hp_gate_line。

const DATA := {
	"forced_osc": {
		"intro": "风每隔一会儿就推我一下。我只想站直。",
		"ready": "风还在。可我已经不怕它了。",
		"understand_outro": "风还会来。下一次，我知道该怎么晃了。",
		"defeat_outro": "风停了。我还在晃，不过越来越小了。",
		"rounds": [
			{
				"prompt": "风每一次都来得很准。准得让人害怕。",
				"options": [
					{"text": "它有自己的节拍。", "correct": true, "reply": "对。H cos ωt。一下，又一下，从不迟到。"},
					{"text": "风哪有什么规律。", "correct": false, "reply": "有的。在这儿站久了，你就听得出来。"},
					{"text": "（用力推它一把）", "correct": false, "reply": "别。你推的那一下，刚好和风凑在一起。"},
				],
			},
			{
				"prompt": "它的节拍和我的一样时，我就停不下来。",
				"options": [
					{"text": "那是共振。", "correct": true, "reply": "……嗯。越晃越大，大到我自己都害怕。"},
					{"text": "你被它带着走了。", "correct": true, "reply": "是啊。明明不想动的。"},
					{"text": "那你晃得快一点。", "correct": false, "reply": "我有我自己的频率。改不了。"},
					{"text": "（按计算器算共振频率）", "correct": false, "reply": "……算出来了。风不会因此停下。", "requires_item": "fx82ex"},
				],
			},
			{
				"prompt": "塔顶挂着一个摆。它总是和我反着走。",
				"options": [
					{"text": "它在替你接住风。", "correct": true, "reply": "……风推我一下，它就往回拉一下。"},
					{"text": "它在和你作对。", "correct": false, "reply": "看起来像。其实它在帮我。"},
					{"text": "把它拆了吧。", "correct": false, "reply": "拆了，我就只能自己扛。"},
				],
			},
			{
				"prompt": "油池一直在吃掉我的摆动。我会停下吗？",
				"options": [
					{"text": "不会停。只是不再怕了。", "correct": true, "reply": "……对。晃，但不怕。"},
					{"text": "（反着它的节拍，轻轻摆）", "correct": true, "reply": "……你也来帮我了。"},
					{"text": "会，马上就停。", "correct": false, "reply": "风还在。我停不下的。"},
				],
			},
		],
	},
	"ang_momentum": {
		"intro": "别碰我的轴。我在转，转得刚刚好。",
		"ready": "我不用你推。你看着就好。",
		"understand_outro": "转速定下来了。剩下的，我自己守着。",
		"defeat_outro": "停下来了。转过的每一圈，都还算数。",
		"rounds": [
			{
				"prompt": "我在转。你想让我转得快一点吗？",
				"options": [
					{"text": "不用。你自己会的。", "correct": true, "reply": "……对。我把手收回来就行。"},
					{"text": "（拨一下它的轴）", "correct": false, "reply": "那是外力矩。你一碰，转的总量就变了。"},
					{"text": "越快越好。", "correct": false, "reply": "快慢不归你管。归我的形状管。"},
				],
			},
			{
				"prompt": "我把两根细杆收拢，就转得快一点。",
				"options": [
					{"text": "像花样滑冰。", "correct": true, "reply": "嗯。手臂收回来，人就转起来了。"},
					{"text": "转动惯量变小了。", "correct": true, "reply": "I 小了，ω 就大了。乘起来不变。"},
					{"text": "是谁在推你？", "correct": false, "reply": "没有谁。一直没有谁。"},
				],
			},
			{
				"prompt": "张开的时候，我会慢下来。",
				"options": [
					{"text": "慢，不是停。", "correct": true, "reply": "……你懂这个区别。"},
					{"text": "那你快停了。", "correct": false, "reply": "不会。只要没人碰我的轴。"},
					{"text": "张开就亏了。", "correct": false, "reply": "什么都没亏。只是换了个样子。"},
				],
			},
			{
				"prompt": "盘簧一直想把我拉回原来的角度。",
				"options": [
					{"text": "它想让你保持原样。", "correct": true, "reply": "大家都这样。它也是。"},
					{"text": "把盘簧剪断。", "correct": false, "reply": "剪断了，我就收不回来了。"},
					{"text": "它在害你。", "correct": false, "reply": "不是。它只是记得我以前的样子。"},
				],
			},
			{
				"prompt": "只要没人拧我的轴，有一样东西就不会少。",
				"options": [
					{"text": "你转的总量。", "correct": true, "reply": "……L。一点也没少。"},
					{"text": "（不碰它，只看它转）", "correct": true, "reply": "……谢谢你。"},
					{"text": "你的转速。", "correct": false, "reply": "转速会变的。守住的，是别的。"},
				],
			},
		],
	},
	"non_inertial": {
		"intro": "从我这儿看，是你在晃。",
		"ready": "你看得见我看到的了。",
		"understand_outro": "四面的重力，回到同一个方向了。你也站稳了吧。",
		"defeat_outro": "底座停了。我慢慢倒了下来。……这也是一种原状。",
		"rounds": [
			{
				"prompt": "你觉得我是倒着的？",
				"options": [
					{"text": "从你那儿看，不是。", "correct": true, "reply": "……对。换个地方站，上下就变了。"},
					{"text": "你明明是倒着的。", "correct": false, "reply": "从你那儿看，是。"},
					{"text": "（伸手把它扶正）", "correct": false, "reply": "扶正了，我反而站不住。"},
				],
			},
			{
				"prompt": "底座一直在抖。很快，很快。",
				"options": [
					{"text": "抖得够快，你就稳了。", "correct": true, "reply": "嗯。慢一点，我就倒了。"},
					{"text": "让它停下来吧。", "correct": false, "reply": "停下来，我就倒回去了。"},
					{"text": "这样很不稳吧。", "correct": false, "reply": "看起来是。其实抖着，才稳。"},
					{"text": "（算一下临界频率）", "correct": false, "reply": "算出来了。我早就在那上面了。", "requires_item": "fx991"},
				],
			},
			{
				"prompt": "车一加速，你会往后靠。是谁推的你？",
				"options": [
					{"text": "没有谁。是参考系在动。", "correct": true, "reply": "……对。多出来的那股力，叫惯性力。"},
					{"text": "是我自己想保持原样。", "correct": true, "reply": "嗯。你的身体，还想待在原来的地方。"},
					{"text": "是座椅推的。", "correct": false, "reply": "座椅推你往前。往后靠的那一下，不是它。"},
				],
			},
			{
				"prompt": "在我这儿，重力会换方向。哪边是下？",
				"options": [
					{"text": "要看站在哪里。", "correct": true, "reply": "……对。下，是相对的。"},
					{"text": "下就是下面。", "correct": false, "reply": "在这儿，下面不一定是下。"},
					{"text": "（闭上眼睛）", "correct": false, "reply": "闭上眼睛，你也会被拉向一边。"},
				],
			},
			{
				"prompt": "倒立着，也算平衡吗？",
				"options": [
					{"text": "算。只要别停下来。", "correct": true, "reply": "……嗯。动着的平衡，也是平衡。"},
					{"text": "不算，迟早会倒。", "correct": false, "reply": "底座不停，我就不倒。"},
					{"text": "（等它自己倒下）", "correct": false, "reply": "等不到的。它抖得够快。"},
				],
			},
		],
	},
	"rolling": {
		"intro": "刚被打出去的时候，我总是在滑。",
		"ready": "我滚稳了。你看出来了吧。",
		"understand_outro": "不滑了。剩下的路，我滚着走。",
		"defeat_outro": "我滚进袋里了。路上，还是滑了一段。",
		"rounds": [
			{
				"prompt": "刚出杆的时候，我只会往前滑，不会转。",
				"options": [
					{"text": "台面会让你转起来。", "correct": true, "reply": "……嗯。摩擦在拽我，拽着拽着就转了。"},
					{"text": "滑着也挺快的。", "correct": false, "reply": "快是快。可台面一直在磨我。"},
					{"text": "（打它正中间）", "correct": false, "reply": "打正中间，我就只会滑。"},
				],
			},
			{
				"prompt": "什么时候，我才不滑？",
				"options": [
					{"text": "转得跟上走的时候。", "correct": true, "reply": "v 等于 ωR。那一刻，底下不再蹭台面。"},
					{"text": "永远都会滑。", "correct": false, "reply": "不会的。总有一刻对得上。"},
					{"text": "停下来的时候。", "correct": false, "reply": "那也算。不过我想滚着不滑。"},
				],
			},
			{
				"prompt": "撞完别的球，我会偏出去。偏多少呢？",
				"options": [
					{"text": "差不多三十度。", "correct": true, "reply": "……老球手都这么说。"},
					{"text": "九十度。", "correct": false, "reply": "那是滑着撞的时候。我是滚着的。"},
					{"text": "看心情。", "correct": false, "reply": "我没有心情。我只有旋转。"},
				],
			},
			{
				"prompt": "有没有办法，一出杆就不滑？",
				"options": [
					{"text": "打高一点。", "correct": true, "reply": "高到 7R/5。打在那里，我一出去就在滚。"},
					{"text": "（等它自己滚起来）", "correct": true, "reply": "也行。慢一点，但会到的。"},
					{"text": "打低一点。", "correct": false, "reply": "那我会往回转。是另一种滑。"},
				],
			},
		],
	},
	"coupled_osc": {
		"intro": "大的慢，小的快。我们手拉着手。",
		"ready": "我们一起动的样子，你看清了。",
		"understand_outro": "我们停在各自的位置。弹簧还连着。",
		"defeat_outro": "弹簧松了。我们一颗一颗停了下来。",
		"rounds": [
			{
				"prompt": "你盯着哪一颗看？",
				"options": [
					{"text": "我看你们一整圈。", "correct": true, "reply": "……对。单看哪一颗，都看不懂我们。"},
					{"text": "最大的那颗。", "correct": false, "reply": "它动得慢。可它不是全部。"},
					{"text": "（数珠子有几颗）", "correct": false, "reply": "数清楚了，还是不知道我们怎么动。"},
				],
			},
			{
				"prompt": "有时候，我们全都往同一边走。",
				"options": [
					{"text": "像一阵很长的呼吸。", "correct": true, "reply": "嗯。很慢，很整齐。"},
					{"text": "那是最低的频率。", "correct": true, "reply": "对。大家一起，就慢下来了。"},
					{"text": "那你们在偷懒。", "correct": false, "reply": "不是偷懒。是步调一致。"},
				],
			},
			{
				"prompt": "有时候，相邻的两颗反着走。",
				"options": [
					{"text": "大的和小的，谁也不让。", "correct": true, "reply": "……所以很快。"},
					{"text": "那是在吵架。", "correct": false, "reply": "有点像。可吵得很有规律。"},
					{"text": "那会散架的。", "correct": false, "reply": "弹簧拉着呢。散不了。"},
				],
			},
			{
				"prompt": "要是把一颗大的按住呢？",
				"options": [
					{"text": "别的照样会动。", "correct": true, "reply": "……嗯。有一个频率，跟它多重一点关系也没有。"},
					{"text": "（按住一颗试试）", "correct": true, "reply": "……你看，我们还在动。"},
					{"text": "全都停下。", "correct": false, "reply": "不会的。我们不是只靠它。"},
				],
			},
		],
	},
	"hemisphere": {
		"intro": "我在最高的地方。往哪边都是下坡。",
		"ready": "快到那个角度了。你看得出来吧。",
		"understand_outro": "我离开球面了。半球还在那里，一点没变。",
		"defeat_outro": "我落下去了。半球还在那里。",
		"rounds": [
			{
				"prompt": "我在顶上。一动，就会滑下去。",
				"options": [
					{"text": "那就慢慢滑。", "correct": true, "reply": "……嗯。一开始，真的很慢。"},
					{"text": "别动就不会滑。", "correct": false, "reply": "顶上这一点，谁都待不久。"},
					{"text": "（把它按在球面上）", "correct": false, "reply": "按住了，我也还是想下去。"},
				],
			},
			{
				"prompt": "越往下，半球托我的力越小。",
				"options": [
					{"text": "因为你越来越快。", "correct": true, "reply": "对。快到一定程度，它就弯不住我了。"},
					{"text": "越往下越托得住。", "correct": false, "reply": "反了。越往下，它越托不住。"},
					{"text": "它不想托你了。", "correct": false, "reply": "不是不想。是托不住。"},
				],
			},
			{
				"prompt": "它托不住的那一刻，我就离开。",
				"options": [
					{"text": "N 等于零的时候。", "correct": true, "reply": "……对。不用谁推，我自己就走了。"},
					{"text": "不是摔下去。", "correct": true, "reply": "嗯。是到了，该走了。"},
					{"text": "你会一直贴着。", "correct": false, "reply": "贴不住的。到了那个角度，就得分开。"},
				],
			},
			{
				"prompt": "你猜，那是多大的角度？",
				"options": [
					{"text": "余弦是三分之二。", "correct": true, "reply": "……你知道。cos θ = 2/3。"},
					{"text": "（按 arccos 三分之二）", "correct": true, "reply": "48.2 度。你的计算器，还挺好用。", "requires_item": "fx82ex"},
					{"text": "四十五度。", "correct": false, "reply": "再往下一点。"},
					{"text": "九十度。", "correct": false, "reply": "到不了那儿。早就离开了。"},
				],
			},
			{
				"prompt": "重力换了方向。顶，也换了位置。",
				"options": [
					{"text": "那就从新的顶再滑。", "correct": true, "reply": "……嗯。哪边是顶，我就从哪边出发。"},
					{"text": "那你就不用走了。", "correct": false, "reply": "要走的。只是换个方向走。"},
					{"text": "（跳到它对面）", "correct": false, "reply": "对面也是下坡。"},
				],
			},
		],
	},
	"accel_boss": {
		"intro": "你追上来了。可你一停下，就又会被落下。",
		"missing_req": "风、转轴、倒立的杆，你还没都懂。现在听不见我。",
		"ready": "我慢下来了。你想说什么，现在就说。",
		"understand_outro": "你从来不是被我拖着走。是你自己，换了状态。",
		"defeat_outro": "你追上我了。现在，换你往前走。",
		"rounds": [
			{
				"prompt": "你一路都在追我。追得累吗？",
				"options": [
					{"text": "累。可停不下来。", "correct": true, "reply": "嗯。停不下来，也是一种惯性。"},
					{"text": "（站稳，一动不动）", "correct": false, "reply": "那你就一直待在原地。这也是惯性。"},
					{"text": "我在追速度。", "correct": false, "reply": "速度不是我。我是它的变化。"},
				],
			},
			{
				"prompt": "想保持原状的，不只是物体。",
				"options": [
					{"text": "还有我。", "correct": true, "reply": "……嗯。你一路上，也是这样。"},
					{"text": "只有物体。", "correct": false, "reply": "你再想想，这一路你变过几次。"},
					{"text": "还有你。", "correct": false, "reply": "我？我从来不保持什么。"},
				],
			},
			{
				"prompt": "力推一下，我就出现。为什么？",
				"options": [
					{"text": "因为 F 等于 ma。", "correct": true, "reply": "对。力在哪儿，我就在哪儿。"},
					{"text": "你是它留下的变化。", "correct": true, "reply": "……嗯。它推过的地方，都有我。"},
					{"text": "因为你跑得快。", "correct": false, "reply": "跑得快的是速度。我只管它变不变。"},
				],
			},
			{
				"prompt": "同样的力。质量越大，我就越小。",
				"options": [
					{"text": "重的东西不爱变。", "correct": true, "reply": "……对。越重，越想保持原样。"},
					{"text": "（算 F 除以 m）", "correct": true, "reply": "算对了。别忘了，我还有方向。", "requires_item": "fx991"},
					{"text": "越重越快。", "correct": false, "reply": "反了。越重，越难推动。"},
				],
			},
			{
				"prompt": "我往哪边加速，就有一股力把你往反方向按。",
				"options": [
					{"text": "像重力一样。", "correct": true, "reply": "……对。站在我身上，那就是你的重力。"},
					{"text": "那是你在推我。", "correct": false, "reply": "我没碰你。是你还想待在原来的地方。"},
					{"text": "（跳起来躲开）", "correct": false, "reply": "跳起来也没用。在我身上，下就是那边。"},
				],
			},
			{
				"prompt": "转弯的时候，我会分成两份。",
				"options": [
					{"text": "一份沿着路走。", "correct": true, "reply": "另一份，指向弯心。"},
					{"text": "一份往前，一份向心。", "correct": true, "reply": "……嗯。合起来，才是我。"},
					{"text": "转弯用不着你。", "correct": false, "reply": "匀速转弯，我也在。只是全都指向里面。"},
				],
			},
			{
				"prompt": "你知道了吧。一直拖着你走的，是谁？",
				"options": [
					{"text": "是我自己。", "correct": true, "reply": "……对。我只是你改变的样子。"},
					{"text": "（不再抵抗它的推动）", "correct": true, "reply": "……嗯。就这样。"},
					{"text": "是你。", "correct": false, "reply": "我只是记下了你的变化。"},
					{"text": "（比它跑得更快）", "correct": false, "reply": "快，不等于变。"},
				],
			},
		],
	},
	"virtual_work": {
		"intro": "想象你挪了一点点。不用真的动。",
		"hp_gate_line": "我还太实了。等我轻一点，再来想象。",
		"ready": "这一步，你已经想清楚了。",
		"understand_outro": "我收回去了。这一步，本来就没有真的走。",
		"defeat_outro": "我散了。这一步，本来就是虚的。",
		"rounds": [
			{
				"prompt": "想象你沿着轨道挪了一点。时间不走。",
				"options": [
					{"text": "（沿着轨道，想象挪一下）", "correct": true, "reply": "……对。只在想象里，不用真的动。"},
					{"text": "（真的往前走一步）", "correct": false, "reply": "那是实的。我要虚的。"},
					{"text": "时间怎么会不走？", "correct": false, "reply": "这一步里，它就是不走。同一时刻，挪一下。"},
				],
			},
			{
				"prompt": "墙一直在推你。它做了多少功？",
				"options": [
					{"text": "零。它和挪动垂直。", "correct": true, "reply": "……对。N 和 δr 永远垂直。"},
					{"text": "不用算，它不做功。", "correct": true, "reply": "嗯。所以它有多大，你也不用知道。"},
					{"text": "很多，推得很用力。", "correct": false, "reply": "推得再用力，方向垂直，也是零。"},
				],
			},
		],
	},
	"lagrangian": {
		"intro": "动起来的，减去藏起来的。这就是我。",
		"hp_gate_line": "我还在两个井之间乱跳。等我停一停。",
		"ready": "整条路，你都看到了。",
		"understand_outro": "我停在井底了。动能和势能，都安静下来了。",
		"defeat_outro": "我落进一个井里，不再跳了。",
		"rounds": [
			{
				"prompt": "动起来的，减去藏起来的。你知道那是什么吗？",
				"options": [
					{"text": "T 减 V。", "correct": true, "reply": "……对。动能，减势能。"},
					{"text": "动能减势能。", "correct": true, "reply": "嗯。不是加。是减。"},
					{"text": "能量。", "correct": false, "reply": "那是加起来的。我是减出来的。"},
				],
			},
			{
				"prompt": "从这里到那里，有很多条路。哪条是真的？",
				"options": [
					{"text": "稍微偏一点都不变的那条。", "correct": true, "reply": "……对。不一定最短。是驻值。"},
					{"text": "最短的那条。", "correct": false, "reply": "很多人这么说。其实是「不变」，不是「最短」。"},
					{"text": "（只看眼前这一步）", "correct": false, "reply": "一步一步看，也能走到。我看的是整条。"},
				],
			},
			{
				"prompt": "两个井中间隔着一道坎。你要落在哪边？",
				"options": [
					{"text": "看完整条路再决定。", "correct": true, "reply": "……嗯。起点和终点，一起定下来。"},
					{"text": "（把两边的井填平）", "correct": false, "reply": "填平了，就没有我了。"},
					{"text": "随便哪边。", "correct": false, "reply": "两边都行。可路，不一样。"},
				],
			},
		],
	},
	"hamilton_jacobi": {
		"intro": "看这些波纹。你的路，总是垂直地穿过它们。",
		"hp_gate_line": "波纹太密了。等它们散开一点。",
		"ready": "你顺着法线走过来了。",
		"understand_outro": "最后一道波纹漾开了。你的路，穿过了它。",
		"defeat_outro": "波纹一圈一圈地淡了下去。",
		"rounds": [
			{
				"prompt": "每一道波纹上，有一样东西处处相等。",
				"options": [
					{"text": "作用量。", "correct": true, "reply": "……对。同一道上，S 处处一样。"},
					{"text": "高度。", "correct": false, "reply": "那是等高线。不过，很像。"},
					{"text": "水。", "correct": false, "reply": "这里没有水。只有 S。"},
				],
			},
			{
				"prompt": "你的路，和波纹是什么关系？",
				"options": [
					{"text": "垂直地穿过。", "correct": true, "reply": "嗯。永远沿着法线。"},
					{"text": "像光线穿过波前。", "correct": true, "reply": "……对。粒子的路，是光的路换个说法。"},
					{"text": "沿着波纹绕。", "correct": false, "reply": "那样绕一圈，S 一点也没变。"},
				],
			},
			{
				"prompt": "时间走一步，波纹就往外推一圈。推多少？",
				"options": [
					{"text": "能量说了算。", "correct": true, "reply": "……对。∂S/∂t 加上 H，等于零。"},
					{"text": "越推越多。", "correct": false, "reply": "不一定。能量不变，每一步就推得一样多。"},
					{"text": "（去找波的源头）", "correct": false, "reply": "源头在起点。可路，在前面。"},
				],
			},
		],
	},
	"poisson_bracket": {
		"intro": "q 和 p，放在一起才有意义。",
		"hp_gate_line": "括号还合不上。先让我松一点。",
		"ready": "你站在相空间里了。",
		"understand_outro": "括号合上了。里面剩下一个零。",
		"defeat_outro": "括号断开了。q 和 p 各走各的。",
		"rounds": [
			{
				"prompt": "只告诉你 q，你知道它接下来去哪吗？",
				"options": [
					{"text": "不知道，还要 p。", "correct": true, "reply": "……对。位置和动量，一起才够。"},
					{"text": "知道。", "correct": false, "reply": "只有位置，猜不出下一刻。"},
					{"text": "（把 p 扔掉）", "correct": false, "reply": "扔掉了，就少了一半的世界。"},
				],
			},
			{
				"prompt": "把 q 和 p 放进我里面，会得到什么？",
				"options": [
					{"text": "1。", "correct": true, "reply": "……对。{q, p} = 1。不多不少。"},
					{"text": "0。", "correct": false, "reply": "q 和自己才是 0。和 p，是 1。"},
					{"text": "q 乘 p。", "correct": false, "reply": "不是乘。是一种更讲究的配对。"},
				],
			},
			{
				"prompt": "和 H 放进来，得零的东西，会怎么样？",
				"options": [
					{"text": "它一直不变。", "correct": true, "reply": "……嗯。那就是守恒量。"},
					{"text": "它守恒。", "correct": true, "reply": "对。{f, H} = 0。它会一直在。"},
					{"text": "它消失了。", "correct": false, "reply": "得零，不是消失。是它不会变。"},
				],
			},
		],
	},
	"noether": {
		"intro": "我一直都一样。所以有些东西，一直都在。",
		"missing_req": "四个符号，你还没都懂。我说的话，你还接不住。",
		"hp_gate_line": "我还在不停地变换。等我停在一个样子上。",
		"ready": "三种不变，你都看见了。",
		"understand_outro": "一种对称，一个守恒。一直是同一件事。",
		"defeat_outro": "我散开了。守恒的那些，还留在你身上。",
		"rounds": [
			{
				"prompt": "把我整个平移一下，你还认得出我吗？",
				"options": [
					{"text": "认得。你没变。", "correct": true, "reply": "……所以动量，一直都在。"},
					{"text": "认不出了。", "correct": false, "reply": "再看一次。哪儿都没变。"},
					{"text": "（把它推离原位）", "correct": false, "reply": "推开了，我还是我。"},
				],
			},
			{
				"prompt": "转一个角度呢？",
				"options": [
					{"text": "还是一样。", "correct": true, "reply": "……所以角动量，一直都在。"},
					{"text": "圆心不在乎方向。", "correct": true, "reply": "嗯。每个方向，都一样。"},
					{"text": "转了就不一样了。", "correct": false, "reply": "你转着看看。我没变。"},
				],
			},
			{
				"prompt": "今天的我，和明天的我，一样吗？",
				"options": [
					{"text": "一样。", "correct": true, "reply": "……所以能量，一直都在。"},
					{"text": "（找出它不变的地方）", "correct": true, "reply": "你找到了。三个地方，是同一件事。"},
					{"text": "明天会更好。", "correct": false, "reply": "明天，也是一样。"},
				],
			},
		],
	},
	"fake_a": {
		"intro": "……这里没有力。我站不住。",
		"defeat_outro": "……我找不到能推的东西。就这样吧。",
		"rounds": [],
	},
	"lv1_friction": {
		"intro": "别滑。你一滑，我就往回拽。",
		"ready": "不滑了。我也没事做了。",
		"understand_outro": "你不滑，我就松手了。",
		"defeat_outro": "我被磨没了。地面还在。",
		"rounds": [
			{
				"prompt": "你在滑。我得拽住你。",
				"options": [
					{"text": "（停下来，不再滑动）", "correct": true, "reply": "……不滑了？那我也不用拽了。"},
					{"text": "（加速甩开它）", "correct": false, "reply": "你再快，我也拽得一样狠。"},
					{"text": "（用力蹭它一下）", "correct": false, "reply": "蹭得越多，我越在。"},
				],
			},
			{
				"prompt": "我只在有接触的地方出现。",
				"options": [
					{"text": "所以你去不了别处。", "correct": true, "reply": "嗯。枯树草丛后面那条路，不讲受力，也没有接触面。"},
					{"text": "哪儿都有接触面。", "correct": false, "reply": "枯树草丛后面就没有。那条路，不讲受力。"},
					{"text": "你真烦。", "correct": false, "reply": "有我，你才站得住。"},
				],
			},
		],
	},
	"lv1_constraint": {
		"intro": "轨道在哪，你就只能在哪。这件事归我管。",
		"ready": "你没和轨道较劲。我也松一点。",
		"understand_outro": "我松开了。轨道还在原处。",
		"defeat_outro": "我被求出来了。多大，朝哪，一清二楚。",
		"rounds": [
			{
				"prompt": "你想离开轨道吗？",
				"options": [
					{"text": "（沿着轨道走）", "correct": true, "reply": "……那我就不用使劲了。"},
					{"text": "（从轨道上跳出去）", "correct": false, "reply": "跳不出去。我会拉住你。"},
					{"text": "（去拆掉轨道）", "correct": false, "reply": "拆了轨道，我就没了。你也没路了。"},
				],
			},
			{
				"prompt": "别人都得先把我求出来，才能往下算。",
				"options": [
					{"text": "你很重要。", "correct": true, "reply": "……可另一侧有人说，约束不做功，不用求我。"},
					{"text": "也不一定要求你。", "correct": true, "reply": "嗯。另一侧有人说，约束不做功。我头一回听说。"},
					{"text": "你很好求。", "correct": false, "reply": "有时候好求。有时候，写满一页都求不出来。"},
				],
			},
		],
	},
	"lv1_coord_q": {
		"intro": "我是什么都行。角度、长度，说得清你在哪就行。",
		"ready": "你挑好坐标了。",
		"understand_outro": "我换个参数，去别处了。",
		"defeat_outro": "我被代进去了。答案出来了。",
		"rounds": [
			{
				"prompt": "你想用什么来描述自己？",
				"options": [
					{"text": "挑一个顺手的。", "correct": true, "reply": "……对，挑顺手的那个就好。"},
					{"text": "（只认 x、y、z）", "correct": false, "reply": "也行。就是有时候，会写得很长。"},
					{"text": "（把它四舍五入）", "correct": false, "reply": "我不是一个数。我是你在哪儿。"},
				],
			},
			{
				"prompt": "有人走路，不用直角坐标。",
				"options": [
					{"text": "谁？", "correct": true, "reply": "枯树草丛后面的人。他们叫我的名字。"},
					{"text": "用角度也行。", "correct": true, "reply": "嗯。枯树草丛后面，就有人那样走。"},
					{"text": "不可能。", "correct": false, "reply": "枯树草丛后面，就有这样的路。"},
				],
			},
		],
	},
	"lv1_mom_p": {
		"intro": "我跟着 q。它是谁，我就是谁的那一半。",
		"ready": "你看出我们是一对了。",
		"understand_outro": "我去找 q 了。它不会走远。",
		"defeat_outro": "我散了。q 还会再配一个我。",
		"rounds": [
			{
				"prompt": "你觉得我是什么？",
				"options": [
					{"text": "你和 q 是一对。", "correct": true, "reply": "……对。我只对 q 负责。"},
					{"text": "p 就是 mv。", "correct": false, "reply": "有时候是。换个 q，我就不是了。"},
					{"text": "（单独拎出它）", "correct": false, "reply": "单独的我，说不清什么。"},
				],
			},
			{
				"prompt": "尽头有一扇方形的门。你知道吗？",
				"options": [
					{"text": "还有别的门吗？", "correct": true, "reply": "还有一扇圆的。讲对称和守恒。"},
					{"text": "只有那一扇。", "correct": false, "reply": "不止。还有一扇圆的，讲对称和守恒。"},
					{"text": "（不理它）", "correct": false, "reply": "……尽头还有一扇圆门。我只是说一声。"},
				],
			},
		],
	},
}

static func has_entry(npc_id: String) -> bool:
	return DATA.has(npc_id)

static func entry_of(npc_id: String) -> Dictionary:
	return DATA.get(npc_id, {})

static func round_of(npc_id: String, round_idx: int) -> Dictionary:
	var e: Dictionary = DATA.get(npc_id, {})
	var rounds: Array = e.get("rounds", [])
	if rounds.is_empty():
		return {}
	return rounds[clampi(round_idx, 0, rounds.size() - 1)]

static func filtered_options(npc_id: String, round_idx: int, inv: Object = null) -> Array:
	var r := round_of(npc_id, round_idx)
	var raw: Array = r.get("options", [])
	var out: Array = []
	for opt in raw:
		var req := String(opt.get("requires_item", ""))
		if req != "":
			var has_it := false
			if inv != null and inv.has_method("count_of"):
				has_it = int(inv.call("count_of", req)) > 0
			if not has_it:
				continue
		out.append(opt)
	# 按 (npc_id, round_idx) 确定性均匀打乱选项顺序，避免正确项总是排在第一个
	if out.size() > 1:
		var rng := RandomNumberGenerator.new()
		rng.seed = (npc_id + "#" + str(round_idx)).hash() ^ 0x5A3C9E17
		for i in range(out.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var tmp = out[i]
			out[i] = out[j]
			out[j] = tmp
	return out
