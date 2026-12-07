#include <common>

#define DEBUG_MODE

#define C_KMpS 299792.458 // Speed of light (kilometers per second)
#define G_KM3pM0S2 132712878914.24 // Gravitational Constant (Cubic Km per Solarmass * second^2)

#define KGpM0 1.988416e30 // Kilograms per Solarmass

#define RAYMARCH_MAX_STEPS 50
#define RAYMARCH_EPSILON 10.0 // Allowed to be very big at these scales

#define SIMULATION_MAX_STEPS 200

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
    vec3 vel; // Contains direction and speed
};

/**
This simulation function needs significant improvements.
Specifically, I want to be able to "Skip ahead" the simulation if the vector field remains pretty similar for a while
*/

// r: the inputted ray
// s_pos_KM: the position of the singularity in Kilometers
// s_mass_SM: the mass of the singularity in Solar Masses
// dt: the time step of the simulation
// t_S: The total time to simulate in seconds
// d_KM: The total distance covered by the ray in Kilometers
// debug: Debugging vector
// Output: The final ray (position and velocity)
Ray simulateRay(Ray r, vec3 s_pos_KM, float s_mass_SM, int steps, float t_S, out float d_KM, out vec4 debugger) {
   
   vec3 rdir = normalize(r.vel);

    // Start with the ray
    // This ray will be the one we step with
    Ray rf;
    rf.pos = r.pos; // KM
    rf.vel = rdir*C_KMpS; // KM per second

    // Keep track of the total distance covered
    // FIXME: THIS IS NOT ACCURATE!
    d_KM = 0.0;

    // Create an acceleration lower bound - We don't start computing gravity until out acceleration exceeds a threshold
    float lower_bound_accel_mag = 3.0; // lower bound accel in KM/s^2 is 10^(-lba_mag)
    // fancy math.
    // a = GM/r^2
    // r^2 = GM/a
    // r^2 = GM/10^(-lba_mag)
    // r^2 = GM*10^(lba_mag)
    // r = sqrt(GM*10^(lba_mag))
    float lower_bound_radius_KM = sqrt(G_KM3pM0S2 * s_mass_SM * pow(10.0,lower_bound_accel_mag));

    int HIT = 0;

    // Raymarch to our sphere of influence
    for(int i = 0; i < RAYMARCH_MAX_STEPS; i++) {
        vec3 p = s_pos_KM - rf.pos;
        float dist_to_lbr_KM = length(p) - lower_bound_radius_KM;
        
        //debugger.x = float(i);

        // If beneath a certain threshold, we are close enough to begin simulating the ray due to gravity
        if (dist_to_lbr_KM < RAYMARCH_EPSILON) {
            HIT = 1;
            break;
        }

        // Suppose the following:
        // 1: Our ray is moving in the opposite direction of the blackhole
        // 2: We are outside our lower bound radius
        // Our ray will never experience an acceleration large enough to influence its direction
        // So we will skip it
        vec3 grav_dir = normalize(p);
        float dir_dot = dot(rdir,grav_dir);
        if (dir_dot < 0.0) {
            return rf;
        }

        // Step towards the sphere
        rf.pos += rdir*dist_to_lbr_KM;
        d_KM += dist_to_lbr_KM;
    }

    //debugger.y = float(HIT);

    // If we're in the lower bound radius, HIT = 1
    // Else, we've approached a unique scenario where our ray did not fly past the lbr but still didn't approach it
    // I imagine this scenario occurs when rays graze our lbr
    if (HIT == 0) {
        // For now, we'll ignore this situation
        return rf;
    }
    
    // If we hit our LBR, then we are experiencing acceleration above our threshold
    // So we should start simulating the effects of gravity due to our singularity
    if (HIT == 1) {
        // Simulate the trajectory of our ray due to gravity now
        float dt = t_S/float(steps);

        for(int i = 0; i < steps; i++) {
            
            debugger.x = float(i);

            // compute our acceleeration due to gravity
            vec3 p = s_pos_KM - rf.pos;
            float dist_KM = max(0.0001,length(p)); // Prevent division by 0

            // There is a chance that our ray slingshot outside our lower bound radius
            // If so, then we will stop performing computations on this ray
            if (dist_KM > lower_bound_radius_KM+2.0*RAYMARCH_EPSILON) {
                debugger.z = 1.0;
                return rf;
            }

            // If our escape velocity is larger than the speed of light, we are past the event horizon
            // Stop performing computations and return a ray with velocity (0,0,0) at the position of our singularity
            float ve_KMpS = sqrt(2.0*G_KM3pM0S2*s_mass_SM / dist_KM);
            if (ve_KMpS > C_KMpS) {
                debugger.y = 1.0;
                Ray ret;
                ret.pos = s_pos_KM;
                ret.vel = vec3(0.0,0.0,0.0);
                return ret;
            }

            // Compute the acceleration due to gravity
            vec3 accel_KMpS2 = G_KM3pM0S2 * s_mass_SM * p / (dist_KM*dist_KM*dist_KM);

            // Shitty Forward Euler Integration for now
            rf.vel += accel_KMpS2*dt;
            vec3 dr = rf.vel*dt;
            rf.pos += dr;

            d_KM += length(dr);
        }
        
        return rf;
    }

    // Anything else is undefined behavior. I'll deal with it later
    return rf;    
}

float bias(float x) {
    return -(1.0 / (x+1.0))+1.0;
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
    vec3 world_point = uCameraWorldMatrix[3].xyz; // This line is a clear example as to why no one should immediately trust an AIs output
    vec3 world_dir = normalize(uCameraWorldMatrix * vec4(view_dir,0.0)).xyz;

    // BEGIN THE RAYMARCH
    float sim_duration_S = 0.004;

    float ray_distance_KM = 0.0;
    Ray r0;
    r0.pos = world_point; // Kilometers
    r0.vel = normalize(world_dir); // Unit vector

    vec4 debugger = vec4(0.0);

    Ray rf = simulateRay(
        r0,
        uSingularityPosition, // KM
        uSingularityMass_SM, // solar masses
        SIMULATION_MAX_STEPS, 
        sim_duration_S, // seconds
        ray_distance_KM, // KM
        debugger
    );

    if (rf.vel == vec3(0.0,0.0,0.0)) {
        gl_FragColor = vec4(0.0,0.0,0.0,1.0);
    } else {
        gl_FragColor = vec4(texture(uEnvMap, normalize(rf.vel)).rgb,1.0);
    }


#ifdef DEBUG_MODE
    gl_FragColor = vec4(
        bias(debugger.x), // Number of steps before approaching the event horizon
        debugger.y*1.0, // Unused
        debugger.z*1.0, // Did our ray slingshot?
        1.0
    );
#endif

    //gl_FragColor = vec4(normalize(rf.vel),1.0);
}