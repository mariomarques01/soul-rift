shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_always, shadows_disabled, blend_mix;
// Primeira camada da assombração: só profundidade, para o corpo translúcido não mostrar as próprias costas.
#include "res://shaders/ghost_common.gdshaderinc"
void vertex(){ hair = COLOR.a > 0.25 && COLOR.a < 0.75 ? 1.0 : 0.0; cloth = COLOR.a < 0.25 ? 1.0 : 0.0; VERTEX = sway(VERTEX, UV, COLOR.a, TIME); lp = VERTEX; }
void fragment(){ if (gone(UV) || alpha < 0.3 || length(VERTEX) < 0.25) discard; if (dissolve > 0.001 && noise(lp * 7.0) * 0.7 + noise(lp * 19.0) * 0.3 < dissolve) discard; if (wounds(lp).x > 0.5 || burnt(lp).x > 0.5) discard; ALBEDO = vec3(0.0); ALPHA = 0.0; }
