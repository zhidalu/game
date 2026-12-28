shader_type spatial;
render_mode cull_disabled;
varying vec3 world_position;
void vertex() {
 world_position=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}
void fragment() {
 vec2 p=world_position.xz;
 float wave=sin(dot(p,vec2(.45,.16))+TIME*.6);
 float secondary=sin(dot(p,vec2(-.18,.3))-TIME*.35);
 float ripple=wave*.7+secondary*.3;
 ALBEDO=mix(vec3(.045,.15,.18),vec3(.10,.25,.25),ripple*.18+.5);
 ROUGHNESS=.4;
 METALLIC=.05;
 NORMAL=normalize(vec3(wave*.025,secondary*.018,1.0));
}
