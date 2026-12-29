#version 440
layout(location=0) in vec2 qt_TexCoord0;
layout(location=0) out vec4 fragColor;
layout(std140,binding=0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 blue;
    vec4 mint;
    vec2 resolution;
    float pitch;
    float radius;
    int mode;
    float level;
    float phase;
};
float b2(vec2 p) {
    vec2 b=mod(floor(p),2.);
    return 2.*abs(b.x-b.y)+b.y;
}
float b8(vec2 p) {return (16.*b2(p)+4.*b2(p/2.)+b2(p/4.)+.5)/64.;}
void main() {
    vec2 px=floor(qt_TexCoord0*resolution)+.5;
    vec2 uv=px/resolution;
    vec2 cell=(floor(px/pitch)+.5)*pitch;
    vec2 p=cell/resolution;
    float d=length(px-cell)/pitch;
    float order=b8(px);
    float a=0.;
    vec3 c=mint.rgb;
    if(mode==1){
        a=step(order,.3+.7*uv.x);
    } else if(mode==2){
        vec2 v=(p-.5)*vec2(2.6,-2.6);
        v.y+=.07;
        v.y-=.52*sqrt(abs(v.x));
        // Two beats, then a wave of light that runs out through the dots. Phase 0 is the resting heart.
        float r=length(v),beat=exp(-pow((phase-.10)/.045,2.))+.6*exp(-pow((phase-.27)/.05,2.));
        beat*=smoothstep(0.,.04,phase);
        float heart=1.-smoothstep(.69,.74,r/(1.+.13*beat));
        float run=clamp((phase-.10)/.62,0.,1.);
        float wave=exp(-pow((r-.70-1.25*run)/.13,2.))*smoothstep(0.,.1,run)*(1.-run);
        float lit=max(heart,wave*.8);
        c=mix(blue.rgb,mint.rgb,clamp(.18+.75*p.x+.5*wave,0.,1.));
        a=(.15+.85*lit)*(1.-smoothstep(.19+.20*lit,.25+.2*lit,d));
    } else if(mode==4){
        // A record drawn in dots, for tracks without a cover.
        vec2 v=(p-.5)*2.;
        float r=length(v),groove=.5+.5*cos(r*34.);
        float shine=pow(abs(cos(atan(v.y,v.x)*1.-.75)),7.);
        float disc=1.-smoothstep(.80,.86,r);
        float label=1.-smoothstep(.25,.30,r);
        float power=disc*mix(.16+.14*groove+.62*shine*(.6+.4*groove),.92,label)*smoothstep(.05,.09,r);
        c=mix(blue.rgb,mint.rgb,clamp(label*.9+shine*.6,0.,1.));
        float s=.47*sqrt(power);
        a=(1.-smoothstep(s-.09,s+.09,d))*smoothstep(.02,.08,power)*(.35+.65*power);
    }
    else if(mode==5){
        // A swell under the volume bar, as tall as the music is loud.
        float x=p.x*resolution.x/resolution.y,open=smoothstep(0.,.10,level-p.x+.05);
        float crest=(.10+.34*level)*(.55+.45*sin(x*2.2-phase*7.))*(.35+.65*p.x/max(level,.05));
        float power=open*exp(-pow((abs(p.y-.5)-crest)/.11,2.));
        c=mix(blue.rgb,mint.rgb,p.x);
        float s=.48*sqrt(power);
        a=(1.-smoothstep(s-.16,s+.16,d))*smoothstep(.03,.1,power)*(.3+.7*power);
    }
    vec2 delta=abs(px-resolution*.5)-resolution*.5+radius;
    a*=1.-smoothstep(radius-.6,radius+.6,length(max(delta,vec2(0.))));
    fragColor=vec4(c*a,a)*qt_Opacity;
}
