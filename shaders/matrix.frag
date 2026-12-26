#version 440
layout(location=0) in vec2 qt_TexCoord0;
layout(location=0) out vec4 fragColor;
layout(std140,binding=0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 blue;
    vec4 mint;
    vec2 resolution;
    vec2 pointer;
    float phase;
    float pitch;
    float radius;
    int mode;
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
    float t=phase*.36;
    float a=0.;
    vec3 c=mint.rgb;
    if(mode==1){
        a=step(order,.3+.7*uv.x);
    } else if(mode==2){
        vec2 v=(p-.5)*vec2(2.6,-2.6);
        v.y+=.07;
        v.y-=.52*sqrt(abs(v.x));
        float heart=1.-smoothstep(.69,.74,length(v));
        c=mix(blue.rgb,mint.rgb,.18+.75*p.x);
        a=(.15+.85*heart)*(1.-smoothstep(.19+.20*heart,.25+.2*heart,d));
    } else if(mode==3){
        a=exp(-length((p-pointer)*resolution)/65.)*(1.-smoothstep(.13,.28,d))*.7;
    } else {
        float x=p.x;
        float w=.5+.23*sin(x*6.4+t)+.065*sin(x*12.-t);
        float u=p.y-w;
        float f=exp(-abs(u)*6.);
        float g=exp(-abs(p.y-.46-.18*cos(7.*x-t*.65))*9.);
        float flow=.5+.5*cos(22.*u+3.*sin(x*8.+t));
        float echo=exp(-abs(p.y-.56-.26*sin(x*5.5+t+.8))*23.);
        float power=clamp(f*(.62+.62*flow)+.62*g+.65*echo,0.,1.);
        a=(.065*power+(.2+.8*power)*(1.-smoothstep(.37*power,.37*power+.13,d)));
        a*=smoothstep(.03,.28,x)*(1.-smoothstep(.83,1.,x))*smoothstep(0.,.16,p.y)*(1.-smoothstep(.84,1.,p.y));
        c=mix(blue.rgb,mint.rgb,clamp(x*1.15+.2*sin(x*7.+u*4.+t),0.,1.));
        a*=.86+.14*order;
    }
    vec2 delta=abs(px-resolution*.5)-resolution*.5+radius;
    a*=1.-smoothstep(radius-.6,radius+.6,length(max(delta,vec2(0.))));
    fragColor=vec4(c*a,a)*qt_Opacity;
}
