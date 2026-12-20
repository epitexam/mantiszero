shader_type canvas_item;

// Voile de fond des menus : dégradé 3 stops calculé par fragment + dither.
// Évite le banding d'un gradient texturé 8 bits étiré sur tout l'écran.

uniform vec4 start_color : source_color = vec4(0.078431, 0.074510, 0.074510, 0.65);
uniform vec4 middle_color : source_color = vec4(0.078431, 0.074510, 0.074510, 0.45);
uniform vec4 end_color : source_color = vec4(0.078431, 0.074510, 0.074510, 0.92);
uniform float midpoint : hint_range(0.0, 1.0) = 0.55;
uniform bool vertical = true;

float _rand(vec2 co) {
	return fract(sin(dot(co, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	float t = vertical ? UV.y : UV.x;
	vec3 rgb;
	float alpha;
	if (t < midpoint) {
		float k = t / max(midpoint, 0.0001);
		rgb = mix(start_color.rgb, middle_color.rgb, k);
		alpha = mix(start_color.a, middle_color.a, k);
	} else {
		float k = (t - midpoint) / max(1.0 - midpoint, 0.0001);
		rgb = mix(middle_color.rgb, end_color.rgb, k);
		alpha = mix(middle_color.a, end_color.a, k);
	}
	// Dither d'un demi-pas de quantification pour casser les bandes.
	float dither = (_rand(FRAGCOORD.xy) - 0.5) / 255.0;
	COLOR = vec4(rgb, clamp(alpha + dither, 0.0, 1.0));
}
