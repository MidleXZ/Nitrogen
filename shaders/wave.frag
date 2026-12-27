#version 440
// One crest of light that crosses the lattice while the page changes.
layout(location=0) in vec2 qt_TexCoord0;
layout(location=0) out vec4 fragColor;
layout(std140,binding=0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float pitch;
    vec2 resolution;
    vec2 origin;
    float progress;
    vec4 blue;
    vec4 mint;
};
float b2(vec2 p){vec2 b=mod(floor(p),2.);return 2.*abs(b.x-b.y)+b.y;}
float b8(vec2 p){return (16.*b2(p)+4.*b2(floor(p*.5))+b2(floor(p*.25))+.5)/64.;}
void main(){
    vec2 px=floor(qt_TexCoord0*resolution)+.5;
    vec2 cell=floor((px+origin)/pitch),c=(cell+.5)*pitch-origin,p=c/resolution;
    float crest=progress*1.5-.25+.05*sin(p.y*7.+progress*5.);
    float d=p.x-crest;
    float k=exp(-pow(d/(d<0.?.20:.05),2.))*(1.-progress*progress);
    float tone=clamp(k+(b8(cell)-.5)*.45*smoothstep(.02,.15,k),0.,1.);
    float r=.46*sqrt(tone),aa=.62/pitch;
    float a=(1.-smoothstep(r-aa,r+aa,length(px-c)/pitch))*smoothstep(.03,.10,tone)*(.10+.42*tone);
    fragColor=vec4(mix(blue.rgb,mint.rgb,smoothstep(-.10,.03,d))*a,a)*qt_Opacity;
}
