#version 440
// Passes a scene through one lattice of round dots, snapped to device pixels.
layout(location=0) in vec2 qt_TexCoord0;
layout(location=0) out vec4 fragColor;
layout(std140,binding=0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float pitch;
    vec2 resolution;
    vec2 grid;
    vec4 tint;
    vec4 mint;
    vec4 base;
    vec4 night;
    float strength;
    float light;
    float radius;
};
layout(binding=1) uniform sampler2D source;
float b2(vec2 p){vec2 b=mod(floor(p),2.);return 2.*abs(b.x-b.y)+b.y;}
float b8(vec2 p){return (16.*b2(p)+4.*b2(floor(p*.5))+b2(floor(p*.25))+.5)/64.;}
void main(){
    vec2 px=floor(qt_TexCoord0*resolution)+.5;
    vec2 cell=floor(px/pitch);
    vec2 here=texture(source,(cell+.5)/grid).rg;
    vec2 haze=texture(source,px/pitch/grid).rg;
    float grain=(b8(cell)-.5)*(.12+.46*strength)*smoothstep(.015,.10,here.r);
    float tone=clamp(here.r+grain,0.,1.);
    float r=.47*sqrt(tone),aa=.62/pitch;
    float d=length(px-(cell+.5)*pitch)/pitch;
    float lit=(1.-smoothstep(r-aa,r+aa,d))*smoothstep(.02,.07,tone);
    float peak=max(max(tint.r,tint.g),max(tint.b,.30));
    vec3 cool=mix(tint.rgb,tint.rgb/peak,.72);
    vec3 ink=mix(night.rgb,base.rgb,smoothstep(0.,.85,qt_TexCoord0.y))+tint.rgb*.018;
    vec3 col=ink+mix(cool,mint.rgb,haze.g*.86)*haze.r*(.30-.12*strength)*light;
    vec3 hot=mix(cool,mint.rgb,here.g*.92);
    col=mix(col,hot,lit*(.20+.80*tone)*light);
    col+=(b8(px)-.5)/220.;
    vec2 q=abs(qt_TexCoord0-.5)*resolution-.5*resolution+radius;
    float edge=length(max(q,vec2(0.)))+min(max(q.x,q.y),0.)-radius;
    fragColor=vec4(clamp(col,0.,1.),1.)*smoothstep(0.,1.,clamp(.5-edge,0.,1.))*qt_Opacity;
}
