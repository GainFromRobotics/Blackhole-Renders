import * as THREE from 'three';
import {OrbitControls} from 'three/addons/controls/OrbitControls.js';

// Create renderer
const renderer = new THREE.WebGLRenderer({antialias:true});
renderer.autoClearColor = false;

// Get the canvas
const canvas = renderer.domElement;
// Attach renderer to canvas
renderer.setSize(window.innerWidth,window.innerHeight);
document.body.appendChild(renderer.domElement);

// Create the scene
const scene = new THREE.Scene();

/*const camera = new THREE.OrthographicCamera(
    -1, // left
    +1, // right
    +1, // top
    -1, // bottom
    -1, // near
    +1 // far
);*/

const camera = new THREE.PerspectiveCamera(
    90.0,
    window.innerWidth/window.innerHeight,
    0.1,
    1000.0
);
const origin = new THREE.Vector3(0,0,0);
const radius = 8.0;
camera.position.set(0,0,radius);

const controls = new OrbitControls(
    camera,
    canvas
);
controls.target.set(origin);
controls.enableDamping = true;

// Add camera to scene
scene.add(camera);

// Create the plane that will render our fragment shader
const sdfplane = new THREE.PlaneGeometry(2,2);

// Here are the uniforms that we will use:
// Blackhole position: Changeable via 3 sliders for x y and z
// Blackhole mass
// Camera FOV
// Camera transformation: Not useful now, but useful when we integrate blackhole shaders with vertex shaders
// Time: the current time since the beginning of the simulation
// Resolution: Window resolution that the scene is rendered on
const uniforms = {
    uTime: {value: 0.0}, // Current time since the website's been running
    uResolution: {value: new THREE.Vector2}, // Resolution of the canvas

    uSingularityPosition: {value: new THREE.Vector3}, // Position of the blackhole
    uSingulatityMassKG: {value: 0.0}, // Mass of the blackhole, kilograms (eventually maybe we change this to solar masses)
    
    uCameraPosition: {value: new THREE.Vector3}, // Position of the camera
    uCameraFOV: {value: 90.0}, // Field of view of the camera. Expect a default of 90 degrees

    uEnvMap: {value: null}, // Debug cubemap in our shader
}

// Grab our uniforms

// uTime will be updated when we call render()
// uResolution will be updated everytime we call resize()
uResolution.value.set(canvas.innerWidth,canvas.innerHeight);

uSingularityPosition.value.set(0,0,-10); // Arbitrary position for now
uSingulatityMassKG.value = 1e9; // biiiiiig number bc we doing KG

// Load our shader
const sdfRenderMaterial = new THREE.ShaderMaterial({
    fragmentShader: null,
    uniforms: uniforms
});

// Attach sdfplane to camera
const sdfPlaneMesh = new THREE.Mesh(sdfplane,sdfRenderMaterial);
const planeDistance = 1.0;
camera.add(sdfPlaneMesh);
sdfPlaneMesh.position.set(0,0,-planeDistance);

// Obligatory resize function
function resize() {
    const width = window.innerWidth;
    const height = window.innerHeight;

    renderer.setSize(width,height);
    camera.aspect = width / height;
    camera.updateProjectionMatrix();

    // Clever little resizing system here
    const halfHeight = planeDistance * Math.tan(THREE.MathUtils.degToRad(camera.fov / 2));
    sdfPlaneMesh.scale.set(halfHeight * camera.aspect, halfHeight, 1);

    // Might as well update our uniforms here
    uniforms.uResolution.value.set(width, height);
    uniforms.uCameraFOV.value = camera.fov;
}

window.addEventListener('resize',resize);
resize();

// uhhhhhhh just try to render it
function animate(time) {
    console.log(time); // I wanna see what the hell this is 
    resize();

    renderer.render(scene, camera);
}

renderer.setAnimationLoop(animate);