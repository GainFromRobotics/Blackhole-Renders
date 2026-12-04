#include <common>

#define C_MpS 299792458.0
#define SM_KG 1.988416e30
#define G_MMMpKGSS 6.67430e-11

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

/**
This simulation function needs significant improvements.
Specifically, I want to be able to "Skip ahead" the simulation if the vector field remains pretty similar for a while
*/

// r: the inputted ray
// b_pos: the position of the blachole
// b_mass_SM: the mass of the blackhole in solar masses
// dt: the time step of the simulation
// t: The total time to simulate
// d: The total distance covered by the ray
// Output: The final ray (position and velocity)
Ray simulateRay(Ray r, vec3 s_pos_M, float s_mass_SM, int steps, float t, out float d) {
   
    // Start with the ray
    Ray rf;
    rf.pos = r.pos;
    rf.vel = normalize(r.vel)*C_MpS;

    d = 0.0; // Resetting so we don't get any weird depth mapping

    float dt = t/float(steps);
    for(int i = 0; i < steps; i++) {
        // compute our acceleeration due to gravity
        vec3 p = s_pos_M - rf.pos;
        float dist = max(0.01,length(p));

        vec3 accel = G_MMMpKGSS * SM_KG * s_mass_SM * p / (dist*dist*dist);

        // Shitty Forward Euler Integration for now
        rf.vel += accel*dt;
        vec3 dr = rf.vel*dt;
        rf.pos += dr;

        d += length(dr);
    }

    return rf;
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
    vec3 world_point = (uCameraWorldMatrix * view_point).xyz; // Transform to world coordinates
    vec3 world_dir = normalize(uCameraWorldMatrix * vec4(view_dir,0.0)).xyz;

    // BEGIN THE RAYMARCH
    int sim_steps = 800;
    float sim_duration_S = 0.001;

    float ray_distance_M = 0.0;
    Ray r0;
    r0.pos = world_point; // meters
    r0.vel = normalize(world_dir); // meters per second

    Ray rf = simulateRay(
        r0,
        uSingularityPosition,
        uSingularityMass_SM,
        sim_steps,
        sim_duration_S,
        ray_distance_M
    );

    //gl_FragColor = vec4(normalize(rf.vel),1.0);
    gl_FragColor = vec4(texture(uEnvMap, normalize(rf.vel)).rgb,1.0);
    //gl_FragColor = vec4(normalize(r0.vel),1.0);
}