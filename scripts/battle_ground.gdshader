shader_type spatial;
render_mode cull_disabled;
uniform sampler2D grass_texture : source_color,filter_linear_mipmap,repeat_enable;
uniform sampler2D soil_texture : source_color,filter_linear_mipmap,repeat_enable;
uniform vec3 base_tint : source_color = vec3(.75,.82,.66);
varying vec3 world_position;
void vertex() { world_position=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; }
void fragment() {
 vec2 p=world_position.xz;
 vec3 grass=texture(grass_texture,p*.13).rgb*base_tint;
 vec3 soil=texture(soil_texture,p*.19).rgb*vec3(.75,.67,.53);
 float edge=abs(p.x+sin(p.y*.18)*1.1);
 float road=1.0-smoothstep(2.6,5.7,edge);
 ALBEDO=mix(grass,soil,road*.82);
 ROUGHNESS=.96;
}
