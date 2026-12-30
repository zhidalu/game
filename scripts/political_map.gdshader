shader_type canvas_item;
uniform sampler2D province_ids : filter_nearest, repeat_disable;
uniform vec4 palette[145];
uniform int selected_id = 0;
uniform int hover_id = 0;
uniform bool political = true;
uniform float border_pixels = 1.0;
uniform float detail_level = 1.0;
int province(vec2 uv) {return int(round(texture(province_ids,uv).r*255.0));}
void fragment(){
 vec4 t=texture(TEXTURE,UV);
 int id=province(UV);
 vec2 d=vec2(1.0/4096.0,1.0/2560.0)*border_pixels;
 int a=province(UV+vec2(d.x,0)); int b=province(UV-vec2(d.x,0));
 int c=province(UV+vec2(0,d.y)); int e=province(UV-vec2(0,d.y));
 bool edge=id!=a||id!=b||id!=c||id!=e;
 vec4 tint=palette[id];
 if(id>0){
  if(political)t.rgb=mix(t.rgb,tint.rgb*(.65+t.rgb*.62),mix(.18,.52,detail_level));
  if(id==selected_id)t.rgb=mix(t.rgb,vec3(1.,.87,.52),.24);
  else if(id==hover_id)t.rgb+=vec3(.07);
  if(edge && detail_level > .42){
   bool national=tint!=palette[a]||tint!=palette[b]||tint!=palette[c]||tint!=palette[e];
   t.rgb=mix(t.rgb,national?vec3(.14,.18,.17):vec3(.94,.88,.67),national?.92:.65);
   if(id==selected_id)t.rgb=vec3(1.,.84,.43);
  }
 }
 COLOR=t;
}
