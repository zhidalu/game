shader_type spatial;
uniform sampler2D palette : source_color,filter_nearest;
uniform vec4 base_color : source_color=vec4(.35,.45,.2,1);
uniform bool use_palette=true;
varying vec3 world_position;
void vertex(){
 world_position=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
 VERTEX.x+=sin(TIME*.75+world_position.x*.2+VERTEX.y)*max(0.0,VERTEX.y-1.0)*.016;
}
void fragment(){
 vec3 original=use_palette?texture(palette,UV).rgb:base_color.rgb;
 float luminance=dot(original,vec3(.25,.6,.15));
 float leafy=smoothstep(.008,.065,original.g-original.r);
 float variation=sin(world_position.x*.43+world_position.z*.23)*.5+.5;
 vec3 leaves=mix(vec3(.035,.09,.033),vec3(.16,.25,.065),clamp(luminance*.8+variation*.25,0.0,1.0));
 ALBEDO=mix(original*.68,leaves,leafy);
 ROUGHNESS=.95;
}
