#include <common>

#define DEBUG_MODE

#define C_KMpS 299792.458 // Speed of light (kilometers per second)
#define G_KM3pM0S2 132712878914.24 // Gravitational Constant (Cubic Km per Solarmass * second^2)

#define KGpM0 1.988416e30 // Kilograms per Solarmass

#define SIMULATION_MAX_STEPS 800

#define RAYMARCH_MAX_STEPS 50
#define RAYMARCH_EPSILON 0.5 // Allowed to be very big at these scales

#define DISCINTERSECT_EP 2.0

uniform float uTime;
uniform vec2 uResolution;

uniform vec3 uSingularityPosition;
uniform float uSingularityMass_SM;

uniform mat4 uCameraWorldMatrix;
uniform mat4 uProjectionMatrixInverse; // I don't think I need you...
uniform float uCameraFOV_DEG;

uniform sampler2D uAccretionDisc;
uniform samplerCube uEnvMap;

vec3 gammaCorrect(vec3 rgb, float gamma) {
    return pow(max(rgb, vec3(0.0)), vec3(1.0 / gamma));
}

struct Ray {
    vec3 pos;
    vec3 vel; // Contains direction and speed
};

// https://iquilezles.org/articles/distfunctions/
float sdCappedCylinder( vec3 p, float r, float h )
{
  vec2 d = abs(vec2(length(p.xz),p.y)) - vec2(r,h);
  return min(max(d.x,d.y),0.0) + length(max(d,0.0));
}

// If t is negative, then our intersection is behind the ray
bool intersectRayDisk(
    vec3 rayOrigin,
    vec3 rayDirection,
    vec3 center,
    vec3 normal,
    float radius,
    out float t,
    out vec3 hitPoint
) {
    t = 0.0;
    hitPoint = vec3(0.0);

    float denom = dot(normal, rayDirection);
    if (abs(denom) < 1e-6) {
        return false; // Ray is parallel to the plane.
    }

    t = dot(center - rayOrigin, normal) / denom;

    hitPoint = rayOrigin + t * rayDirection;

    vec3 offset = hitPoint - center;
    float distanceSquared = dot(offset, offset);
    return distanceSquared <= radius * radius;
}

// Used when we get closer
// https://iquilezles.org/articles/distfunctions/
float sdRoundedCylinder( vec3 p, float ra, float rb, float h )
{
  vec2 d = vec2( length(p.xz)-ra+rb, abs(p.y) - h + rb );
  return min(max(d.x,d.y),0.0) + length(max(d,0.0)) - rb;
}

/**
This simulation function needs significant improvements.
Specifically, I want to be able to "Skip ahead" the simulation if the vector field remains pretty similar for a while
*/

// r: the inputted ray
// s_pos_KM: the position of the singularity in Kilometers
// s_mass_M0: the mass of the singularity in Solar Masses
// dt: the time step of the simulation
// tf: The total time to simulate in seconds
// d_KM: The total distance covered by the ray in Kilometers
// debug: Debugging vector
// Output: The final ray (position and velocity)
Ray simulateRay(
    Ray r, 
    vec3 s_pos_KM, 
    float s_mass_M0, 
    int steps, 
    float tf, 
    out float d_KM, 
    out vec4 disc_texture
    //out vec4 debugger
) {
   
   vec3 rdir = normalize(r.vel);

    // Start with the ray
    // This ray will be the one we step with
    Ray ri;
    ri.pos = r.pos; // KM
    ri.vel = rdir*C_KMpS; // KM per second
    float ti = 0.0; // current time since simulation begun

    // Keep track of the total distance covered
    // FIXME: THIS IS NOT ACCURATE!
    d_KM = 0.0;

    // Create an acceleration lower bound - We don't start computing gravity until out acceleration exceeds a threshold
    float lower_bound_accel_mag = 2.0; // lower bound accel in KM/s^2 is 10^(-lba_mag)
    // fancy math.
    // a = GM/r^2
    // r^2 = GM/a
    // r^2 = GM/10^(-lba_mag)
    // r^2 = GM*10^(lba_mag)
    // r = sqrt(GM*10^(lba_mag))
    float lower_bound_radius_KM = sqrt(G_KM3pM0S2 * s_mass_M0 * pow(10.0,lower_bound_accel_mag));

    int HIT = 0;

    // Raymarch to our sphere of influence
    for(int i = 0; i < RAYMARCH_MAX_STEPS; i++) {
        vec3 p = s_pos_KM - ri.pos;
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
            return ri;
        }

        // Step towards the sphere
        ri.pos += rdir*dist_to_lbr_KM;
        d_KM += dist_to_lbr_KM;
    }

    //debugger.y = float(HIT);

    // If we're in the lower bound radius, HIT = 1
    // Else, we've approached a unique scenario where our ray did not fly past the lbr but still didn't approach it
    // I imagine this scenario occurs when rays graze our lbr
    if (HIT == 0) {
        // For now, we'll ignore this situation
        return ri;
    }
    
    // If we hit our LBR, then we are experiencing acceleration above our threshold
    // So we should start simulating the effects of gravity due to our singularity
    if (HIT == 1) {

        // schwartzchild radius
        float r_sc_KM = 2.0*G_KM3pM0S2*s_mass_M0 / (C_KMpS*C_KMpS);
        // Distance from the event horizon
        float r_eh_KM = distance(ri.pos,s_pos_KM) - r_sc_KM;

        // For this version of the simulator, we have a png of an accretion disc we will render
        // (Eventually we will improve upon the simulation)
        // We have two position samples, one before and one after integration
        // If these two points are on opposite sides of the disc, then we can render the disc there
        // Our disc has transparency, so this does not mean we're going to stop rendering

        float disc_radius_KM = 4.25*r_sc_KM;

        bool disc_hit_i = false;
        vec3 disc_hp_KM_i = vec3(0.0); // hit point
        float disc_t_KM_i = 0.0; // distance to hit point

        bool disc_hit_ipp = false;
        vec3 disc_hp_KM_ipp = vec3(0.0);
        float disc_t_KM_ipp = 0.0;

        // Save the texture
        //vec4 disc_texture;

        // First intersection
        disc_hit_i = intersectRayDisk(
            ri.pos, normalize(ri.vel),
            s_pos_KM, vec3(0.0,1.0,0.0), disc_radius_KM,
            disc_t_KM_i, disc_hp_KM_i
        );

        // Our time step
        float dt = tf/(float(steps));
        float h = dt;
        
        for(float i = 0.0; i < float(steps); i++) {

            if(ti > tf) {
                // Max simulation time hit!
                break;
            }
            
            //debugger.y = float(i);

            // compute our acceleration due to gravity
            vec3 d_i = normalize(s_pos_KM - ri.pos);
            float r_i_KM = distance(s_pos_KM,ri.pos);

            // There is a chance that our ray slingshot outside our lower bound radius
            // If so, then we will stop performing computations on this ray
            if (r_i_KM >= lower_bound_radius_KM+RAYMARCH_EPSILON) {
                //debugger.z = 1.0;
                return ri;
            }

            // If we're past the event horizon, stop the simulation
            if (r_i_KM <= r_sc_KM) {
                Ray ret;
                ret.pos = s_pos_KM;
                ret.vel = vec3(0.0,0.0,0.0);
                return ret;
            }

            // DISC CRITERIA:
            // Do both rays hit intersect the disc?
            // Do points appear on opposite sides of the disc?
            // WHEN CRITERIA ARE MET:
            // Sample at pos + dir*ti
            /*if(disc_imm_hit && disc_i_hit) {
                if(disc_i_t_KM*disc_imm_t_KM <= 0.0) { // pos * neg = neg
                    // lerp the sample point
                    //vec3 hp_KM = (disc_i_hp_KM+disc_imm_hp_KM)/2.0;
                    vec3 hp_KM = disc_imm_hp_KM;
                    // sample point
                    vec3 pt = 0.5*(hp_KM-s_pos_KM)/disc_radius_KM + vec3(0.5);
                    vec4 disc_sample = texture(uAccretionDisc,pt.xz);
                    debugger = disc_sample;
                    //debugger.xyz = normalize(disc_imm_hp_KM);
                }
            }*/

            // Velocity Verlet integration (or Leapfrog Integration)
            // Uses 'kick-drift-kick' form so we can use variable time steps
            // https://en.wikipedia.org/wiki/Leapfrog_integration
            vec3 a_i_KMpS2 = G_KM3pM0S2 * s_mass_M0 * d_i / (r_i_KM*r_i_KM);
            vec3 v_ihalf_KMpS = ri.vel + 0.5*a_i_KMpS2*h;

            vec3 p_ipp_KM = ri.pos + v_ihalf_KMpS*h;

            vec3 d_ipp = normalize(s_pos_KM - p_ipp_KM);
            float r_ipp_KM = distance(s_pos_KM,p_ipp_KM);
            vec3 a_ipp_KMpS2 = G_KM3pM0S2 * s_mass_M0 * d_ipp / (r_ipp_KM*r_ipp_KM);

            vec3 v_ipp_KMpS = v_ihalf_KMpS + 0.5*a_ipp_KMpS2*h;

            // Check to see if we've stepped through the disc
            disc_hit_ipp = intersectRayDisk(
                p_ipp_KM, normalize(v_ipp_KMpS), // ray
                s_pos_KM, vec3(0.0,1.0,0.0), disc_radius_KM, // disc properties
                disc_t_KM_ipp, disc_hp_KM_ipp // out data
            );

            // Disc Intersection test:
            // Did we hit the disc twice in a row?
            // Did this ray intersect the disc?
            if(disc_hit_i && disc_hit_ipp) {
                if(disc_t_KM_i * disc_t_KM_ipp <= 0.0) {
                    //vec3 p_lerp_KM = 0.5*(ri.pos + p_ipp_KM);
                    vec3 p_lerp_KM = 0.5*(disc_hp_KM_ipp+disc_hp_KM_i);
                    // sample point
                    vec3 p_sample = 0.5*(p_lerp_KM-s_pos_KM)/disc_radius_KM + vec3(0.5);
                    //vec3 pt = hp_KM;
                    vec4 disc_sample = texture(uAccretionDisc,p_sample.xz);
                    disc_texture = disc_sample;

                    if(disc_texture.a >= 0.97) {
                        return ri;
                    }
                    // FOR NOW: just stop here
                    //return ri;
                    //debugger = disc_sample;
                    //debugger = vec4(p_sample,1.0);
                }
            }

            // Step forward
            ri.pos = p_ipp_KM;
            ri.vel = v_ipp_KMpS;
            ti += h;

            disc_hit_i = disc_hit_ipp;
            disc_hp_KM_i = disc_hp_KM_ipp;
            disc_t_KM_i = disc_t_KM_ipp;
        }
        
        return ri;
    }

    // Anything else is undefined behavior. I'll deal with it later
    return ri;    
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
    float sim_duration_S = 0.05; // simulation time
    float ray_distance_KM = 0.0; // accumulated distance (unused)

    Ray r0; // ray
    r0.pos = world_point; // Kilometers
    r0.vel = normalize(world_dir); // Unit vector

    vec4 disc_texture = vec4(0.0,0.0,0.0,0.0); // Disc from raymarch

    vec4 debugger = vec4(0.0);

    Ray rf = simulateRay(
        r0,
        uSingularityPosition, // KM
        uSingularityMass_SM, // solar masses
        SIMULATION_MAX_STEPS, 
        sim_duration_S, // seconds
        ray_distance_KM, // KM
        disc_texture // Disc texture taken from raymarch
        //debugger
    );
    
    

    if (rf.vel == vec3(0.0,0.0,0.0)) {
        gl_FragColor = vec4(0.0,0.0,0.0,1.0);
    } else {
        vec3 envMap = gammaCorrect(texture(uEnvMap,normalize(rf.vel)).rgb,2.2);
        vec3 final = mix(envMap.rgb,disc_texture.rgb,disc_texture.a);
        gl_FragColor = vec4(final,1.0);
        //gl_FragColor = vec4(gammaCorrect(texture(uEnvMap, normalize(rf.vel)).rgb,2.2),1.0);
        //gl_FragColor = vec4(disc_texture.a,0.0,0.0,1.0);
    }


#ifdef DEBUG_MODE
    //gl_FragColor = vec4(debugger.xyz,1.0);
    //gl_FragColor = disc_texture;

    //gl_FragColor = vec4(texture(uAccretionDisc,(r0.vel+vec3(0.5)).xz).rgb,1.0);
    //gl_FragColor = vec4(texture(uAccretionDisc,uv).rgb,1.0);

    /*gl_FragColor = vec4(
        rf.pos,
        1.0
    );*/
#endif

    //gl_FragColor = vec4(normalize(rf.vel),1.0);
}