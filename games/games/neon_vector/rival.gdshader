shader_type spatial;
render_mode unshaded, cull_back;

// Lane Smash rivals: one shader for the three robot MultiMeshes.
// Vertex data: COLOR.rgb = sRGB albedo, COLOR.a < 0.5 gloss, >= 0.5 emissive.
// UV.x = channel * 8 + pivot.x + 4, UV.y = pivot.y, UV2.x = pivot.z, UV2.y = channel parameter.
// INSTANCE_CUSTOM = (phase, alpha, flash, mode). Mode 0/1 is idle/flying.
// Mint robots use 0.5 intact, 0.25 below the cut, 0.75 above.

uniform float u_phase = 0.0;
uniform float u_motion = 1.0;
uniform float u_roll = 0.0;
uniform vec4 u_body = vec4(0.08, 0.03, 0.0, 0.03);
uniform vec4 u_rate = vec4(12.0, 12.0, 24.0, 4.0);
uniform vec4 u_head = vec4(0.0, 2.0, 0.0, 0.3);

varying vec3 v_col;
varying vec4 v_fx;
varying float v_cut;

vec3 spin(vec3 v, vec3 a, float ang) {
	float c = cos(ang);
	float s = sin(ang);
	return v * c + cross(a, v) * s + a * (dot(a, v) * (1.0 - c));
}

void vertex() {
	float chan = floor(UV.x * 0.125);
	int ch = int(chan + 0.5);
	vec3 pivot = vec3(UV.x - chan * 8.0 - 4.0, UV.y, UV2.x);
	float prm = UV2.y;
	float amp = abs(prm);
	float flip = prm < 0.0 ? PI : 0.0;
	vec4 inst = INSTANCE_CUSTOM;
	vec3 p = VERTEX;
	vec3 n = NORMAL;
	float emis = clamp(COLOR.a * 2.0 - 1.0, 0.0, 1.0);
	float gloss = clamp(COLOR.a * 2.0, 0.0, 1.0);
	float ao = 1.0;
	float flash = inst.z;

	bool charger = inst.w > 0.125 && inst.w < 0.875;
	float knock = step(0.875, inst.w);
	float ph = fract(u_phase + inst.x);
	float mo = u_motion * (1.0 - knock);
	float fa = TAU * inst.x;
	float wl = TAU * ph * u_rate.y;
	float wb = TAU * ph * u_rate.x;
	ao = mix(0.58, 1.0, smoothstep(0.0, 1.25, p.y));
	vec3 axis = vec3(1.0, 0.0, 0.0);
	float ang = 0.0;
	vec3 scl = vec3(1.0);
	vec3 off = vec3(0.0);

	if (ch == 1) {
		ang = prm * (mo * sin(wl + pivot.z * 3.0) + knock * 1.4 * sin(fa * 2.0 + pivot.x * 3.0));
	} else if (ch == 2) {
		axis = vec3(0.0, 0.0, 1.0);
		ang = prm * (mo * sin(wl) + knock * 1.4 * sin(fa * 2.0 + 1.3));
	} else if (ch == 4) {
		ang = prm * u_roll * sin(wb * 0.5) * mo + knock * fa * 3.0;
	} else if (ch == 6) {
		float bl = fract(ph * 4.0 + prm);
		float blink = smoothstep(0.90, 0.94, bl) * (1.0 - smoothstep(0.96, 1.0, bl));
		float wide = 1.0 + 0.28 * knock;
		scl = vec3(wide, wide - 0.86 * blink * mo, wide);
	} else if (ch == 7) {
		axis = normalize(vec3(1.0, 0.0, pivot.x < 0.0 ? 0.7 : -0.7));
		ang = amp * (mo * (0.7 * sin(wb + pivot.x * 2.0) + 0.3 * sin(wb * 3.0)) + knock * 1.6 * sin(fa * 3.0 + pivot.x * 2.0));
	} else if (ch == 8) {
		float jp = wl + flip;
		float pulse = pow(max(sin(jp), 0.0), 5.0);
		ang = -amp * (mo * (pulse + 0.08 * sin(wb * 0.5)) + knock * (0.9 + 0.9 * sin(fa * 2.0 + flip)));
		off = vec3(0.0, 0.1, 0.45) * (amp * pulse * mo);
	} else if (ch == 9) {
		float sd = pivot.x < 0.0 ? -1.0 : 1.0;
		float lp = TAU * ph * u_rate.z + flip + pivot.z * 0.9;
		axis = normalize(vec3(0.0, 0.55, sd));
		ang = amp * (mo * max(sin(lp), 0.0) * (0.6 + 0.4 * sin(wb * 0.5 + pivot.z)) + knock * (1.4 + 1.1 * sin(fa * 3.0 + flip + pivot.z * 2.0)));
	} else if (ch == 10) {
		float fl = 0.5 + 0.25 * sin(TAU * ph * u_rate.z * 2.0 + pivot.x * 5.0) + 0.25 * sin(TAU * ph * (u_rate.z * 3.0 + 1.0) + pivot.x * 3.0);
		scl = vec3(1.0 - 0.2 * fl, 1.0 + amp * (fl * 1.2 - 0.3) * u_motion + knock * 1.2, 1.0 - 0.2 * fl);
	} else if (ch == 11) {
		emis *= 0.72 + 0.28 * sin(wl + pivot.y * 2.0);
	}

	vec3 q = (p - pivot) * scl;
	q = spin(q, axis, ang);
	n = spin(n, axis, ang);
	p = pivot + q + off;

	if (ch >= 5 && ch <= 7) {
		float look = 0.65 * sin(TAU * ph * u_rate.w) + 0.35 * sin(TAU * ph * u_rate.w * 3.0 + 1.7);
		float yaw = u_head.w * (mo * look + knock * 0.9 * sin(fa * 2.0));
		float tilt = u_head.w * 0.45 * (mo * sin(TAU * ph * u_rate.w * 2.0 + 0.6) + knock * sin(fa * 3.0 + 1.0));
		vec3 hq = p - u_head.xyz;
		hq = spin(hq, vec3(0.0, 1.0, 0.0), yaw);
		n = spin(n, vec3(0.0, 1.0, 0.0), yaw);
		hq = spin(hq, vec3(0.0, 0.0, 1.0), tilt);
		n = spin(n, vec3(0.0, 0.0, 1.0), tilt);
		p = u_head.xyz + hq;
	}

	float bob = abs(sin(wb * 0.5));
	float sq = 1.0 + u_body.w * (bob * 2.0 - 1.0) * mo;
	p.y *= sq;
	p.xz *= 2.0 - sq;
	float sway = u_body.y * sin(wb * 0.5 + 0.4) * mo;
	float pitch = u_body.z * sin(wb * 0.5 + 1.3) * mo;
	p = spin(p, vec3(0.0, 0.0, 1.0), sway);
	n = spin(n, vec3(0.0, 0.0, 1.0), sway);
	p = spin(p, vec3(1.0, 0.0, 0.0), pitch);
	n = spin(n, vec3(1.0, 0.0, 0.0), pitch);
	p.y += u_body.x * bob * mo;
	p.z += u_roll * sin(wb * 0.5) * mo;

	VERTEX = p;
	NORMAL = n;
	v_col = pow(COLOR.rgb, vec3(2.2)) * ao;
	v_cut = 1.0;
	if (charger) {
		// Repaint gold armour only. The face, lights and black joints stay distinct.
		if (COLOR.r > 0.8 && COLOR.b < 0.5) {
			v_col = mix(vec3(0.012,0.32,0.34), vec3(0.15,1.0,0.66), COLOR.g) * ao;
		}
		if (abs(inst.w - 0.5) > 0.125) {
			v_cut = (p.y - 1.35) * sign(inst.w - 0.5);
		}
	}
	v_fx = vec4(emis, gloss, inst.y, flash);
}

void fragment() {
	if (v_cut < 0.0) { discard; }
	float alpha = v_fx.z;
	if (alpha < 0.995) {
		float dth = fract(dot(floor(FRAGCOORD.xy), vec2(0.7548777, 0.5698403)));
		if (alpha <= dth) {
			discard;
		}
	}
	vec3 nrm = normalize(NORMAL);
	vec3 key = normalize(vec3(-0.35, 0.78, 0.52));
	float wrap = dot(nrm, key) * 0.5 + 0.5;
	float tone = smoothstep(0.34, 0.44, wrap) * 0.6 + smoothstep(0.66, 0.76, wrap) * 0.4;
	float sky = nrm.y * 0.5 + 0.5;
	vec3 lit = mix(vec3(0.30, 0.22, 0.40), vec3(1.0, 0.98, 0.94), tone);
	lit += mix(vec3(0.03, 0.02, 0.06), vec3(0.12, 0.12, 0.16), sky);
	vec3 col = v_col * lit;
	float facing = max(dot(nrm, VIEW), 0.0);
	float gloss = v_fx.y;
	float ndh = max(dot(nrm, normalize(key + VIEW)), 0.0);
	col += vec3(1.0, 0.96, 0.86) * (pow(ndh, mix(10.0, 70.0, gloss)) * gloss * 0.75);
	col += vec3(1.0, 0.78, 0.36) * (pow(max(1.0 - facing, 0.0), 3.0) * (0.12 + 0.38 * sky));
	vec3 glow = v_col * 1.55 + vec3(0.10) + vec3(0.35) * (facing * facing * facing);
	col = mix(col, glow, v_fx.x);
	col = mix(col, vec3(1.25, 1.12, 0.72), v_fx.w);
	ALBEDO = mix(vec3(0.7, 1.8, 1.45), col, smoothstep(0.0, 0.11, v_cut));
}
