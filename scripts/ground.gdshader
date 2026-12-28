shader_type spatial;
render_mode cull_disabled;
uniform sampler2D ground_texture : source_color,filter_linear_mipmap,repeat_enable;
uniform sampler2D soil_texture : source_color,filter_linear_mipmap,repeat_enable;
uniform sampler2D paving_texture : source_color,filter_linear_mipmap,repeat_enable;
uniform sampler2D land_mask : filter_linear,repeat_disable;
varying vec3 world_position;
void vertex() {
 world_position=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}
void fragment() {
 vec2 p=world_position.xz;
 vec3 mask=texture(land_mask,(p+132.0)/264.0).rgb;
 vec3 detail=texture(ground_texture,p*.105).rgb;
 float brightness=dot(detail,vec3(.3,.59,.11));
 vec3 tint=pow(COLOR.rgb,vec3(2.2));
 vec3 grass=tint*(.72+brightness*2.3);
 vec3 soil=texture(soil_texture,p*.18).rgb*vec3(.56,.49,.36);
 vec3 paving=texture(paving_texture,p*.43).rgb*vec3(.74,.69,.58);
 vec3 ground=mix(grass,soil,mask.r*.69);
 ground=mix(ground,soil*1.17,mask.g*.95);
 ground=mix(ground,paving,mask.b*.92);
 ALBEDO=ground;
 ROUGHNESS=.97;
}
