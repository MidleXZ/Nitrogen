#version 440
layout(location=0) in vec2 qt_TexCoord0;
layout(location=0) out vec4 fragColor;
layout(std140,binding=0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 tint;
    vec2 resolution;
    int kind;
    float phase;
    float strength;
    float dots;
    float sound;
};
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*4375.5453);}
float glow(float d,float s){return exp(-abs(d)*s);}
float bayer(vec2 p){
    vec2 b=mod(floor(p),2.0);
    return 2.0*abs(b.x-b.y)+b.y;
}
void main(){
    vec2 uv=qt_TexCoord0;
    vec2 p=uv-.5;
    p.x*=resolution.x/max(1.,resolution.y);
    float t=phase*.42;
    float x=p.x,y=p.y,r=length(p),a=atan(y,x);
    float k=0.;
    if(kind==0){
        float h=.19+.16*sin(t*.6);
        float d=length(vec2(x,y-h));
        k=(.5*glow(d,3.)+.4*(1.-smoothstep(.24,.25,d))+.45*glow(y-.18,10.))*step(y,.18);
        if(y>.18)k=.6*glow(x,5.)*(.6+.4*sin(y*140.+t*7.+sin(x*36.)));
    }else if(kind==1){
        float h=y-.025*sin(t+x*3.);
        k=glow(h,7.)*(.72+.23*cos(x*4.-t))+.24*glow(h-.12,40.);
        if(h>0.)k+=.18*pow(max(0.,cos(2./(h+.03)+t)),8.);
    }else if(kind==2){
        float u=x+.55*y+.5*sin(t*.7);
        k=glow(u,5.)+.4*glow(u-.18,40.)+.3*glow(u+.23,15.);
    }else if(kind==3){
        float w=y-.24*sin(x*3.+t);
        k=(1.-smoothstep(.06,.12,abs(w)))*(.7+.25*cos(w*145.+t*5.))+.26*glow(w,6.);
    }else if(kind==4){
        float d=length(p-vec2(.18*cos(t),.1*sin(t)));
        k=.55*glow(d-.25,9.)+.47*(1.-smoothstep(.26,.27,d))+.2*glow(d-.34,60.);
    }else if(kind==5){
        float w=y+.18*sin(x*3.+t)+.14*cos(x*5.-t*.6);
        k=.62*glow(w,4.)+.42*glow(w+.16*sin(x*5.+t),9.)+.17*sin(x*25.+t)*glow(w,3.);
    }else if(kind==6){
        for(int i=0;i<6;i++){
            float f=float(i);
            k+=.34*glow(y-.15*sin(x*5.+t+f*.45)-.09*f+.2,25.);
        }
    }else if(kind==7){
        for(int i=0;i<5;i++){
            float f=float(i);
            float d=y+.32-f*.17+.12*sin(x*(3.+f*.4)+f+t*.4);
            if(d>0.)k=.22+.15*f-.35*d;
        }
    }else if(kind==8){
        for(int i=0;i<3;i++){
            float f=float(i),b=t*(.5+f*.2)+f;
            vec2 q=mat2(cos(b),-sin(b),sin(b),cos(b))*p;
            k+=.55*glow(length(q*vec2(1.,2.))-.28-f*.12,48.)+.65*glow(length(q-vec2(.28+f*.12,0.)),18.);
        }
    }else if(kind==9){
        k=.86*pow(.5+.5*cos(r*41.-t*5.),3.)*exp(-r*1.2);
    }else if(kind==10){
        vec2 u=p*6.,cell=floor(u);
        vec2 v=fract(u)-.5;
        float h=hash(cell);
        vec2 star=.28*vec2(sin(h*29.+t),cos(h*67.+t));
        k=glow(length(v-star),13.)+.25*glow(length(v-star),3.)+.17*glow(v.y-star.y,35.)*(1.-abs(v.x)*2.);
    }else if(kind==11){
        vec2 v=vec2((x+.23*y)*38.,y*2.);
        float h=hash(vec2(floor(v.x),1.));
        k=pow(fract(v.y-t*(1.+h)+h*82.),5.)*glow(fract(v.x)-.5,5.)+.15*h;
    }else if(kind==12){
        for(int i=0;i<5;i++){
            float f=float(i),u=x+.06*t*(1.+f)+f;
            float ridge=.08*abs(fract(u*3.)-.5)+.16*abs(sin(u*5.))+.04*sin(u*28.);
            if(y>ridge+f*.16-.48)k=.9-.16*f;
        }
    }else if(kind==13){
        vec2 q=p;
        for(int i=0;i<5;i++)q+=.12*vec2(sin(q.y*6.+t+float(i)),cos(q.x*5.-t));
        k=.8*glow(length(q),2.)+.24*sin(q.x*5.+q.y*4.+t);
    }else{
        k=glow(r-.28-.1*cos(a*7.+t)*sin(t*.5),14.)+.55*glow(r-.18-.08*sin(a*5.-t),18.);
    }
    k=clamp(k+.13*sound,0.,1.);
    vec2 px=uv*resolution;
    float order=(4.*bayer(px)+bayer(px/2.))/16.-.47;
    float diameter=max(2.,dots);
    float dotmask=1.-smoothstep(.19,.31,length(fract(px/diameter)-.5));
    vec3 base=mix(vec3(.013,.039,.102),tint.rgb,.26);
    vec3 light=mix(tint.rgb,vec3(.19,.95,.79),.35+.24*sin(x*3.+y+t*.2));
    vec3 col=mix(base,light,.09+.78*k);
    col+=strength*(.09*order+.31*dotmask*(.25+k));
    fragColor=vec4(clamp(col,0.,1.),1.)*qt_Opacity;
}
