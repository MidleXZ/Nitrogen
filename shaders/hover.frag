#version 440
// Dots swell near the pointer and shrink to nothing with distance.
layout(location=0) in vec2 qt_TexCoord0;
layout(location=0) out vec4 fragColor;
layout(std140,binding=0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float radius;
    vec2 resolution;
    vec2 pointer;
    vec4 tint;
    float pitch;
    float strength;
    float reach;
};
float b2(vec2 p){vec2 b=mod(floor(p),2.);return 2.*abs(b.x-b.y)+b.y;}
float b8(vec2 p){return (16.*b2(p)+4.*b2(floor(p*.5))+b2(floor(p*.25))+.5)/64.;}
void main(){
    vec2 px=floor(qt_TexCoord0*resolution)+.5;
    vec2 cell=floor(px/pitch),c=(cell+.5)*pitch;
    float near=exp(-dot(c-pointer*resolution,c-pointer*resolution)/(reach*reach*.32));
    float tone=clamp(near+(b8(cell)-.5)*.34*smoothstep(.02,.12,near),0.,1.);
    float r=.44*sqrt(tone),aa=.62/pitch;
    float dotted=(1.-smoothstep(r-aa,r+aa,length(px-c)/pitch))*smoothstep(.03,.10,tone);
    float a=(dotted*tone*.62+near*.16)*strength;
    vec2 q=abs(px-.5*resolution)-(.5*resolution-radius);
    a*=1.-smoothstep(radius-.8,radius+.4,length(max(q,vec2(0.))));
    fragColor=vec4(tint.rgb*a,a)*qt_Opacity;
}
