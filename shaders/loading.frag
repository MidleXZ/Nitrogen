#version 440
// Placeholder for content on its way. One band of light crosses the window through every placeholder,
// in dithered steps of dot size. Shapes: 0 plain, 1 record, 2 rings.
layout(location=0) in vec2 qt_TexCoord0;
layout(location=0) out vec4 fragColor;
layout(std140,binding=0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float radius;
    float pitch;
    float phase;
    float reveal;
    vec2 resolution;
    vec2 origin;
    vec4 base;
    vec4 blue;
    vec4 mint;
    float span;
    int shape;
};
float b2(vec2 p){vec2 b=mod(floor(p),2.);return 2.*abs(b.x-b.y)+b.y;}
float b8(vec2 p){return (16.*b2(p)+4.*b2(floor(p*.5))+b2(floor(p*.25))+.5)/64.;}
void main(){
    vec2 px=floor(qt_TexCoord0*resolution)+.5;
    // Cells count from the window's corner, so neighbours share one lattice.
    vec2 cell=floor((px+origin)/pitch),mid=(cell+.5)*pitch;
    vec2 p=clamp((mid-origin)/resolution,0.,1.);
    float order=b8(cell);
    float band=pow(.5+.5*cos(6.2832*(dot(mid,vec2(1.,.55))/span-phase*.42)),6.);
    float power=.10+.80*band;
    vec2 v=(p-.5)*2.;
    float r=length(v);
    if(shape==1){
        float shine=pow(abs(cos(atan(v.y,v.x)-phase*1.5)),10.);
        float disc=(1.-smoothstep(.80,.86,r))*smoothstep(.05,.10,r);
        float label=1.-smoothstep(.24,.30,r);
        float groove=.5+.5*cos(r*34.);
        power=max(.05+.16*band,disc*mix(.20+.14*groove+.62*shine+.18*band,.80+.2*band,label));
    } else if(shape==2){
        power=.06+.84*pow(.5+.5*cos(r*9.-phase*3.4),4.)*(1.-.55*r);
    }
    float tone=clamp(floor(power*5.+order)/5.,0.,1.);
    float size=.46*sqrt(tone),aa=.62/pitch;
    float dotted=(1.-smoothstep(size-aa,size+aa,length(px+origin-mid)/pitch))*step(.01,tone);
    vec3 light=mix(blue.rgb,mint.rgb,smoothstep(.30,.90,power));
    float a=dotted*(.34+.66*tone);
    vec4 c=vec4(base.rgb*base.a,base.a)*(1.-a)+vec4(light*a,a);
    // Whole cells drop out in dither order, from the top left, to uncover what loaded.
    c*=step(reveal*1.6-.6*dot(p,vec2(.5)),order);
    float round=max(radius,1.);
    vec2 q=abs(px-.5*resolution)-(.5*resolution-round);
    c*=1.-smoothstep(round-.6,round+.6,length(max(q,vec2(0.))));
    fragColor=c*qt_Opacity;
}
