shader_type spatial;
render_mode cull_disabled;
uniform sampler2D surface_texture : source_color,filter_linear_mipmap,repeat_enable;
uniform vec4 tint : source_color=vec4(.5,.5,.5,1);
uniform float texture_scale=.75;
varying vec3 local_position;
varying vec3 local_normal;
void vertex(){local_position=VERTEX;local_normal=NORMAL;}
void fragment(){
 vec3 weights=pow(abs(normalize(local_normal)),vec3(4.0));
 weights/=max(.001,weights.x+weights.y+weights.z);
 vec3 tex=texture(surface_texture,local_position.yz*texture_scale).rgb*weights.x;
 tex+=texture(surface_texture,local_position.xz*texture_scale).rgb*weights.y;
 tex+=texture(surface_texture,local_position.xy*texture_scale).rgb*weights.z;
 float detail=dot(tex,vec3(.3,.59,.11));
 ALBEDO=tint.rgb*(.78+detail*.48);
 ROUGHNESS=.88;
}
