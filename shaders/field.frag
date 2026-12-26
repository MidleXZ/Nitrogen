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
float band(float d,float w){return 1.-smoothstep(0.,w,abs(d));}
float disc(float d,float r){return 1.-smoothstep(r-.009,r+.005,d);}
float bayer2(vec2 p){
    vec2 b=mod(floor(p),2.);
    return 2.*abs(b.x-b.y)+b.y;
}
float bayer8(vec2 p){return (16.*bayer2(p)+8.*bayer2(floor(p*.5))+bayer2(floor(p*.25)))/64.;}
float vnoise(vec2 p){
    vec2 i=floor(p),f=fract(p);
    f=f*f*(3.-2.*f);
    return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),mix(hash(i+vec2(0.,1.)),hash(i+vec2(1.,1.)),f.x),f.y);
}
float segDist(vec2 p,vec2 a,vec2 b){
    vec2 pa=p-a,ba=b-a;
    float h=clamp(dot(pa,ba)/dot(ba,ba),0.,1.);
    return length(pa-ba*h);
}
float starNode(vec2 p,vec2 q,float aspect,float pulse){
    vec2 c=vec2(q.x*aspect/1.7778,q.y);
    float d=length(p-c);
    return (0.82*glow(d,36.)+0.66*disc(d,0.022)+0.28*glow(d,7.))*pulse;
}

void main(){
    vec2 uv=qt_TexCoord0;
    vec2 p=uv-.5;
    float aspect=resolution.x/max(1.,resolution.y);
    p.x*=aspect;
    vec2 q=vec2((uv.x-.5)*1.7778,uv.y-.5);
    float t=phase*.42;
    float x=p.x,y=p.y,r=length(p),a=atan(y,x);
    float k=0.;
    if(kind==0){
        // Sunrise: a low sun over water, with cloud shelves, rays and a broken reflection column.
        float hz=.10+.012*sin(t*.45);
        if(y>hz){
            float sky=(y-hz)/(.5-hz);
            k+=.12+.34*sky;
            float cloud=vnoise(vec2(x*3.1+t*.03,y*10.-hz*3.));
            k+=.18*smoothstep(.52,.82,cloud)*smoothstep(hz+.03,hz+.30,y);
            float sx=-.05+.03*sin(t*.22),sy=hz+.105+.012*sin(t*.3);
            float d=length(vec2(x-sx,y-sy)),R=.105;
            k+=1.04*disc(d,R);
            k+=.82*glow(d-R,11.)+.48*glow(d-R-.07,20.)+.24*glow(d-R-.16,28.);
            float sa=atan(y-sy,x-sx);
            float rays=pow(max(0.,sin(sa*18.+t*.25)),4.)*smoothstep(R*1.05,R*1.35,d)*(1.-smoothstep(R*2.4,R*4.,d));
            k+=.36*rays*smoothstep(hz,hz+.06,y);
            k+=.42*glow(y-hz,14.)*(.72+.28*cos(x*5.-t*.3));
        }else{
            float dp=hz-y;
            k+=.38*glow(y-hz,10.)*(.76+.24*cos(x*5.-t*.3));
            float col=glow(x+.05-.03*sin(t*.22),5.+dp*22.);
            float shim=.45+.55*pow(.5+.5*sin(dp*130.-t*2.2+sin(x*26.)*1.5),2.);
            k+=col*shim*(.52+.25*(1.-smoothstep(0.,.35,dp)));
            k+=.10*sin(y*95.+sin(x*9.)*1.2+t*1.2)*(1.-smoothstep(.02,.5,dp));
        }
    }else if(kind==1){
        // Horizon: banded clouds above a bright waterline, with perspective swell and glitter path.
        float hz=.015+.006*sin(t*.4+x*1.5);
        if(y>hz){
            float d=y-hz;
            k+=.38*glow(y-.36-.025*sin(x*2.6+t*.2),18.);
            k+=.32*glow(y-.24-.02*sin(x*4.1-t*.25),22.);
            k+=.26*glow(y-.12-.012*sin(x*6.+t*.3),28.);
            k+=.12*smoothstep(hz,.5,y);
            k+=.58*glow(d,20.)*(.68+.32*cos(x*3.2-t*.5));
            k+=.20*glow(d-.05,36.);
            k+=.22*glow(length(vec2(x+.24,y-(hz+.07))),6.);
        }else{
            float d=hz-y;
            float fade=1.-smoothstep(.04,.5,d);
            float persp=.55/(d+.035);
            float w1=sin(persp*2.2+sin(x*5.+t*.6)*.9+t*1.3);
            float w2=sin(persp*4.7-x*8.-t*1.7);
            k+=.42*glow(y-hz,16.)*(.7+.3*cos(x*3.2-t*.5));
            k+=fade*(.15+.28*pow(.5+.5*w1,3.)+.20*pow(.5+.5*w2,4.));
            k+=.30*glow(x+.24,7.)*fade*(.4+.6*pow(.5+.5*sin(persp*3.-t*1.8),2.));
        }
    }else if(kind==2){
        // Beam: three raking shafts from the upper left, a soft floor mist and drifting motes.
        vec2 src=vec2(-.58,.48);
        float ba=atan(src.y-y,x-src.x);
        float br=length(vec2(x-src.x,y-src.y));
        float shafts=glow(ba-.52-.03*sin(t*.2),12.)+.68*glow(ba-.70,17.)+.46*glow(ba-.91+.025*sin(t*.25),23.);
        float fall=exp(-br*1.05)*smoothstep(.05,.4,br);
        k+=shafts*fall*.86;
        k+=.34*glow(length(vec2(x-src.x,y-src.y)),4.2);
        k+=.13*glow(y+.29,9.)*(.62+.38*sin(x*2.4-t*.4));
        vec2 gp=p*24.+vec2(t*.25,-t*.18);
        vec2 cell=floor(gp);
        float h=hash(cell);
        vec2 off=vec2(.25+.5*h,.25+.5*fract(h*7.3));
        float mote=glow(length(fract(gp)-off),14.);
        k+=.22*mote*step(.72,h)*(.6+.4*sin(t*1.3+h*20.));
    }else if(kind==3){
        // Band: a wide woven ribbon riding a slow wave, with companion threads and a reflected echo.
        float yc=.03+.045*sin(x*2.+t*.35)+.018*sin(x*4.7-t*.45);
        float halfW=.135+.018*sin(x*1.4-t*.3);
        float d=abs(y-yc);
        float inside=1.-smoothstep(halfW-.012,halfW+.008,d);
        float threads=.5+.5*sin(x*72.+t*2.+sin(y*22.+t)*1.2);
        k+=.66*inside*(.62+.38*threads);
        k+=.38*glow(d-halfW,24.);
        k+=.15*glow(d,8.)*(.7+.3*sin(x*9.+t));
        float y2=.32+.035*sin(x*1.7+t*.5);
        k+=.30*glow(y-y2,42.)+.14*glow(y-y2,12.);
        float y3=-.25-.02*sin(x*1.5-t*.25);
        k+=.14*glow(y-y3,28.);
    }else if(kind==4){
        // Sun: a large luminous disc with structured corona rings, soft bloom and slow rays.
        vec2 c=vec2(.08+.025*sin(t*.35),.02+.015*cos(t*.4));
        float d=length(vec2(x-c.x,y-c.y));
        float R=.185+.008*sin(t*.9);
        float sa=atan(y-c.y,x-c.x);
        float rays=pow(max(0.,cos(sa*14.+t*.35)),6.);
        float rayBand=smoothstep(R*1.02,R*1.2,d)*(1.-smoothstep(R*2.,R*3.4,d));
        k+=.92*disc(d,R);
        k+=.18*disc(d,R)*(.5+.5*sin(x*22.+y*14.-t*.8));
        k+=.66*glow(d-R,12.)+.36*glow(d-R-.075,24.)+.20*glow(d-R-.16,32.);
        k+=.44*rays*rayBand;
        k+=.26*band(d-R*1.32,.004)+.15*band(d-R*1.55,.003);
        k+=.16*glow(d,1.8);
    }else if(kind==5){
        // Aurora: three lifted curtains with vertical striations over a quiet, reflected horizon.
        k+=.05+.09*smoothstep(-.2,.45,y);
        for(int i=0;i<3;i++){
            float f=float(i);
            float base=-.16+f*.19;
            float curve=base+.10*sin(x*(1.5+f*.45)+t*(.32+f*.06)+f*2.1)+.035*sin(x*4.-t*.5+f);
            float height=.28+f*.04;
            float edge=smoothstep(curve-.02,curve+.025,y);
            float fade=1.-smoothstep(curve+.015,curve+height,y);
            float rays=.58+.42*sin(x*(30.+f*14.)+sin(y*10.+t*.5+f)*1.6+t*.7+f*2.);
            k+=(.42-f*.06)*edge*fade*(.55+.45*rays);
            k+=.20*glow(y-curve,22.)*(1.-smoothstep(0.,.18,y-curve));
        }
        k+=.30*glow(y+.36,30.)*(.7+.3*cos(x*2.5-t*.3));
    }else if(kind==6){
        // Tide: a drifting caustic web with two swell bands and a fine foaming crest.
        vec2 wq=p+vec2(.10*sin(t*.32),.055*cos(t*.27));
        float c1=sin(wq.x*11.+sin(wq.y*7.+t*.8)*1.6+t*.9);
        float c2=sin(wq.y*13.+sin(wq.x*9.-t*.65)*1.5-t*.7);
        float c3=sin((wq.x+wq.y)*8.5+t*.55);
        float caust=pow(1.-abs(c1+c2)*.5,5.)+.70*pow(1.-abs(c2+c3)*.5,6.);
        k+=caust*(.30+.46*exp(-r*1.1));
        float s1=y+.14+.10*sin(x*3.+t*.7);
        float s2=y+.30+.06*sin(x*4.5-t*.5);
        k+=.34*glow(s1,13.)+.20*glow(s1,36.)+.16*glow(s2,22.);
        k+=.26*band(s1,.012)*(.6+.4*sin(x*46.+t*1.5));
    }else if(kind==7){
        // Dunes: five smooth silhouettes receding into a low, softly glowing sky.
        k+=.10+.16*smoothstep(-.2,.5,y);
        k+=.22*glow(length(vec2(x+.30,y-.26)),4.);
        for(int i=0;i<5;i++){
            float f=float(i);
            float crest=.18-f*.095+.06*sin(x*(1.8+f*.35)+f*1.4+t*.18)+.02*sin(x*(4.2+f*.6)+t*.3+f);
            if(y<crest){
                float d=crest-y;
                k=.34-.05*f+.25*exp(-d*18.)-.10*d;
                k+=.04*sin(x*(7.+f*2.)+y*30.+t*.25)*exp(-d*8.);
            }
        }
    }else if(kind==8){
        // Orbit: three tilted rings around a bright core, each carrying one slow bead.
        vec2 c=vec2(.03*sin(t*.25),0.);
        vec2 oq=vec2(x-c.x,y-c.y);
        for(int i=0;i<3;i++){
            float f=float(i);
            float ang=t*(.25-f*.05)+f*.9;
            float ca=cos(ang),sa=sin(ang);
            vec2 er=vec2(oq.x*ca+oq.y*sa,-oq.x*sa+oq.y*ca);
            float tilt=.48+f*.12;
            vec2 e=vec2(er.x,er.y/tilt);
            float rad=.22+f*.11;
            float d=length(e)-rad;
            k+=.44*glow(d,26.)+.38*band(d,.006);
            float ba=t*(.55+f*.18)+f*2.1;
            vec2 bp=vec2(cos(ba)*rad,sin(ba)*rad*tilt);
            bp=vec2(bp.x*ca-bp.y*sa,bp.x*sa+bp.y*ca);
            float bd=length(oq-bp);
            k+=.52*glow(bd,34.)+.74*disc(bd,.028)+.30*glow(bd,7.);
        }
        k+=.80*glow(length(oq),42.)+.52*glow(length(oq),11.)+.24*glow(length(oq),4.);
    }else if(kind==9){
        // Ripple: two offset wave sources whose rings cross and interfere as they fade.
        vec2 s1=vec2(-.16+.03*sin(t*.3),.04);
        vec2 s2=vec2(.22,-.10+.02*cos(t*.25));
        float r1=length(vec2(x-s1.x,y-s1.y));
        float r2=length(vec2(x-s2.x,y-s2.y));
        k+=.46*pow(.5+.5*cos(r1*46.-t*2.4),3.)*exp(-r1*1.55);
        k+=.32*pow(.5+.5*cos(r2*38.-t*1.7+1.2),4.)*exp(-r2*1.9);
        k+=.55*glow(r1,16.)+.24*glow(r1,4.5);
        k+=.40*glow(r2,20.)+.17*glow(r2,6.);
        k+=.15*(.5+.5*sin(r1*14.-r2*11.-t*1.2))*exp(-min(r1,r2)*2.);
    }else if(kind==10){
        // Constellation: a linked chain of bright nodes above a quiet field of distant stars.
        vec2 n0=vec2(-.64,.16),n1=vec2(-.42,.30),n2=vec2(-.26,.12),n3=vec2(-.06,.26);
        vec2 n4=vec2(.12,.08),n5=vec2(.34,.20),n6=vec2(.56,.02),n7=vec2(.42,-.22);
        vec2 n8=vec2(.16,-.14),n9=vec2(-.06,-.30),n10=vec2(-.34,-.20),n11=vec2(-.56,-.06);
        float lines=0.;
        lines+=band(segDist(q,n0,n1),.009)+band(segDist(q,n1,n2),.009)+band(segDist(q,n2,n3),.009);
        lines+=band(segDist(q,n3,n4),.009)+band(segDist(q,n4,n5),.009)+band(segDist(q,n5,n6),.009);
        lines+=band(segDist(q,n6,n7),.009)+band(segDist(q,n7,n8),.009)+band(segDist(q,n8,n9),.009);
        lines+=band(segDist(q,n9,n10),.009)+band(segDist(q,n10,n11),.009)+band(segDist(q,n11,n0),.009);
        float web=0.;
        web+=glow(segDist(q,n0,n1),30.)+glow(segDist(q,n1,n2),30.)+glow(segDist(q,n2,n3),30.);
        web+=glow(segDist(q,n3,n4),30.)+glow(segDist(q,n4,n5),30.)+glow(segDist(q,n5,n6),30.);
        web+=glow(segDist(q,n6,n7),30.)+glow(segDist(q,n7,n8),30.)+glow(segDist(q,n8,n9),30.);
        web+=glow(segDist(q,n9,n10),30.)+glow(segDist(q,n10,n11),30.)+glow(segDist(q,n11,n0),30.);
        k+=.78*lines+.26*web+.06;
        k+=1.25*starNode(p,n0,aspect,.85+.15*sin(t*1.3));
        k+=1.42*starNode(p,n1,aspect,.85+.15*sin(t*1.5+1.));
        k+=1.25*starNode(p,n2,aspect,.85+.15*sin(t*1.1+2.));
        k+=1.36*starNode(p,n3,aspect,.85+.15*sin(t*1.6+3.));
        k+=1.25*starNode(p,n4,aspect,.85+.15*sin(t*1.2+4.));
        k+=1.25*starNode(p,n5,aspect,.85+.15*sin(t*1.4+5.));
        k+=1.46*starNode(p,n6,aspect,.85+.15*sin(t*1.7+6.));
        k+=1.25*starNode(p,n7,aspect,.85+.15*sin(t*1.1+7.));
        k+=1.25*starNode(p,n8,aspect,.85+.15*sin(t*1.5+8.));
        k+=1.38*starNode(p,n9,aspect,.85+.15*sin(t*1.3+9.));
        k+=1.25*starNode(p,n10,aspect,.85+.15*sin(t*1.6+10.));
        k+=1.25*starNode(p,n11,aspect,.85+.15*sin(t*1.2+11.));
        vec2 gp=p*19.;
        vec2 cell=floor(gp);
        float h=hash(cell);
        vec2 off=vec2(.2+.6*fract(h*13.1),.2+.6*fract(h*7.7));
        float star=glow(length(fract(gp)-off),9.)*step(.66,h)*(.35+.65*pow(.5+.5*sin(t*(.7+h)+h*40.),2.));
        k+=.32*star+.05*h;
    }else if(kind==11){
        // Rain: two parallax layers of slanted streaks over a soft lamp glow and low splash rings.
        k+=.12+.12*smoothstep(-.4,.4,y);
        k+=.34*glow(length(vec2((x-.34)*1.3,y+.20)),5.5);
        for(int i=0;i<2;i++){
            float f=float(i);
            float slant=x+y*(.28+f*.08);
            float gu=slant*(28.-f*9.);
            float col=glow(fract(gu)-.5,7.);
            float h=hash(vec2(floor(gu),1.+f*3.));
            float gv=y*(1.5+f*.65)-t*(.9+h*1.1)+h*17.;
            float fr=fract(gv);
            float streak=(1.-smoothstep(0.,.38,fr))*(.68+.32*sin(fr*20.+h*18.));
            k+=col*streak*(.62+f*.08)*(.5+.5*h);
        }
        float splash=pow(.5+.5*cos(length(vec2(x*1.6,y+.42))*70.-t*2.),6.)*smoothstep(-.22,-.46,y);
        k+=.20*splash*(.65+.35*cos(x*18.+t));
    }else if(kind==12){
        // Ridgeline: jagged mountain silhouettes in atmospheric perspective under a high glow.
        k+=.12+.14*smoothstep(-.2,.45,y);
        k+=.34*glow(length(vec2(x+.22,y-.26)),4.5);
        for(int i=0;i<5;i++){
            float f=float(i);
            float crest=.26-f*.10+.12*abs(sin(x*(1.3+f*.22)+f*1.3+t*.05*(f+1.)))+.045*abs(sin(x*(3.4+f*.4)-f*.7+t*.08));
            if(y<crest){
                float d=crest-y;
                k=.50-.055*f+.34*exp(-d*24.)-.07*d;
                k+=.04*sin(x*40.+y*48.+f*3.)*exp(-d*8.);
            }
        }
    }else if(kind==13){
        // Nebula: folded cloud volumes, a bright core, a dark dust lane and scattered stars.
        vec2 nq=p+vec2(.10*sin(p.y*5.+t*.3),.08*cos(p.x*4.5-t*.25));
        float n1=vnoise(nq*3.2+vec2(t*.08,-t*.05));
        float n2=vnoise(nq*6.5-vec2(t*.1,t*.07)+4.);
        float n3=vnoise(nq*11.+vec2(t*.05,2.));
        float cloud=pow(clamp((n1*.56+n2*.34+n3*.12)*1.38,0.,1.),2.1);
        float lane=smoothstep(.42,.62,vnoise(nq*4.4+vec2(2.1,-t*.04)));
        float core=exp(-length(nq-vec2(.02+.03*sin(t*.2),.03))*3.2);
        k+=cloud*(.70+.46*core)*(1.-.42*lane);
        k+=.62*core*core+.28*glow(length(nq),4.2);
        vec2 gp=p*22.;
        vec2 cell=floor(gp);
        float h=hash(cell);
        vec2 off=vec2(.2+.6*fract(h*9.3),.2+.6*fract(h*5.1));
        float star=glow(length(fract(gp)-off),10.)*step(.72,h)*(.4+.6*pow(.5+.5*sin(t*(.8+h)+h*30.),2.));
        k+=.28*star;
    }else{
        // Bloom: layered eight-petal rosette with quilting veins, stamen beads and a bright heart.
        float spin=t*.12;
        float outerR=.20+.12*pow(abs(cos(a*4.+spin)),1.4)*(.85+.15*sin(t*.5));
        float outerFill=1.-smoothstep(outerR-.014,outerR+.006,r);
        float innerA=a*4.-spin*1.4+.785;
        float innerR=.10+.09*pow(abs(cos(innerA)),1.6)*(.85+.15*sin(t*.55+1.));
        float innerFill=1.-smoothstep(innerR-.012,innerR+.005,r);
        float vein=.8+.2*sin(a*16.+r*22.-t*.3);
        k+=outerFill*(.30+.14*(1.-r/.36))*vein;
        k+=.32*glow(r-outerR,24.);
        k+=innerFill*.52*(.75+.25*sin(innerA*2.-r*30.+t*.4));
        k+=.34*glow(r-innerR,26.);
        k+=.62*disc(r,.045)+.40*glow(r,18.)+.20*glow(r,4.5);
        k+=.55*glow(r-.075,38.)*pow(abs(cos(a*4.-t*.15)),18.);
    }
    k=clamp(k+.11*sound,0.,1.);
    vec2 px=floor(uv*resolution);
    float order=bayer8(px)-.5;
    float diameter=max(1.6,dots);
    float dotmask=1.-smoothstep(.11,.25,length(fract(px/diameter)-.5));
    vec3 base=mix(vec3(.013,.039,.102),tint.rgb,.24);
    vec3 light=mix(tint.rgb,vec3(.19,.95,.79),.32+.22*sin(x*2.5+y+t*.2));
    vec3 col=mix(base,light,.11+.73*k);
    col+=strength*(.055*order+.14*dotmask*(.22+k));
    fragColor=vec4(clamp(col,0.,1.),1.)*qt_Opacity;
}
