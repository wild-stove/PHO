# 单文件可拖拽工具骨架（已在本项目验证）

关键点：**SVG 的 viewBox 当作世界坐标系**（本例 5600x2040 世界格），缩放/平移只改 viewBox，
所以底图是矢量、任意缩放都清晰；拖动实体只是改它的 x/y 属性。

## HTML 结构

```html
<svg id="stage" viewBox="0 0 5600 2040">
  <g id="tree">…服务端烘好的 <polygon>…</g>   <!-- 底图 -->
  <g id="guides">…参考中心线（虚线 polyline）…</g>
  <g id="links"></g>                          <!-- 约束连线，JS 现画 -->
  <g id="maps"></g>                           <!-- 可拖实体 -->
</svg>
```

## JS 要点（原生，无依赖）

```js
var AR = CW / CH;
function fit(){                                       // 让 svg 的 CSS 尺寸保持 AR，
  var w = wrap.clientWidth, h = wrap.clientHeight;    // 这样 clientRect 与 viewBox 等比，
  var sw = Math.max(200, Math.min(w, h * AR) - 24);   // 屏幕->世界就是一个统一缩放，
  svg.style.width = sw + 'px'; svg.style.height = (sw / AR) + 'px';   // 没有 letterbox 偏移
}
function toTree(ev){                                  // 屏幕坐标 -> 世界坐标
  var r = svg.getBoundingClientRect(), s = r.width / view.w;
  return {x: view.x + (ev.clientX - r.left) / s, y: view.y + (ev.clientY - r.top) / s};
}
svg.addEventListener('wheel', function(ev){           // 以光标为心缩放
  ev.preventDefault();
  var p = toTree(ev), f = (ev.deltaY > 0) ? 1.18 : 1/1.18;
  var nw = Math.max(160, Math.min(CW*2, view.w * f)), k = nw / view.w;
  view.x = p.x - (p.x - view.x) * k; view.y = p.y - (p.y - view.y) * k;
  view.w = nw; view.h = nw / AR; setView();
}, {passive:false});
svg.addEventListener('mousedown', function(ev){       // 空白拖动 = 平移（实体上要 stopPropagation）
  var last = toTree(ev);
  function mv(e){ var p = toTree(e); view.x -= p.x - last.x; view.y -= p.y - last.y; setView(); }
  function up(){ window.removeEventListener('mousemove', mv); window.removeEventListener('mouseup', up); }
  window.addEventListener('mousemove', mv); window.addEventListener('mouseup', up);
});
function startDrag(ev, i){                            // 拖实体：记住「光标 - 中心」的差
  ev.stopPropagation(); ev.preventDefault(); sel = i;
  var p = toTree(ev); drag = {i:i, dx: M[i].cx - p.x, dy: M[i].cy - p.y};
  window.addEventListener('mousemove', onDrag); window.addEventListener('mouseup', endDrag);
}
function onDrag(ev){ var p = toTree(ev), m = M[drag.i];
  m.cx = p.x + drag.dx; m.cy = p.y + drag.dy; layout(drag.i); dump(); }
function endDrag(){ var m = M[drag.i]; m.cx = Math.round(m.cx); m.cy = Math.round(m.cy); refresh(); }
function snap(i){                                     // 吸附参考线：按 x 在折线上插值出 y
  var p = M[i].guidePts, best = null;                 // guidePts = [[x,y],…] 服务端烘进来
  for (var k = 0; k < p.length-1; k++){
    var a = p[k], b = p[k+1];
    if (M[i].cx >= Math.min(a[0],b[0])-1 && M[i].cx <= Math.max(a[0],b[0])+1){
      var f = (b[0]-a[0]) ? (M[i].cx-a[0])/(b[0]-a[0]) : 0;
      best = a[1] + (b[1]-a[1]) * Math.max(0, Math.min(1, f));
    }
  }
  if (best === null) best = (M[i].cx < p[0][0]) ? p[0][1] : p[p.length-1][1];
  M[i].cy = Math.round(best); refresh();
}
function dump(){                                      // 结构化导出：用户复制这一段发回来
  var o = {}; M.forEach(function(m){ o[m.id] = [Math.round(m.cx), Math.round(m.cy)]; });
  document.getElementById('out').value = JSON.stringify(o);
}
window.addEventListener('keydown', function(ev){      // 方向键微调
  var t = {ArrowLeft:[-1,0],ArrowRight:[1,0],ArrowUp:[0,-1],ArrowDown:[0,1]}[ev.key];
  if (!t || sel < 0) return; ev.preventDefault();
  var k = ev.shiftKey ? 10 : 1; M[sel].cx += t[0]*k; M[sel].cy += t[1]*k; refresh();
});
```

## 服务端（GDScript 无头）烘什么

- 底图：主干/大枝/小枝的**多边形**（沿中心线采样 ± 半宽，用切线法线偏移），别用位图。
- 每个实体：`{id, n, kind, ew, eh, cx, cy, guide?}`（`guide` = 吸附用的中心线点串）。
- 约束连线：从产生它的地方抽（本例解析 `maps/*.tscn` 的 `portal.target_map`）。
- 全部塞进一个 JSON，再由组装脚本内联进 HTML；**不要**在 HTML 里手写坐标。

## 生成与自证

```powershell
& <godot>_console.exe --headless --path <项目> --script res://tools/make_layout.gd   # 出 layout_data.json
Get-Item 地图排版工具.html | Select Length                                           # 生成物非空
node -e "new Function(require('fs').readFileSync('地图排版工具.html','utf8').match(/<script>([\s\S]*)<\/script>/)[1]); console.log('JS OK')"
```

最后一条很重要：**用 node 的 `new Function()` 把内联 JS 解析一遍**。没有浏览器可用时，
这是唯一能自证「页面能跑」的手段 —— 它能抓到语法错误，比"我以为写对了"可靠。

## 附带技巧：字符亮度/字重的「测量」而不是「感觉」

字符画项目的亮度问题（"字变暗了"）可以用真实栅格化量出来，不需要显卡也不需要窗口：

```gdscript
var ts := TextServerManager.get_primary_interface()
var rid := ts.create_font()
ts.font_set_data(rid, FileAccess.get_file_as_bytes("res://fonts/xxx.ttf"))   # ← 必须喂字节
ts.font_set_embolden(rid, 0.6)                                              # ← 唯一有效的加粗旋钮
# 单字墨量：font_render_glyph -> font_get_texture_image -> 累加 uv 矩形内 alpha
# 指标 ink = 墨量 / 字号²，可直接横比
```

两个坑（都踩过）：
1. **imported FontFile 的 `get_rid()` 是无效的** —— 要用 `font_set_data` 直接喂 TTF 字节。
2. **`font_set_variation_coordinates(rid, {"wght":600})` 不生效**（实测 300~900 墨量完全一样）；
   要让字形真的变粗，用 `font_set_embolden(rid, k)`：实测 k=0.3/+30%、0.6/+65%、1.0/+105%。
   代价：块状字符的密度阶梯会被压扁（▓ 0.40 → 0.88，逼近 █），字符画靠 █▓▒░ 表达密度时要注意。

## 字符画的"亮度"问题：先量，再改**用字**，不要换字体

- 换字体 = 缺字风险（本项目的覆盖率是硬约束，靠 `tests/test_font.gd` 钉住）。
- 亮度＝用字：实测 168 个美术字符里 **只有 17 个 ink≥0.15 能当填充**（█ ▉ ▊ ■ ● ▋ ▀ ▄ ▌ ▐ ◆ ▓ ▍ ◉ ▎ ▒ ¶），
  **53 个 <0.06 只能当细线**（∫ │ ─ ╱ ╲ · • . - 希腊字母多在此档）。用 ∫ 去填一片地面，看起来当然暗。
- 工具：`PHOrpg/tools/ink_palette.gd`（量全套词汇，输出 `tools/ref/ink_palette.txt`）、
  `tools/font_ink.gd`（按字重/加粗量）、`tools/font_weight.gd`。词汇表从 `test_font.gd` 的
  `ART_VOCAB` 常量取（`get_script_constant_map()`），**不要抄**。
