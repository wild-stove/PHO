class_name SkyBackdrop
extends ColorRect
## 非均匀渐变背景层（挂在 BackLayer 最底层、WorldTree 之前）。
##
## 用极轻量的片元着色器画纵向 + 柔和径向光晕的夜空渐变，
## 替代单调的均匀纯色清屏，同时保持足够克制的明度让字符层次清晰可读。

const SHADER_CODE := """
shader_type canvas_item;

uniform vec4 col_top : source_color = vec4(0.035, 0.031, 0.086, 1.0);
uniform vec4 col_mid : source_color = vec4(0.071, 0.082, 0.188, 1.0);
uniform vec4 col_bot : source_color = vec4(0.114, 0.137, 0.259, 1.0);
uniform vec4 col_glow : source_color = vec4(0.165, 0.145, 0.305, 1.0);

void fragment() {
	vec2 uv = UV;
	// 纵向三段平滑渐变：顶深靛紫 -> 中夜空蓝靛 -> 底柔和微亮地平光
	vec3 g = mix(col_top.rgb, col_mid.rgb, smoothstep(0.0, 0.55, uv.y));
	g = mix(g, col_bot.rgb, smoothstep(0.45, 1.0, uv.y));
	// 中心偏下柔和径向光晕，让树体剪影有空气纵深
	vec2 d = (uv - vec2(0.5, 0.62)) * vec2(1.15, 1.35);
	float glow = exp(-dot(d, d) * 2.4) * 0.42;
	g = mix(g, col_glow.rgb, glow);
	// 四角轻微暗角收束视线
	vec2 v = (uv - vec2(0.5)) * 1.45;
	float vig = clamp(1.0 - dot(v, v) * 0.22, 0.68, 1.0);
	COLOR = vec4(g * vig, 1.0);
}
"""

func _ready() -> void:
	# 必须低于 WorldTree (z_index = -100)，否则不透明背景会把远景树叶完全挡死
	z_index = -200
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = SHADER_CODE
	var mat := ShaderMaterial.new()
	mat.shader = sh
	material = mat
