extends CanvasLayer
## Pós-processamento final da Vigília: UM shader na tela inteira, ligado pela configuração.
##   Configurações > "Granulado, vinheta e desfoque" (Config.pos_processo) e "Visual retrô" (Config.retro).
##   - normal: curva de contraste (preto/ganho), vinheta, granulado, desfoque leve nas bordas e um pouco
##     de aberração cromática nas bordas.
##   - retrô (PS1): pixelado, poucas cores, dither; mesma vinheta e granulado. Para testar o PS1 basta
##     trocar Config.retro (ou o parâmetro "ps1" deste shader).
## Qualidade: Baixo usa a versão sem desfoque/aberração (não pede mipmaps da tela, que custam um passe).
## Grupos: "tela_ps1" (configuracoes.aplicar_ao_vivo troca o "ps1") e "qualidade_ao_vivo".

const Config := preload("res://scripts/configuracoes.gd")

var rect: ColorRect
var _mat: ShaderMaterial
var _com_desfoque := -1


func _ready() -> void:
	layer = 0
	add_to_group("pos_processo")
	add_to_group("qualidade_ao_vivo")
	rect = ColorRect.new()
	rect.name = "Tela"
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.add_to_group("tela_ps1")
	add_child(rect)
	aplicar_qualidade()


func aplicar_qualidade() -> void:
	Config.carregar()
	var quer := 1 if Config.qualidade >= 1 else 0
	if quer != _com_desfoque:
		_com_desfoque = quer
		var sh := Shader.new()
		sh.code = codigo(quer == 1)
		_mat = ShaderMaterial.new()
		_mat.shader = sh
		rect.material = _mat
	_mat.set_shader_parameter("ps1", Config.retro)
	_mat.set_shader_parameter("efeitos", Config.pos_processo)
	visible = Config.pos_processo or Config.retro


static func codigo(desfoque: bool) -> String:
	var amostra := "filter_linear_mipmap" if desfoque else "filter_linear"
	return """
shader_type canvas_item;
uniform sampler2D tela : hint_screen_texture, %s;
uniform bool ps1 = false;
uniform bool efeitos = true;
uniform float vinheta = 0.62;
uniform float granulado = 0.055;
uniform float desfoque_borda = 2.2;   // nível de mipmap no canto
uniform float aberracao = 0.0018;
uniform float preto = 0.012;
uniform float ganho = 1.18;
uniform vec2 pixel_res = vec2(427.0, 240.0);
uniform float niveis = 24.0;
uniform float dither = 0.05;

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float bayer4(ivec2 p) {
	float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return m[(p.y %% 4) * 4 + (p.x %% 4)] / 16.0;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - 0.5;
	float r = length(c * vec2(1.0, 0.82));
	float v = smoothstep(0.32, 0.86, r * 1.22);
	vec3 cor;
	vec2 cel = floor(uv * pixel_res);
	if (ps1) {
		cor = texture(tela, (cel + 0.5) / pixel_res).rgb;
	} else {
		%s
	}
	cor = pow(max(cor - preto, vec3(0.0)) / (1.0 - preto), vec3(1.0)) * ganho;
	float lum = max(cor.r, max(cor.g, cor.b));
	if (ps1) {
		cor += (bayer4(ivec2(cel)) - 0.5) * dither * smoothstep(0.0, 0.1, lum);
		cor = floor(cor * niveis + 0.5) / niveis;
	}
	if (efeitos || ps1) {
		cor = mix(cor, vec3(0.0), v * vinheta);
		float g = (hash(uv * 1000.0 + vec2(TIME * 37.0, TIME * 11.0)) - 0.5) * granulado;
		cor += g * (0.25 + lum);
	}
	COLOR = vec4(max(cor, vec3(0.0)), 1.0);
}
""" % [amostra, _trecho_normal(desfoque)]


static func _trecho_normal(desfoque: bool) -> String:
	if not desfoque:
		return "cor = texture(tela, uv).rgb;"
	return """if (efeitos) {
			float b = smoothstep(0.38, 0.75, r) * desfoque_borda;
			vec2 off = c * aberracao * smoothstep(0.3, 0.7, r) * 2.0;
			cor.r = textureLod(tela, uv + off, b).r;
			cor.g = textureLod(tela, uv, b).g;
			cor.b = textureLod(tela, uv - off, b).b;
		} else {
			cor = texture(tela, uv).rgb;
		}"""
