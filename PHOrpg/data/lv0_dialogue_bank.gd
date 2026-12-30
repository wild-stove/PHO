class_name Lv0DialogueBank
extends RefCounted
## 第 0 章《高树（数）》全部 13 个战斗单位的正式台词与按轮寻思剧本库（严格按 PHO/Lv0/Lv0_文案定稿.md 落盘）。
## 支持每轮 2~4 个选项、多个正确项、按选项独立回应、以及持有物品条件选项（如 fx991）。

const DATA := {
	"int_face": {
		"intro": "我负责累积。",
		"ready": "* ∫面 不再排出新的公式了。",
		"understand_outro": "你懂了。",
		"defeat_outro": "……算对了。",
		"rounds": [
			{
				"prompt": "我把很小的东西，一点一点加起来。",
				"options": [
					{"text": "加起来之后呢？", "correct": true, "reply": "之后，它们就成了一个整体。"},
					{"text": "直接告诉我结果。", "correct": false, "reply": "结果是 F(b) − F(a)。可那不是我。"},
					{"text": "（数一数有几个字符）", "correct": false, "reply": "数不完的。我要的是无穷多个，无穷小的。"},
				],
			},
		],
	},
	"partial": {
		"intro": "我负责变化。",
		"ready": "* ∂面 的棱角，第一次全都朝向了你。",
		"understand_outro": "你懂了。",
		"defeat_outro": "……变化太快了。",
		"rounds": [
			{
				"prompt": "我一次只看一个方向。其它的，我当它们不动。",
				"options": [
					{"text": "所以你看得很清楚。", "correct": true, "reply": "对。一次只看一件事，就不会乱。"},
					{"text": "那你不会漏掉什么吗？", "correct": false, "reply": "会。所以我有很多个面。"},
					{"text": "三个乘起来不是 1 吗？", "correct": false, "reply": "是 −1。第一次见我的人，都这么以为。"},
				],
			},
		],
	},
	"lim": {
		"intro": "你追不上我。",
		"ready": "* lim 停了下来。第一次，它没有继续靠近。",
		"understand_outro": "你到了。",
		"defeat_outro": "……你直接把 x 代进去了。你到了。用了一种我不喜欢的方式。",
		"rounds": [
			{
				"prompt": "我一直在靠近……但从不抵达。",
				"options": [
					{"text": "那你累吗？", "correct": true, "reply": "……没有人问过这个。不累。靠近，本来就是我。"},
					{"text": "我走过去就行了。", "correct": false, "reply": "你走一步，我就退一半。"},
					{"text": "（伸手去碰它）", "correct": false, "reply": "差一点。永远差一点。"},
				],
			},
			{
				"prompt": "你确定你看到的是我吗？",
				"options": [
					{"text": "我看到的，是你要去的地方。", "correct": true, "reply": "……对。大家总是只记得 L。"},
					{"text": "你不就是 lim 三个字母吗？", "correct": false, "reply": "那是我的名字，不是我。"},
					{"text": "眼见为实。", "correct": false, "reply": "在我这里，眼见的从来不是终点。"},
				],
			},
			{
				"prompt": "要是分子分母一起趋于零，你怎么办？",
				"options": [
					{"text": "上下一起求导。", "correct": true, "reply": "洛必达。……你学过。"},
					{"text": "换个看法，再看一次。", "correct": true, "reply": "嗯。换个看法，0/0 也会有答案。"},
					{"text": "那就是零。", "correct": false, "reply": "零除以零，可不是零。"},
					{"text": "跳过这题。", "correct": false, "reply": "考场上，很多人这么做。"},
				],
			},
			{
				"prompt": "有人说，我只是个近似。",
				"options": [
					{"text": "近到足够近，就是精确。", "correct": true, "reply": "……你比他们懂我。"},
					{"text": "近似就是不准。", "correct": false, "reply": "那你身边没有一样东西是准的。"},
					{"text": "谁说的？我去找他。", "correct": false, "reply": "一个后来写出 ε 和 δ 的人。……他其实是在帮我。"},
				],
			},
			{
				"prompt": "我永远到不了。这样也没关系吗？",
				"options": [
					{"text": "没关系。你一直在路上。", "correct": true, "reply": "……"},
					{"text": "到不了就没有意义。", "correct": false, "reply": "那所有的无穷，都没有意义了。"},
					{"text": "我替你走完最后一步。", "correct": false, "reply": "最后一步，不存在。"},
				],
			},
			{
				"prompt": "……",
				"options": [
					{"text": "（安静地等它）", "correct": true, "reply": "……你懂了。"},
					{"text": "（往前迈一步）", "correct": false, "reply": "* 它退了半步。"},
				],
			},
		],
	},
	"i": {
		"intro": "你以为只有实数？",
		"missing_req": "你连靠近都没懂，怎么懂旋转？",
		"ready": "你懂了。* i 的残影和本体，重合在了一起。",
		"understand_outro": "你进入了复平面。",
		"defeat_outro": "……你给我取了模。只剩下长度，方向全没了。",
		"rounds": [
			{
				"prompt": "我在旋转，你看不见。",
				"options": [
					{"text": "因为你转进了另一个方向。", "correct": true, "reply": "……和你熟悉的所有方向都垂直。"},
					{"text": "你明明在原地。", "correct": false, "reply": "在实数轴上看，确实是这样。"},
					{"text": "转慢一点。", "correct": false, "reply": "θ 不归我管。"},
				],
			},
			{
				"prompt": "我平方之后，是负一。你害怕吗？",
				"options": [
					{"text": "有点。但我也想知道为什么。", "correct": true, "reply": "害怕了，还想知道。很好。"},
					{"text": "那很酷。", "correct": true, "reply": "……你是第一个这么说的。"},
					{"text": "不可能，平方不会是负的。", "correct": false, "reply": "数学老师也是这么开头的。"},
				],
			},
			{
				"prompt": "e^{iθ}……你想起什么了吗？",
				"options": [
					{"text": "转一圈。", "correct": true, "reply": "嗯。一个圆。"},
					{"text": "cos θ + i sin θ。", "correct": true, "reply": "你背下来了。……背下来，也是一种记得。"},
					{"text": "想不起来。", "correct": false, "reply": "没关系。会想起来的。"},
				],
			},
			{
				"prompt": "大家叫我「虚」。",
				"options": [
					{"text": "可你一直都在。", "correct": true, "reply": "……谢谢。"},
					{"text": "因为你不存在。", "correct": false, "reply": "那交流电也不存在吗？"},
					{"text": "这名字是笛卡尔起的。", "correct": false, "reply": "是他。他其实是在笑话我。"},
				],
			},
			{
				"prompt": "没有我，有些方程永远没有解。",
				"options": [
					{"text": "是你让它们完整了。", "correct": true, "reply": "……代数基本定理。你还记得。"},
					{"text": "那就让它们无解好了。", "correct": false, "reply": "那这棵树会少掉一半。"},
				],
			},
			{
				"prompt": "θ 等于 π 的时候，会发生一件很美的事。",
				"options": [
					{"text": "e^{iπ} + 1 = 0。", "correct": true, "reply": "五个最重要的数，在同一行里。"},
					{"text": "（静静地看它转半圈）", "correct": true, "reply": "……你看到了。"},
					{"text": "π 就是 180 度。", "correct": false, "reply": "……对。但你漏掉了美的那部分。"},
				],
			},
			{
				"prompt": "……",
				"options": [
					{"text": "（跟着它一起转）", "correct": true, "reply": "……你到了。"},
					{"text": "（停下来等它）", "correct": false, "reply": "我停不下来。旋转就是我。"},
				],
			},
		],
	},
	"fusion": {
		"intro": "变化。",
		"missing_req": "你还没懂靠近，也没懂旋转。我们，你懂不了。",
		"ready": "* 融合体的上半与下半，第一次安静地对齐了。",
		"understand_outro": "你懂了。",
		"defeat_outro": "……你算出来了。",
		"rounds": [
			{
				"prompt": "你看到的每一个瞬间，都是我。",
				"options": [
					{"text": "可是瞬间连起来，就是一整段。", "correct": true, "reply": "∫：……那一整段，是我的。"},
					{"text": "瞬间没有意义。", "correct": false, "reply": "∂：没有瞬间，就没有速度。"},
				],
			},
			{
				"prompt": "我把它拆开，它就再也不完整了。",
				"options": [
					{"text": "拆开，是为了看清楚。", "correct": true, "reply": "∂：……嗯。"},
					{"text": "∫ 会把它拼回去的。", "correct": true, "reply": "∫：我会的。只差一个常数。"},
					{"text": "那你别拆了。", "correct": false, "reply": "∂：我停不下来。变化不会停。"},
				],
			},
			{
				"prompt": "常数去哪了？我看不见它。",
				"options": [
					{"text": "它们跑到树根去了。", "correct": true, "reply": "∂：……原来那些 +C，是这么来的。"},
					{"text": "在边界条件里。", "correct": true, "reply": "∫：……你知道去哪里找它。"},
					{"text": "常数不重要。", "correct": false, "reply": "∫：对我来说，很重要。"},
				],
			},
			{
				"prompt": "我把一切都收起来。从 a 到 b。",
				"options": [
					{"text": "你记得它走过的每一步。", "correct": true, "reply": "∫：每一步。哪怕很小。"},
					{"text": "我只关心 F(b) − F(a)。", "correct": false, "reply": "∫：大家都只关心这个。"},
				],
			},
			{
				"prompt": "要是没有 ∂，我就只能一个一个地加。",
				"options": [
					{"text": "所以你需要它。", "correct": true, "reply": "∫：……嗯。我需要它。"},
					{"text": "那你就变成 Σ 了。", "correct": true, "reply": "∫：……那个人。它在终点等你，对吗？"},
					{"text": "那也挺好。", "correct": false, "reply": "∫：无穷多项，加到天亮也加不完。"},
				],
			},
			{
				"prompt": "你在树下学到的东西，都在我这里。",
				"options": [
					{"text": "我记得每一层。", "correct": true, "reply": "∫：我也记得。"},
					{"text": "我只是爬上来了而已。", "correct": false, "reply": "∫：爬，也是一种累积。"},
				],
			},
			{
				"prompt": "一个信号，可以被拆成无数个频率。",
				"options": [
					{"text": "也能从频率拼回来。", "correct": true, "reply": "……对。来回都可以。"},
					{"text": "拆开就回不去了。", "correct": false, "reply": "在我们这里，回得去。"},
				],
			},
			{
				"prompt": "时间里的你，和频率里的你，是同一个人吗？",
				"options": [
					{"text": "是。只是换了一种看法。", "correct": true, "reply": "……这就是变换。"},
					{"text": "（看看自己的两个影子）", "correct": true, "reply": "两个都是你。"},
					{"text": "不是。", "correct": false, "reply": "那你一直在弄丢自己。"},
				],
			},
			{
				"prompt": "我们是互逆的。你呢？",
				"options": [
					{"text": "我也在变化，也在累积。", "correct": true, "reply": "……那你也是我们的一部分。"},
					{"text": "我不知道。", "correct": true, "reply": "不知道，就接着寻思。"},
					{"text": "我只是个做题的人。", "correct": false, "reply": "做题的人，也会被这道题改变。"},
				],
			},
			{
				"prompt": "……",
				"options": [
					{"text": "（站到它们中间）", "correct": true, "reply": "你懂了。"},
					{"text": "（掏出计算器）", "correct": false, "reply": "……那东西，算不出这个。", "requires_item": "fx991"},
					{"text": "（后退一步）", "correct": false, "reply": "* 上半和下半，又分开了一点。"},
				],
			},
		],
	},
	"matrix": {
		"intro": "我们负责变换。",
		"ready": "* 矩阵方块 停止旋转，每个元素都安静地待在自己的位置上。",
		"understand_outro": "你懂了。",
		"defeat_outro": "……逐项算完了。九个数，一个都没错。可你没看见，我们是一个整体。",
		"rounds": [
			{
				"prompt": "我们负责变换。你想被变成什么？",
				"options": [
					{"text": "我想保持原样。", "correct": true, "reply": "那就是单位矩阵，对角线全是 1。……很少有人这么选。"},
					{"text": "变强一点。", "correct": false, "reply": "我们只做线性的事。"},
					{"text": "随便。", "correct": false, "reply": "「随便」不是一个矩阵。"},
				],
			},
			{
				"prompt": "我们有很多个元素，但我们是一个整体。",
				"options": [
					{"text": "就像一个班。", "correct": true, "reply": "……对。每个人都有自己的行和列。"},
					{"text": "那我一个一个算。", "correct": false, "reply": "可以。但你会错过整体。"},
				],
			},
			{
				"prompt": "找到对的基，我们就会变得很简单。",
				"options": [
					{"text": "只剩下对角线。", "correct": true, "reply": "P⁻¹AP = Λ。你看到了我们最安静的样子。"},
					{"text": "换个角度看你们。", "correct": true, "reply": "对。换个基，就是换个角度。"},
					{"text": "我先算行列式。", "correct": false, "reply": "……那只是我们的一个数。"},
				],
			},
			{
				"prompt": "有些方向，被我们变换之后，方向不变。",
				"options": [
					{"text": "它们很固执。", "correct": true, "reply": "……也可以这么说。"},
					{"text": "特征向量。", "correct": true, "reply": "嗯。它们是我们最诚实的部分。"},
					{"text": "不可能。", "correct": false, "reply": "你可以试着把我们对角化。"},
				],
			},
			{
				"prompt": "要是行列式等于零，我们就会把空间压扁。",
				"options": [
					{"text": "那就变不回去了。", "correct": true, "reply": "……对。不可逆。我们也害怕这个。"},
					{"text": "那就再乘一次。", "correct": false, "reply": "压扁的东西，乘多少次都回不来。"},
				],
			},
			{
				"prompt": "……",
				"options": [
					{"text": "（把自己当成一个向量，交给它们）", "correct": true, "reply": "你懂了。"},
					{"text": "（试着转置它们）", "correct": false, "reply": "转过来，我们还是我们。"},
				],
			},
		],
	},
	"grad": {
		"intro": "方向，全是方向。",
		"ready": "* ▽ 不再乱指了。它在等你自己选一个方向。",
		"understand_outro": "你懂了。",
		"defeat_outro": "……三个分量你全求出来了。可你没问我，为什么要指向那里。",
		"rounds": [
			{
				"prompt": "方向，全是方向。你往哪走？",
				"options": [
					{"text": "往变化最快的地方。", "correct": true, "reply": "……梯度。你和我一样。"},
					{"text": "随便走走。", "correct": false, "reply": "随便哪个方向，都有一个梯度。"},
					{"text": "往下。", "correct": false, "reply": "那是负梯度。……也行，很多算法都这么走。"},
				],
			},
			{
				"prompt": "我作用在标量上，就得到方向。作用在向量上……",
				"options": [
					{"text": "就能看见它往外流。", "correct": true, "reply": "散度。有的地方在涌出来，有的地方在流进去。"},
					{"text": "就能看见它在转。", "correct": true, "reply": "旋度。……你看到了我的另一面。"},
					{"text": "就会出错。", "correct": false, "reply": "不会出错。你只是还没见过。"},
				],
			},
			{
				"prompt": "旋度的散度，永远是零。",
				"options": [
					{"text": "转着圈的东西，不会凭空多出来。", "correct": true, "reply": "……对。"},
					{"text": "为什么？", "correct": false, "reply": "这个，要你自己慢慢想。"},
				],
			},
			{
				"prompt": "换了坐标系，我就变得很复杂。",
				"options": [
					{"text": "因为每个方向的尺子不一样长。", "correct": true, "reply": "拉梅系数，h₁、h₂、h₃。你知道我为什么变复杂了。"},
					{"text": "那就别换。", "correct": false, "reply": "球、圆柱、树干……这个世界不全是直角。"},
				],
			},
			{
				"prompt": "在直角坐标里，h 全都等于 1。",
				"options": [
					{"text": "所以在那里，你最简单。", "correct": true, "reply": "嗯。那是我小时候的样子。"},
					{"text": "那其它坐标系都是错的。", "correct": false, "reply": "它们只是更老实地描述了弯曲。"},
				],
			},
			{
				"prompt": "……",
				"options": [
					{"text": "（停下来，感受哪边最陡）", "correct": true, "reply": "你懂了。"},
					{"text": "（原地转圈）", "correct": false, "reply": "那是旋度的事。"},
				],
			},
		],
	},
	"epsdelta": {
		"intro": "ε：你永远可以找到一个 δ……",
		"missing_req": "ε：你连 lim 都没懂。  δ：……先去找它吧。",
		"ready": "* ε 和 δ 第一次同时看向了你。",
		"understand_outro": "你懂了。",
		"defeat_outro": "ε：……你直接把极限算出来了。  δ：……可是没有证明。",
		"rounds": [
			{
				"prompt": "ε：我给你一个误差。很小，很小。",
				"options": [
					{"text": "我会找到一个 δ，让它更小。", "correct": true, "reply": "δ：……你永远可以找到一个 δ。"},
					{"text": "误差无所谓。", "correct": false, "reply": "ε：在我这里，什么都有所谓。"},
				],
			},
			{
				"prompt": "ε：再小一点呢？",
				"options": [
					{"text": "那 δ 也再小一点。", "correct": true, "reply": "δ：对。你给多少，我就还多少。"},
					{"text": "不能再小了。", "correct": false, "reply": "ε：永远可以再小。"},
					{"text": "你好烦。", "correct": false, "reply": "ε：严谨就是这样的。  δ：……习惯就好。"},
				],
			},
			{
				"prompt": "δ：顺序很重要。先有它，才有我。",
				"options": [
					{"text": "先给 ε，再找 δ。", "correct": true, "reply": "δ：嗯。反过来，就全错了。"},
					{"text": "先有 δ 也行吧。", "correct": false, "reply": "ε：不行。  δ：……真的不行。"},
				],
			},
			{
				"prompt": "ε：lim 只会说「靠近」。我要你说清楚，有多近。",
				"options": [
					{"text": "你要多近，就能多近。", "correct": true, "reply": "ε：……这句话，严格。"},
					{"text": "很近很近。", "correct": false, "reply": "ε：「很近」不是一个数。"},
				],
			},
			{
				"prompt": "δ：有时候，我得非常非常小，才能让它满意。",
				"options": [
					{"text": "你一直在回应它。", "correct": true, "reply": "δ：……对。不是让步，是回应。"},
					{"text": "那你太弱了。", "correct": false, "reply": "δ：弱小，但存在。这就够了。"},
				],
			},
			{
				"prompt": "ε：我们是一对。可我们从来没碰到过彼此。",
				"options": [
					{"text": "你们中间隔着的，就是极限。", "correct": true, "reply": "δ：……你懂我们。"},
					{"text": "那你们算什么一对。", "correct": false, "reply": "δ：最重要的那种。"},
				],
			},
			{
				"prompt": "* ε 和 δ 一起看着你。",
				"options": [
					{"text": "（对它们说：「对任意的 ε……」）", "correct": true, "reply": "δ：……存在一个 δ。"},
					{"text": "（随便报一个数）", "correct": false, "reply": "ε：不够小。"},
				],
			},
		],
	},
	"contour": {
		"intro": "闭合的路，完整的积累。",
		"missing_req": "你还不认识 ∫。我只是它绕了一圈的样子。",
		"ready": "* ∮ 的转速慢了下来。路径里的点，一个接一个熄灭了。",
		"understand_outro": "你懂了。",
		"defeat_outro": "……你一段一段地积了出来。很辛苦吧。其实只要看看里面就好了。",
		"rounds": [
			{
				"prompt": "闭合的路，完整的积累。",
				"options": [
					{"text": "走了一圈，回到原点。", "correct": true, "reply": "可不是什么都没发生。"},
					{"text": "那不是白走了吗？", "correct": false, "reply": "有时候是。有时候不是。要看里面有什么。"},
				],
			},
			{
				"prompt": "如果路里面什么都没有，积分就是零。",
				"options": [
					{"text": "就像什么都没发生过。", "correct": true, "reply": "对。干干净净的一圈。"},
					{"text": "零就是没用。", "correct": false, "reply": "零，也是一个答案。"},
				],
			},
			{
				"prompt": "可是路里面有几个点，我绕不开。",
				"options": [
					{"text": "是它们决定了一切。", "correct": true, "reply": "……你说对了。"},
					{"text": "奇点。", "correct": true, "reply": "嗯。它们很重要。"},
					{"text": "把它们删掉。", "correct": false, "reply": "删不掉的。它们就是这条路的意义。"},
				],
			},
			{
				"prompt": "每一个点，都会留下一点东西。",
				"options": [
					{"text": "像走过的人留下的脚印。", "correct": true, "reply": "……我喜欢这个说法。"},
					{"text": "留数。", "correct": true, "reply": "2πi，乘上它们留下的所有东西。"},
					{"text": "垃圾。", "correct": false, "reply": "……不是垃圾。"},
				],
			},
			{
				"prompt": "我只要看看里面的点，就知道整条路的结果。",
				"options": [
					{"text": "里面决定了外面。", "correct": true, "reply": "……对。"},
					{"text": "那还走什么路。", "correct": false, "reply": "路要走完，结论才成立。"},
				],
			},
			{
				"prompt": "你从树根走到这里，也是一条路。",
				"options": [
					{"text": "我也留下了一些东西。", "correct": true, "reply": "……我知道。我都算进去了。"},
					{"text": "我还没走完。", "correct": true, "reply": "嗯。还没有闭合。"},
					{"text": "我是坐电梯上来的。", "correct": false, "reply": "……这棵树没有电梯。"},
				],
			},
			{
				"prompt": "……",
				"options": [
					{"text": "（陪它走完一整圈）", "correct": true, "reply": "你懂了。"},
					{"text": "（抄近路）", "correct": false, "reply": "近路不闭合。"},
				],
			},
		],
	},
	"series": {
		"intro": "* 级数 一项一项地冒了出来。",
		"ready": "* 级数 好像不再害怕发散了。",
		"understand_outro": "* 级数 收敛到了一个安静的数。",
		"defeat_outro": "* 级数 被截断了。后面的项，没来得及加上。",
		"rounds": [
			{
				"prompt": "加下去……加下去……我最后会变成多少？",
				"options": [
					{"text": "你会收敛的。", "correct": true, "reply": "……真的吗？"},
					{"text": "无穷大。", "correct": false, "reply": "* 级数 慌了，一口气多加了三项。"},
					{"text": "1+2+3+… = −1/12。", "correct": false, "reply": "……那是另一个世界的事。别这样吓我。"},
				],
			},
			{
				"prompt": "每一项都很小。可我还是怕。",
				"options": [
					{"text": "每一项都不大，可加起来很可观。", "correct": true, "reply": "……嗯。"},
					{"text": "怕就别加了。", "correct": false, "reply": "停不下来的。"},
				],
			},
		],
	},
	"diff": {
		"intro": "* 微分 一闪而过。",
		"ready": "* 微分 停下来看了你一眼。",
		"understand_outro": "* 微分 变成一条切线，贴着树干溜走了。",
		"defeat_outro": "* 微分 被你线性化了。",
		"rounds": [
			{
				"prompt": "我很小……小到你看不见。",
				"options": [
					{"text": "可你很重要。", "correct": true, "reply": "……是吗。"},
					{"text": "小就是没有。", "correct": false, "reply": "* 微分 气得 dy 都变大了。"},
					{"text": "dx 你好。", "correct": false, "reply": "我是 dy。dx 是我同桌。"},
				],
			},
			{
				"prompt": "我只关心这一点点。",
				"options": [
					{"text": "一点点，也是变化。", "correct": true, "reply": "……嗯。"},
					{"text": "格局小了。", "correct": false, "reply": "微分的格局，本来就是无穷小。"},
				],
			},
		],
	},
	"remainder": {
		"intro": "* 余项 躲在一长串泰勒公式后面。",
		"ready": "* 余项 终于不再躲在泰勒公式后面了。",
		"understand_outro": "* 余项 被补了回去。公式终于完整了。",
		"defeat_outro": "* 余项 被忽略了。……和往常一样。",
		"rounds": [
			{
				"prompt": "大家都把我省略掉……",
				"options": [
					{"text": "可是没有你，就不精确了。", "correct": true, "reply": "……谢谢你还记得我。"},
					{"text": "+ o(xⁿ)。", "correct": false, "reply": "……你看，你又把我省略了。"},
					{"text": "你是谁？", "correct": false, "reply": "* 余项 消失得更彻底了。"},
				],
			},
		],
	},
	"product": {
		"intro": "* 连乘 从四面八方同时冒了出来！",
		"ready": "* 连乘 慢了下来，不再疯狂翻倍了。",
		"understand_outro": "* 连乘 平静地乘完了最后一项。",
		"defeat_outro": "* 连乘 被你乘了一个零。",
		"rounds": [
			{
				"prompt": "我乘起来超快！比加法快多了！",
				"options": [
					{"text": "那你要小心零。", "correct": true, "reply": "……你怎么知道我最怕什么。"},
					{"text": "那就乘到无穷大吧！", "correct": false, "reply": "* 连乘 兴奋得又翻了一倍。"},
				],
			},
			{
				"prompt": "要是中间有一项是零……",
				"options": [
					{"text": "那就慢慢乘，一项一项地看。", "correct": true, "reply": "……嗯。"},
					{"text": "取个对数，就变成加法了。", "correct": true, "reply": "……你把我变成了级数。我居然不讨厌。"},
					{"text": "那就全没了。", "correct": false, "reply": "* 连乘 吓得缩小了一半。"},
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
