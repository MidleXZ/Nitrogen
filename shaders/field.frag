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
        // Sunrise: layered sky, sun rising over water with reflection column and soft rays
        float hz=.08+.012*sin(t*.5);
        if(y>hz){
            float sky=(y-hz)/(.5-hz);
            k+=.12+.22*sky;
            float sx=-.06+.03*sin(t*.3),sy=hz+.10+.02*sin(t*.4);
            float d=length(vec2(x-sx,y-sy));
            k+=.72*glow(d-.085,13.)+.55*(1.-smoothstep(.082,.09,d));
            float ray=pow(max(0.,sin(a*22.+t*.6)*.5+.5),3.)*smoothstep(.1,.22,d)*(1.-smoothstep(.22,.5,d));
            k+=.28*ray*(y>sy?1.:.4);
            k+=.32*glow(y-hz,16.)*(.8+.2*cos(x*6.-t));
        }else{
            float dp=hz-y;
            k+=.34*glow(y-hz,10.)*(.8+.2*cos(x*6.-t));
            float col=glow(x+.06-.03*sin(t*.3),10.+dp*22.);
            k+=col*(.18+.2*pow(.5+.5*sin(dp*150.-t*4.+sin(x*30.)*2.),2.))*(1.-smoothstep(.05,.32,dp));
            k+=.05*sin(y*90.+x*12.+t*1.5)*(1.-smoothstep(.02,.4,dp));
        }
    }else if(kind==1){
        // Horizon: hazy horizon line, cloud bands above, perspective water shimmer below
        float hz=.02+.006*sin(t*.5+x*2.);
        if(y>hz){
            float d=y-hz;
            float persp=d/(.06+d*2.2);
            float cloud=.22*glow(y-.28-.03*sin(x*3.+t*.4),26.)+.18*glow(y-.15-.02*sin(x*5.-t*.3),34.);
            k+=cloud+.28*glow(d,26.)*(.75+.25*cos(x*3.5-t*.8))+.16*glow(d-.09,42.);
            k+=.1+.12*smoothstep(hz,.5,y);
        }else{
            float d=hz-y;
            float persp=.5/(d+.035);
            float waves=sin(persp*2.4+sin(x*6.+t)*.8+t*1.6);
            float wave2=sin(persp*5.1-x*9.-t*2.2);
            float fade=1.-smoothstep(.03,.46,d);
            k+=.30*glow(y-hz,16.)*(.75+.25*cos(x*3.5-t*.8));
            k+=fade*(.16+.2*pow(.5+.5*waves,3.)+.12*pow(.5+.5*wave2,4.));
            k+=.24*glow(x-.12*sin(t*.25),12.)*fade*(.4+.6*pow(.5+.5*sin(persp*3.-t*2.),2.));
        }
    }else if(kind==2){
        float u=x+.55*y+.5*sin(t*.7);
        k=glow(u,5.)+.4*glow(u-.18,40.)+.3*glow(u+.23,15.);
    }else if(kind==3){
        // Band: bold diagonal ribbon with woven inner stripes and a thin companion ribbon
        float u=x*.84+y*.54;
        float w=sin(t*.5)*.05;
        float d=abs(u-.06-w);
        float ribbon=(1.-smoothstep(.085,.1,d))*(.62+.2*sin((x*.54-y*.84)*95.+t*4.));
        k+=ribbon+.42*glow(d-.095,40.)+.28*glow(d,7.);
        float u2=x*.84+y*.54+.36*sin(t*.4);
        k+=.42*glow(abs(u2),44.)+.18*glow(u2+.14,11.);
    }else if(kind==4){
        // Sun: large pulsing disc with corona rings and radial rays
        vec2 c=vec2(.16*cos(t*.5),.08*sin(t*.6));
        float d=length(p-c);
        float R=.23+.012*sin(t*1.2);
        float rays=pow(max(0.,cos(a*16.+t*.8)),5.);
        float rayBand=smoothstep(R*1.02,R*1.25,d)*(1.-smoothstep(R*2.1,R*3.4,d));
        k+=.78*(1.-smoothstep(R-.01,R+.005,d));
        k+=.6*glow(d-R,10.)+.34*glow(d-R-.075,22.)+.22*glow(d-R-.15,30.);
        k+=.42*rays*rayBand;
        k+=.28*glow(d,2.2);
    }else if(kind==5){
        float w=y+.18*sin(x*3.+t)+.14*cos(x*5.-t*.6);
        k=.62*glow(w,4.)+.42*glow(w+.16*sin(x*5.+t),9.)+.17*sin(x*25.+t)*glow(w,3.);
    }else if(kind==6){
        // Tide: interference caustic web drifting across the frame
        vec2 q=p+vec2(.12*sin(t*.35),.06*cos(t*.3));
        float c1=sin(q.x*11.+sin(q.y*7.+t*.9)*1.6+t);
        float c2=sin(q.y*13.+sin(q.x*9.-t*.7)*1.5-t*.8);
        float c3=sin((q.x+q.y)*9.+t*.6);
        float caust=pow(1.-abs(c1+c2)*.5,5.)+pow(1.-abs(c2+c3)*.5,6.)*.7;
        k+=.5*glow(y+.12*sin(x*4.+t*.5)-.02,5.)+.55*caust*(.4+.6*exp(-r*1.4));
    }else if(kind==7){
        // Dunes: layered smooth hill silhouettes with lit crests
        for(int i=0;i<5;i++){
            float f=float(i);
            float crest=-.34+f*.15+.085*sin(x*(2.1+f*.5)+f*1.7+t*.28)+.035*sin(x*(5.+f)+t*.5);
            if(y>crest){
                k=.14+.11*f+.1*exp(-(y-crest)*22.)-.08*(y-crest);
                k+=.045*sin(x*(7.+f*3.)+y*30.+t*.4)*exp(-(y-crest)*8.);
            }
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
        // Bloom: filled rosette with petals and glowing core
        float petal=abs(cos(a*4.+t*.25));
        float outer=.16+.17*petal*(.82+.18*sin(t*.7));
        float inner=.07+.1*abs(cos(a*4.+t*.25+1.2));
        float filled=1.-smoothstep(outer-.012,outer+.008,r);
        float innerFill=1.-smoothstep(inner-.01,inner+.008,r);
        k+=.55*filled*(.72+.28*cos(a*4.+t*.25))+ .22*glow(r-outer,26.)+.22*innerFill+.34*glow(r,12.);
    }
    k=clamp(k+.13*sound,0.,1.);
    vec2 px=uv*resolution;
    float order=(4.*bayer(px)+bayer(px/2.))/16.-.47;
    float diameter=max(1.6,dots);
    float dotmask=1.-smoothstep(.11,.25,length(fract(px/diameter)-.5));
    vec3 base=mix(vec3(.013,.039,.102),tint.rgb,.26);
    vec3 light=mix(tint.rgb,vec3(.19,.95,.79),.35+.24*sin(x*3.+y+t*.2));
    vec3 col=mix(base,light,.09+.78*k);
    col+=strength*(.05*order+.13*dotmask*(.25+k));
    fragColor=vec4(clamp(col,0.,1.),1.)*qt_Opacity;
}
