#version 440
// One sample per dot. Red holds light, green holds the blue-to-jade position.
layout(location=0) in vec2 qt_TexCoord0;
layout(location=0) out vec4 fragColor;
layout(std140,binding=0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float phase;
    vec2 grid;
    float sound;
    int kind;
    // The listener's own scene: shape, size, detail, colour and position x, y, light, spread.
    vec4 form;
    vec4 place;
};

float hash(vec2 p){
    vec3 q=fract(vec3(p.xyx)*.1031);
    q+=dot(q,q.yzx+33.33);
    return fract((q.x+q.y)*q.z);
}
float noise(vec2 p){
    vec2 i=floor(p),f=fract(p);
    f=f*f*(3.-2.*f);
    return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),mix(hash(i+vec2(0.,1.)),hash(i+vec2(1.,1.)),f.x),f.y);
}
float fbm(vec2 p){
    float v=0.,a=.5;
    for(int i=0;i<4;i++){v+=a*noise(p);p=mat2(1.6,1.2,-1.2,1.6)*p+7.3;a*=.5;}
    return v;
}
float seg(vec2 p,vec2 a,vec2 b){
    vec2 q=p-a,d=b-a;
    return length(q-d*clamp(dot(q,d)/max(dot(d,d),1e-5),0.,1.));
}
float below(float edge,float v,float soft){return 1.-smoothstep(edge-soft,edge+soft,v);}
vec2 star(vec2 i,float t){
    float h=hash(i),g=hash(i+41.7);
    return i+.5+.47*vec2(cos(h*6.28+t*.05),sin(g*6.28+t*.06))*(.35+.65*hash(i+7.7));
}
float link(vec2 g,vec2 a,vec2 b,float su){
    float len=length(a-b);
    return below(su*.62,seg(g,a,b),su*.5)*smoothstep(1.18,.45,len)*step(.16,hash(floor(a)+floor(b)+.5));
}
float tri(float x){return abs(fract(x)-.5)*2.;}
float massif(float x,float f){
    x+=f*3.37;
    return .60*tri(x*(.80+f*.12)+.16*noise(vec2(x*2.3,f)))+.25*tri(x*2.3+f*.31);
}
float ridge(float x,float f){
    return massif(x,f)+.09*tri(x*5.3+f*.7)+.07*noise(vec2(x*24.,f*5.+1.));
}
float dune(float x,float f,float t){
    float s=x+t*.005*(f+1.);
    return .105*sin(s*(1.35+f*.30)+f*2.1+.7*sin(s*.8+f))+.036*sin(s*(3.1+f*.4)+f*4.1);
}

void main(){
    vec2 p=(floor(qt_TexCoord0*grid)+.5-.5*grid)/grid.y;
    p.y=-p.y;
    float u=1./grid.y,ax=.5*grid.x/grid.y;
    float x=p.x,y=p.y,t=phase,k=0.,m=.3;
    if(kind==0){
        // Sunrise: half disc on a low horizon, ringed halos and a broken reflection.
        float hz=-.23,R=.27;
        vec2 c=vec2(ax*.48,hz+.035+.014*sin(t*.16));
        float d=length(p-c),o=max(0.,d-R);
        if(y>hz){
            float body=below(R,d,u);
            float ring=.5+.5*cos(o*58.-t*.45);
            float ray=pow(.5+.5*cos(atan(y-c.y,x-c.x)*20.+t*.10),5.);
            float sky=exp(-o*3.4)*(.30+.30*ring)+ray*exp(-o*2.)*.30+.12*exp(-(y-hz)*9.);
            k=mix(sky,.66+.34*smoothstep(0.,R,y-hz),body);
            m=mix(.10+.45*exp(-o*5.),.35+.65*smoothstep(0.,R,y-hz),body);
        }else{
            float q=hz-y;
            float w=.30*exp(-q*1.5)+.05*sin(q*70.-t*.9);
            float bar=smoothstep(-.1,.7,sin(pow(q,.72)*78.-t*1.1));
            k=below(w,abs(x-c.x),.07)*(.14+.70*bar)*exp(-q*2.6)+.34*exp(-q*70.);
            m=.55*exp(-q*4.);
        }
    }else if(kind==1){
        // Horizon: a lit line above a dot plane that travels toward the viewer.
        float q=.04-y;
        float wide=exp(-pow((x-ax*.38)/(ax*.95),2.));
        if(q<0.){
            float cloud=smoothstep(.46,.74,fbm(vec2(x*1.2+t*.015,y*8.)));
            k=wide*(.92*exp(q*34.)+.40*exp(q*7.)+.34*cloud*exp(q*4.));
            m=.12+.80*exp(q*14.);
        }else{
            float z=1./(q+.018);
            vec2 w=vec2(x*z*3.6,z*1.15+t*.30);
            float n=length(fract(w)-.5);
            float swell=.52+.48*sin(floor(w.x)*.55+floor(w.y)*.42+t*.25);
            k=smoothstep(.40,.17,n)*smoothstep(.02,.16,q)*(.25+.62*swell)+wide*.95*exp(-q*36.);
            m=.15+.65*swell*exp(-q*2.);
        }
    }else if(kind==2){
        // Beam: two wide shafts from the upper right, with dust crossing them.
        vec2 q=p-vec2(ax*1.02,.68);
        vec2 a=normalize(vec2(-.62-.02*sin(t*.12),-1.)),b=normalize(vec2(-1.32+.03*sin(t*.10),-.92));
        float la=dot(q,a),lb=dot(q,b);
        float va=dot(q,vec2(-a.y,a.x))/(.05+la*.17),vb=dot(q,vec2(-b.y,b.x))/(.04+lb*.13);
        float sa=smoothstep(-1.02,-.88,va)*smoothstep(1.,-.7,va)*exp(-la*.62);
        float sb=smoothstep(-1.02,-.88,vb)*smoothstep(1.,-.7,vb)*exp(-lb*.80);
        float lit=sa*.95+sb*.78;
        vec2 g=p*9.+vec2(t*.09,-t*.06),i=floor(g);
        float h=hash(i);
        float dust=smoothstep(.17,.03,length(fract(g)-.25-.5*vec2(h,hash(i+9.))))*step(.45,h)*(.6+.4*sin(t*.7+h*30.));
        k=lit+dust*(.10+.85*min(1.,lit*1.6))+.05*exp(-length(q)*1.4);
        m=.18+.55*sa+.25*dust;
    }else if(kind==3){
        // Band: a broad ribbon that turns, with tone travelling along it.
        float c=-.10+.085*sin(x*1.9+t*.17)+.030*sin(x*4.3-t*.13);
        float w=.155+.055*sin(x*1.5-t*.11+1.);
        float v=(y-c)/w;
        float turn=.5+.5*cos(v*2.4+2.*sin(x*1.8+t*.19)+x*1.4);
        float flow=.5+.5*sin(x*9.-t*.55+v*2.6);
        k=below(1.,abs(v),u/w)*(.16+.60*pow(turn,1.4)+.24*flow*turn);
        float c2=.17+.05*sin(x*2.3-t*.14+.7);
        k+=.24*exp(-abs(y-c2)*52.)+.10*exp(-abs(y-c)*4.5)*(1.-below(1.,abs(v),.03));
        m=clamp(.12+.55*(x/ax*.5+.5)+.32*turn,0.,1.);
    }else if(kind==4){
        // Sun: a large off-centre disc cut by widening slits, inside a slow corona.
        vec2 c=vec2(ax*.50,-.06);
        float R=.36,d=length(p-c),a=atan(y-c.y,x-c.x),h=(y-c.y)/R;
        float cut=clamp(.42-.52*(h+.25),0.,.62);
        float slit=step(cut,fract(h*5.5-t*.035));
        float body=below(R,d,u)*mix(1.,slit,step(h,.42));
        float o=max(0.,d-R);
        float flare=.62+.38*sin(a*7.+t*.21+1.4*sin(a*3.-t*.15));
        k=body*(.50+.50*smoothstep(-1.,.9,h))+(1.-below(R,d,u))*(.56*exp(-o*9.)*flare+.20*exp(-o*2.6));
        m=mix(.12+.25*flare*exp(-o*6.),smoothstep(-.9,.9,h),body);
    }else if(kind==5){
        // Aurora: three curtains with a bright hem and folds that climb.
        m=0.;
        for(int i=0;i<3;i++){
            float f=float(i),s=x*(1.15+f*.22)+f*2.4;
            float hem=-.20+f*.125+.095*sin(s*1.7+t*.12)+.040*sin(s*4.1-t*.17);
            float up=y-hem;
            float fold=.5+.5*sin(x*(15.+f*5.)+3.2*sin(s*2.6+t*.13)+t*.18);
            float veil=smoothstep(-.012,.02,up)*exp(-max(0.,up)*(5.6-2.2*fold))*(.26+.74*pow(fold,1.5));
            veil*=.45+.55*smoothstep(-ax,ax*.6,x);
            k+=veil*(1.-f*.20);
            m=max(m,exp(-max(0.,up)*8.)*step(-.02,up)*(1.-f*.22));
        }
        k+=.07*exp(-(y+.5)*4.);
        m=.08+.85*m;
    }else if(kind==6){
        // Tide: lit crests that roll up from the bottom edge in rows.
        m=0.;
        for(int i=0;i<7;i++){
            float f=float(i);
            float amp=.052-f*.0045;
            float crest=-.47+f*.098+amp*sin(x*(2.5+f*.23)+t*(.34-f*.02)+f*1.7)+.4*amp*sin(x*(5.7-f*.3)-t*.27+f);
            float down=crest-y,front=1.-f*.105;
            float line=exp(-abs(down)*95.)*(.55+.45*sin(x*2.1+f*1.9+t*.13));
            float body=step(0.,down)*exp(-down*19.)*.42;
            float v=(line+body)*front;
            if(v>k)m=.15+.75*line;
            k=max(k,v);
        }
    }else if(kind==7){
        // Dunes: side-lit ridges in parallax with wind ripples near the viewer.
        k=.12*exp(-abs(y-.16)*6.)+.26*exp(-length(p-vec2(ax*.62,.27))*5.);
        m=.25;
        for(int i=0;i<4;i++){
            float f=float(i);
            float c=.115-f*.165+dune(x,f,t);
            if(y<c){
                float slope=(dune(x+.015,f,t)-dune(x-.015,f,t))/.03,down=c-y;
                float lit=smoothstep(.16,-.26,slope-down*.55);
                float wind=.5+.5*sin((y+x*.16+.03*sin(x*5.+f))*(175.-f*24.));
                k=.045+lit*(.16+.74*exp(-down*(7.-f*.9)))*(.70+.30*wind)+(1.-lit)*.20*exp(-down*30.);
                m=.08+.72*lit*exp(-down*4.5);
            }
        }
    }else if(kind==8){
        // Orbit: thin tilted paths with small bodies around a bright core.
        vec2 q=p-vec2(ax*.42,-.03);
        float r=length(q);
        k=.95*exp(-r*17.)+.32*exp(-r*5.2)+below(.052,r,u);
        m=.9*exp(-r*7.);
        for(int i=0;i<4;i++){
            float f=float(i),a=-.42+f*.17,flat_=.30+f*.055,R=.17+f*.115;
            vec2 e=mat2(cos(a),-sin(a),sin(a),cos(a))*q;
            float d=abs(length(vec2(e.x,e.y/flat_))-R)*mix(flat_,1.,abs(e.x)/max(length(e),1e-4));
            k+=.40*exp(-d/(u*1.1));
            float w=t*(.30-f*.052)+f*2.2;
            vec2 b=vec2(cos(w),sin(w)*flat_)*R;
            float s=length(e-b),size=.020-f*.0018;
            float trail=exp(-d/(u*1.8))*exp(-mod(w-atan(e.y/flat_,e.x),6.2832)*1.7);
            k+=.55*trail+1.1*below(size,s,u)+.42*exp(-s*30.);
            m=max(m,max(.9*exp(-s*18.),.6*trail));
        }
    }else if(kind==9){
        // Ripple: rings on a tilted surface, spreading from an off-centre drop.
        vec2 q=(p-vec2(ax*.40,-.10))*vec2(1.,1.75);
        float r=length(q);
        float w=.5+.5*cos(r*36.-t*1.05);
        float swell=.62+.38*sin(r*6.-t*.35);
        k=pow(w,2.6)*exp(-r*1.45)*swell+.75*exp(-r*22.);
        vec2 s=(p-vec2(-ax*.52,-.34))*vec2(1.,1.75);
        float r2=length(s);
        k+=.40*pow(.5+.5*cos(r2*44.-t*.9+2.),3.)*exp(-r2*3.4);
        m=.10+.80*exp(-r*2.3)*w;
    }else if(kind==10){
        // Constellation: drifting stars that link to near neighbours.
        vec2 g=p*vec2(4.1,4.6)+vec2(t*.008+2.,5.),i=floor(g);
        vec2 s[9];
        float su=4.4*u,line=0.;
        for(int n=0;n<9;n++)s[n]=star(i+vec2(float(n%3)-1.,float(n/3)-1.),t);
        for(int n=0;n<9;n++)if(n!=4)line=max(line,link(g,s[4],s[n],su));
        line=max(line,max(link(g,s[1],s[3],su),link(g,s[1],s[5],su)));
        line=max(line,max(link(g,s[7],s[3],su),link(g,s[7],s[5],su)));
        float open_=.30+.70*smoothstep(-ax,ax*.5,x);
        k=.62*line*open_;
        m=.15;
        for(int n=0;n<9;n++){
            vec2 j=i+vec2(float(n%3)-1.,float(n/3)-1.);
            float h=hash(j+3.1),d=length(g-s[n]);
            float tw=(.70+.30*sin(t*(.35+h)+h*40.))*open_;
            k+=tw*(below(su*(.55+2.3*h*h),d,su*.6)+.42*exp(-d*(11.-6.5*h)));
            m=max(m,tw*exp(-d*5.));
        }
        vec2 far=floor(p*grid.y);
        k+=.42*step(.991,hash(far))*(.55+.45*sin(t*.5+hash(far+2.)*50.));
    }else if(kind==11){
        // Rain: three depths of streaks over a wet, glowing floor.
        k=.05+.24*exp(-length((p-vec2(ax*.5,-.44))*vec2(.8,2.2))*4.);
        m=.12;
        for(int i=0;i<3;i++){
            float f=float(i);
            float s=(x-y*.16)*(62.-f*18.);
            float id=floor(s),h=hash(vec2(id,f*7.+1.));
            float v=fract(y*(.95-f*.18)+t*(.24+f*.12+h*.12)+h*13.);
            float tail=smoothstep(.46-.08*f,0.,v)*smoothstep(0.,.012,v);
            float on=step(.52,h)*step(abs(fract(s)-.5),.52*max(.20,(62.-f*18.)*u));
            float drop=tail*on*(.30+.26*f);
            k+=drop;
            m=max(m,drop*1.15);
        }
        float g=(x-floor(x*4.)/4.-.125);
        float id=floor(x*4.),h=hash(vec2(id,floor(t*.35+hash(vec2(id,2.)))));
        float age=fract(t*.35+hash(vec2(id,2.)));
        float ring=length(vec2(g-(h-.5)*.12,(y+.43)*3.2))-age*.13;
        k+=.55*exp(-abs(ring)*70.)*(1.-age);
    }else if(kind==12){
        // Ridgeline: far peaks sit in haze and near ones fall into shadow.
        vec2 c=vec2(ax*.56,.27);
        float d=length(p-c);
        k=below(.066,d,u)+.38*exp(-d*5.)+.06;
        m=.25+.70*exp(-d*9.);
        for(int i=0;i<5;i++){
            float f=float(i),s=x+t*.0014*(f+1.);
            float crest=.115-f*.135+(.30+f*.02)*(ridge(s,f)-.42);
            if(y<crest){
                float down=crest-y,far=1.-f*.19;
                // The spine of each peak wanders as it descends.
                float side=s+.10*(noise(vec2(y*17.+f*9.,f))-.5)*smoothstep(0.,.10,down);
                float lit=smoothstep(.004,-.010,massif(side+.008,f)-massif(side-.008,f));
                k=far*(.11+.17*exp(-down*3.2)+.52*lit*exp(-down*4.4)+.50*exp(-down*80.));
                m=.05+far*(.55*lit*exp(-down*5.)+.30*exp(-down*60.));
            }
        }
    }else if(kind==13){
        // Nebula: slow cloud folded through itself.
        vec2 q=p*2.1+vec2(3.,1.);
        vec2 a=vec2(fbm(q+t*.012),fbm(q+vec2(5.2,1.3)-t*.010));
        vec2 b=vec2(fbm(q+2.6*a+vec2(1.7,9.2)),fbm(q+2.6*a+vec2(8.3,2.8)));
        float v=fbm(q+2.4*b);
        float core=exp(-length((p-vec2(ax*.38,.0))*vec2(.75,1.25))*2.1);
        k=smoothstep(.34,.80,v)*(.35+1.05*core)+.22*pow(max(0.,b.x-.25),1.5);
        m=clamp(.05+1.35*(a.y-.30)+.35*core,0.,1.);
        vec2 s=floor(p*grid.y);
        k+=.60*step(.994,hash(s))*(.45+.55*sin(t*.6+hash(s+4.)*60.));
    }else if(kind==15){
        // A scene from the editor. Six shapes share the same controls.
        vec2 q=p-place.xy*vec2(ax,.5);
        float shape=form.x,size=.06+form.y*.50,fine=form.z,r=length(q),a=atan(q.y,q.x),spread=.6+place.w*5.;
        if(shape<.5){
            float o=max(0.,r-size);
            k=below(size,r,u)*(.55+.45*smoothstep(-size,size,q.y))+step(size,r)*exp(-o*(7.-spread))*(.20+.55*pow(.5+.5*cos(o*(24.+90.*fine)-t*.8),2.));
            m=form.w*exp(-o*3.)+.35*below(size,r,u)*form.w;
        }else if(shape<1.5){
            for(int i=0;i<6;i++){
                float f=float(i),w=q.y+.42-f*.14*(.5+size*1.6)+size*.30*sin(x*(2.+fine*9.)+t*(.25+.07*f)+f*1.3);
                k=max(k,exp(-abs(w)*(46.-spread*6.))*(1.-f*.11)+.10*step(w,0.)*exp(w*6.));
                m=max(m,form.w*exp(-abs(w)*24.));
            }
        }else if(shape<2.5){
            float ray=pow(.5+.5*cos(a*floor(4.+fine*28.)+t*.18),2.+(1.-form.y)*12.);
            k=ray*exp(-r*(3.4-spread*.5))+.9*exp(-r*r/(size*size*.12));
            m=form.w*(exp(-r*2.4)+.3*ray);
        }else if(shape<3.5){
            float n=6.+fine*26.;
            vec2 g=p*n+vec2(0.,t*.35),id=floor(g);
            float h=hash(id),d=length(fract(g)-.5-.28*vec2(cos(h*6.28+t*.4),sin(h*6.28+t*.5)));
            k=below(.10+size*.62*h,d,.08)*step(1.-(.25+place.w*.7),hash(id+5.))*(.35+.65*(.5+.5*sin(t*.9+h*40.)))*(.35+.65*exp(-r*1.4));
            m=form.w*(.3+h*.7);
        }else if(shape<4.5){
            vec2 w=p*(1.2+fine*4.)+vec2(t*.03,-t*.02);
            float v=fbm(w+2.2*fbm(w+t*.02));
            k=smoothstep(.62-size*.55,.95-size*.30,v)*(.25+1.1*exp(-r*(2.8-spread*.45)));
            m=clamp(form.w*(v*1.7-.25),0.,1.);
        }else{
            float n=5.+fine*22.;
            float s=.5+.5*sin((x+.35*size*sin(y*6.+t*.3))*n),z=.5+.5*sin((y+.35*size*sin(x*5.-t*.25))*n);
            k=pow(max(s,z),6.-form.y*4.)*(.12+.95*exp(-r*(3.-spread*.5)));
            m=form.w*(.2+.8*s*z);
        }
        k*=.35+place.z*1.1;
    }else{
        // Bloom: oversized petals that open out of the lower right corner.
        vec2 q=p-vec2(ax*.70,-.34);
        float r=length(q),a=atan(q.y,q.x);
        k=.04;m=.1;
        for(int i=4;i>=0;i--){
            float f=float(i),open=.5+.5*sin(t*.10-f*.55);
            float R=.17+f*.165+.028*open;
            float s=a*2.5+f*.92+t*.010*(1.+f*.3);
            float axis=abs(sin(s)),lobe=abs(cos(s));
            float in_=R*(.36+.64*pow(lobe,.55)*(1.-.18*pow(lobe,14.)))-r;
            if(in_>0.){
                float depth=1.-f*.14;
                float rim=exp(-in_*21.);
                float fold=pow(1.-axis,5.)*smoothstep(0.,.10,in_);
                float vein=pow(.5+.5*cos(axis*26.),3.)*smoothstep(.02,.16,in_);
                float root=smoothstep(R*.95,R*.25,r);
                k=(.15+.88*rim+.34*fold+.16*vein)*depth*(1.-.62*root);
                m=(.12+.72*rim+.35*fold)*depth;
            }
        }
        k+=.95*exp(-r*20.)+.30*pow(.5+.5*cos(a*9.),2.)*exp(-abs(r-.075)*70.);
        m=max(m,exp(-r*9.));
    }
    k*=1.+.34*sound;
    fragColor=vec4(clamp(k,0.,1.),clamp(m,0.,1.),0.,1.);
}
