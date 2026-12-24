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
        // Sunrise: bold sky, large sun rising over water with a bright reflection column and rays
        float hz=.08+.012*sin(t*.5);
        if(y>hz){
            float sky=(y-hz)/(.5-hz);
            k+=.16+.28*sky;
            float sx=-.06+.03*sin(t*.3),sy=hz+.12+.02*sin(t*.4);
            float d=length(vec2(x-sx,y-sy));
            float R=.115;
            k+=.95*(1.-smoothstep(R-.012,R+.006,d));
            k+=.88*glow(d-R,11.)+.62*glow(d-R-.075,20.)+.30*glow(d-R-.15,26.);
            float ray=pow(max(0.,sin(a*18.+t*.6)*.5+.5),2.)*smoothstep(R*1.02,R*1.3,d)*(1.-smoothstep(R*2.2,R*3.6,d));
            k+=.46*ray*(y>sy?1.:.45);
            k+=.44*glow(y-hz,14.)*(.78+.22*cos(x*6.-t));
        }else{
            float dp=hz-y;
            k+=.46*glow(y-hz,9.)*(.78+.22*cos(x*6.-t));
            float col=glow(x+.06-.03*sin(t*.3),8.+dp*18.);
            k+=col*(.32+.32*pow(.5+.5*sin(dp*140.-t*4.+sin(x*30.)*2.),2.))*(1.-smoothstep(.06,.4,dp));
            k+=.07*sin(y*80.+x*12.+t*1.5)*(1.-smoothstep(.02,.4,dp));
        }
    }else if(kind==1){
        // Horizon: bright horizon line, bold cloud bands above, strong perspective water shimmer below
        float hz=.02+.006*sin(t*.5+x*2.);
        if(y>hz){
            float d=y-hz;
            float cloud=.40*glow(y-.30-.03*sin(x*3.+t*.4),24.)+.32*glow(y-.16-.02*sin(x*5.-t*.3),30.);
            k+=cloud+.50*glow(d,22.)*(.72+.28*cos(x*3.5-t*.8))+.28*glow(d-.10,36.);
            k+=.15+.20*smoothstep(hz,.5,y);
        }else{
            float d=hz-y;
            float persp=.5/(d+.035);
            float waves=sin(persp*2.4+sin(x*6.+t)*.8+t*1.6);
            float wave2=sin(persp*5.1-x*9.-t*2.2);
            float fade=1.-smoothstep(.04,.50,d);
            k+=.44*glow(y-hz,14.)*(.72+.28*cos(x*3.5-t*.8));
            k+=fade*(.26+.32*pow(.5+.5*waves,3.)+.22*pow(.5+.5*wave2,4.));
            k+=.36*glow(x-.12*sin(t*.25),10.)*fade*(.4+.6*pow(.5+.5*sin(persp*3.-t*2.),2.));
        }
    }else if(kind==2){
        float u=x+.55*y+.5*sin(t*.7);
        k=glow(u,5.)+.4*glow(u-.18,40.)+.3*glow(u+.23,15.);
    }else if(kind==3){
        // Band: wide horizontal ribbon with woven vertical stripes and a thin companion line
        float u=y+.035*sin(x*2.2+t*.5)+.015*sin(x*5.3-t*.4);
        float w=.02*sin(t*.35);
        float halfW=.13+.014*sin(x*1.6-t*.3);
        float d=abs(u-w);
        float ribbon=(1.-smoothstep(halfW-.012,halfW,d))*(.66+.18*sin(x*64.+t*3.2));
        k+=ribbon+.36*glow(d-halfW,26.)+.22*glow(d,6.);
        float u2=y+.29+.03*sin(x*1.4+t*.45);
        k+=.40*glow(abs(u2),40.)+.16*glow(abs(u2),10.);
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
