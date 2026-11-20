#include <common>

uniform vec3 iResolution;
uniform float iTime;
uniform vec4 iMouse;

//#define MOUSEWAVE
#define STANDINGWAVE
//#define TRIPLEWAVE
//#define HARMONICWAVE

float wavefront(float r, float t, float Power, float Period, float Wavelength, float PhaseOffset) {
    // This is the intensity in 2d space. Measured in Watts per meter
    float Intensity = Power / (2.0*PI*r);
    float Amplitude = sqrt(Intensity);
    return Amplitude * sin( (2.0*PI*r/Wavelength) - (2.0*PI*t/Period) + PhaseOffset);
}

void mainImage( out vec4 fragColor, in vec2 fragCoord )
{
    // Normalized pixel coordinates (from -1 to 1)
    vec2 uv = fragCoord/iResolution.xy;
    vec2 muv = iMouse.xy/iResolution.xy;
   
    uv -= vec2(.5);
    muv -= vec2(.5);
   
    uv *= 2.0;
    muv *= 2.0;
   
    uv.x *= iResolution.x/iResolution.y;
    muv.x *= iResolution.x/iResolution.y;
   
    #ifdef MOUSEWAVE
    float r1 = length(uv-muv);
    float r2 = length(uv-vec2(0.7,0.5));
    float r3 = length(uv-vec2(-0.7,0.0));
   
    // wave * given color
    // In the end, we add these waves together. 
    // Right now, we are interpreting the colors as different amplitude channels
    // think of it as 3 independent wave mediums occupying the same space
    #define INDEPENDENTAMPLITUDES
    
    #ifdef INDEPENDENTAMPLITUDES
    vec3 w1 = vec3(1.0,0.0,0.0)*wavefront(r1,2.0*iTime,1.0,2.0,0.1,0.0);
    vec3 w2 = vec3(0.0,1.0,0.0)*wavefront(r2,iTime,0.4,1.0,0.1,0.0);
    vec3 w3 = vec3(0.6,1.0,0.6)*wavefront(r3,0.1*iTime,0.7,1.0,0.1,0.0);
    
    // you can see that w1&w3 have some interference because they both have a red amplitude channel
    vec3 col = w1+w2+w3;
    #else
    // What I want to try is to interpret this color as just a property the wave carries.
    // If there is no color, then this is interpreted as simply constructive/destructive interference
    // by adding color, we can see how much each wave contributed to the constructuve/destructive interference
    
    float w1 = wavefront(r1,2.0*iTime,1.0,2.0,0.1,0.0);
    float w2 = wavefront(r2,iTime,0.4,1.0,0.1,0.0);
    float w3 = wavefront(r3,0.1*iTime,0.7,1.0,0.1,0.0);
    
    vec3 c1 = vec3(1.0,0.0,0.0);
    vec3 c2 = vec3(0.0,1.0,0.0);
    vec3 c3 = vec3(0.0,0.0,1.0);
    
    vec3 col = vec3(1.0);
    col = c1*w1+c2*w2+c3*w3;
    col *= (w1+w2+w3);
    // this sqrt accounts for the fact that we are multiplying by wavefront intensity twice, so after adding the color, we sqrt it to return to the base intensity
    col = sqrt(col);
    
    #endif
   
    
    #endif
   
    #ifdef TRIPLEWAVE
    float r1 = length(uv-vec2(sqrt(3.0)/4.0,1.0/4.0));
    float r2 = length(uv-vec2(-sqrt(3.0)/4.0,1.0/4.0));
    float r3 = length(uv-vec2(0.0,-0.5));
 
    float frequency = 1.0;
    float w1 = wavefront(r1,frequency*iTime,1.0,2.0,0.1,0.0);
    float w2 = wavefront(r2,frequency*iTime,1.0,2.0,0.1,0.0);
    float w3 = wavefront(r3,frequency*iTime,1.0,2.0,0.1,0.0);
   
    vec3 col = vec3(abs(w1+w2+w3));
    #endif
   
    #ifdef STANDINGWAVE
    float r1 = length(uv-vec2(0.5,0.0));
    float r2 = length(uv-vec2(-0.5,0.0));
   
    float w1 = wavefront(r1,iTime,1.0,2.0,0.1,0.0);
    float w2 = wavefront(r2,iTime,1.0,2.0,0.1,0.0);
   
    vec3 col = vec3(abs(w1+w2)); // absolute value shows us the "bubbles" of the harmonic
    #endif
   
    #ifdef HARMONICWAVE
    float r1 = length(uv);
    float wt = 0.0;
   
    float harmonic = 8.0;
    for(float i = 1.0; i < harmonic; i++) {
        wt += wavefront(r1,iTime,1.0,2.0,1.0/harmonic,0.0);
    }
    wt /= harmonic;
    vec3 col = vec3(abs(wt));
    #endif

    // Output to screen
    fragColor = vec4(col,1.0);
}

void main() {
    mainImage(gl_FragColor, gl_FragCoord.xy);
}