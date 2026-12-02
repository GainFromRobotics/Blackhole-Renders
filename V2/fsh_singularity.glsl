#include <common>

uniform float uTime;
uniform vec2 uResolution;

uniform vec3 uSingularityPosition;
uniform float uSingularityMass_SM;

uniform mat4 uCameraWorldMatrix;
uniform mat4 uProjectionMatrixInverse; // I don't think I need you...
uniform float uCameraFOV_DEG;

uniform samplerCube uEnvMap;

vec3 gammaCorrect(vec3 rgb, float gamma) {
    return pow(max(rgb, vec3(0.0)), vec3(1.0 / gamma));
}

struct Ray {
    vec3 pos;
    vec3 vel; // norm of vel is direction. Length of vel is speed
};

// r: the inputted ray
// b_pos: the position of the blachole
// b_mass_SM: the mass of the blackhole in solar masses
// dt: the time step of the simulation
// t: The total time to simulate
// d: The total distance covered by the ray
// Output: The final ray (position and velocity)
Ray simulateRay(Ray r, vec3 b_pos, float b_mass_SM, float dt, float t, out float d) {
    Ray ret;
    ret.pos = vec3(0.0,0.0,0.0);
    ret.vel = vec3(1.0,0.0,0.0);
    return ret; // doesn't do anything yet
}

void main() {
    // Set up the camera
    vec2 uv = gl_FragCoord.xy / uResolution;
    // WebGL NDC depth is [-1,1]
    vec2 ndc = (2.0*uv - 1.0);
    
    // Coordinates relative to view
    vec4 view_point = uProjectionMatrixInverse * vec4(ndc,-1.0,1.0);
    vec3 view_dir = normalize(view_point.xyz / view_point.w);

    // Coordinates relative to world
    vec3 world_dir = normalize(uCameraWorldMatrix * vec4(view_dir,0.0)).xyz;

    gl_FragColor = vec4(texture(uEnvMap, world_dir).rgb,0.5);
}