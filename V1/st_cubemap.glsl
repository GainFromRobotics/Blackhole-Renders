#include <common>

#define MAX_ITER 200
#define MAX_DIST 500.0
#define STEP_SIZE 0.01
#define FOV 90.0
//#define EPSILON 0.0001

#define X_AXIS vec3(1.0,0.0,0.0)
#define Y_AXIS vec3(0.0,1.0,0.0)
#define Z_AXIS vec3(0.0,0.0,1.0)

#define I_MAT3 mat3(1.0,0.0,0.0, 0.0,1.0,0.0, 0.0,0.0,1.0)
#define I_MAT4 mat4(1.0,0.0,0.0,0.0, 0.0,1.0,0.0,0.0, 0.0,0.0,1.0,0.0, 0.0,0.0,0.0,1.0)

uniform vec3 iResolution;
uniform float iTime;
uniform vec4 iMouse;
uniform samplerCube uCubemap;

vec3 gammaCorrect(vec3 rgb, float gamma) {
    return pow(max(rgb, vec3(0.0)), vec3(1.0 / gamma));
}

// axis is a unit vector, angle is in radians
mat3 AxisAngleTransform(vec3 axis, float angle) {
    mat3 K = mat3(
    0.0,-axis.z,axis.y,
    axis.z,0.0,-axis.x,
    -axis.y,axis.x,0.0);
    
    mat3 I = mat3(
    1.0,0.0,0.0,
    0.0,1.0,0.0,
    0.0,0.0,1.0);
    
    mat3 R = I + sin(angle)*K + (1.0-cos(angle))*K*K;
    
    return R;
}

struct Ray {
    vec3 pos;
    vec3 vel; // norm of vel is direction. Length of vel is speed
};

// Simulate the ray changing direction due to gravity
Ray simulateRay(Ray ray, vec3 b_pos, float b_mass, float dt, out int HIT_ID) {
    float G = 6.67430e-11;
    float c = 299792458.0;
    float eps = 1e-9;

    vec3 r_pos = ray.pos;
    vec3 r_vel = ray.vel*c; // we moving at the speed of light babyyyy

    float r_s = 2.0*G*b_mass / (c*c);

    for(int i = 0; i < MAX_ITER; i++) {
        vec3 d = b_pos - r_pos;
        float dd = length(d);

        if (dd <= r_s) {
            HIT_ID = -1;
            break;
        }

        vec3 a = G * b_mass * d / (dd*dd*dd);

        r_vel += a*dt;
        r_pos += r_vel*dt;
    }

    Ray ret;
    ret.pos = r_pos;
    ret.vel = r_vel;

    return ret;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {

    vec2 uv = fragCoord/iResolution.xy;
    uv = (2.0*uv - 1.0)/2.0;
    float aspect = iResolution.x/iResolution.y;
    uv.x *= aspect;

    // Prepare mouse controls
    vec2 mouse = vec2(iMouse.y,-iMouse.x)/iResolution.xy;
    vec2 mouseSensitivity = -vec2(5.4,4.4);
    vec2 mouseOffset = vec2(0.3,0.0);
    vec2 mouseFinal = mouseSensitivity*(mouse-mouseOffset);

    vec3 ray = vec3(uv,1.0);
    ray *= tan(radians(FOV*0.5));
    ray = normalize(ray);

    // rotate camera
    mat3 rotateSO3 = AxisAngleTransform(X_AXIS,mouseFinal.x) * AxisAngleTransform(Y_AXIS,mouseFinal.y);
    ray *= rotateSO3;

    // Prep blackhole. We step bit by bit and change the direction of the light ray due to gravity
    vec3 BHpos = vec3(1.0,0.0,0.0);
    float BHmass = 8.0e25;

    vec3 ori = vec3(0.0,0.0,0.0); // just a guess
    Ray R0;
    R0.vel = ray;
    R0.pos = ori;
    int hid;
    Ray R = simulateRay(R0,BHpos,BHmass,1.0e-10,hid);

    vec3 cubemap = texture(uCubemap,R.vel).rgb;

    //fragColor = vec4(ray,1.0);
    fragColor = vec4(gammaCorrect(cubemap, 2.2), 1.0);

    if(hid == -1) {
        fragColor = vec4(0.0,0.0,0.0,1.0);
    }
}

void main() {
    mainImage(gl_FragColor, gl_FragCoord.xy);
}