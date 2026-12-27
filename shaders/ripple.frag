#version 440
// Rings of light that leave the play button on strong beats, seen through the window's lattice.
layout(location=0) in vec2 qt_TexCoord0;
layout(location=0) out vec4 fragColor;
layout(std140,binding=0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float pitch;
    vec2 resolution;
    vec2 origin;
    vec2 centre;
    vec4 ages;
    vec4 force;
    vec4 blue;
    vec4 mint;
    float reach;
    float radius;
};
void main(){
    vec2 px=floor(qt_TexCoord0*resolution)+.5;
    vec2 c=(floor((px+origin)/pitch)+.5)*pitch-origin;
    float far=length(c-centre)/reach,k=0.;
    for(int i=0;i<4;i++){
        float age=ages[i];
        if(age>=1.)continue;
        float ring=exp(-pow((far-.06-age*.94)/(.035+.05*age),2.));
        k=max(k,ring*pow(1.-age,1.4)*force[i]);
    }
    float r=.44*sqrt(k),aa=.62/pitch;
    float a=(1.-smoothstep(r-aa,r+aa,length(px-c)/pitch))*smoothstep(.02,.08,k)*(.18+.62*k);
    vec2 q=abs(px-.5*resolution)-(.5*resolution-radius);
    a*=1.-smoothstep(radius-.8,radius+.4,length(max(q,vec2(0.))));
    fragColor=vec4(mix(mint.rgb,blue.rgb,clamp(far*1.3,0.,1.))*a,a)*qt_Opacity;
}
