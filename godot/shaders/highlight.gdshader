shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

// Cell highlight under the crosshair: soft fill plus a bright rim.
uniform vec4 fill_color : source_color = vec4(0.55, 1.0, 0.42, 0.38);
uniform vec4 rim_color : source_color = vec4(0.72, 1.0, 0.55, 0.95);
uniform float pulse_speed = 3.5;

void fragment() {
	vec2 p = abs(UV - 0.5) * 2.0;
	vec2 q = p - 0.76;
	float d = length(max(q,vec2(0.0))) + min(max(q.x,q.y),0.0) + 0.76;
	float corner = smoothstep(0.42, 0.57, min(p.x,p.y));
	float border = 1.0 - smoothstep(0.025,0.047,abs(d - 0.907));
	float pulse = 0.85 + 0.15 * sin(TIME * pulse_speed);
	ALBEDO = mix(fill_color.rgb, rim_color.rgb, border);
	ALPHA = (1.0-smoothstep(0.93,0.96,d))*mix(fill_color.a*0.68, rim_color.a, border*(0.4+0.6*corner))*pulse;
}
