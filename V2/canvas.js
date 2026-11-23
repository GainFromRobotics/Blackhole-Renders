import * as THREE from 'three';
import {OrbitControls} from 'three/addons/controls/OrbitControls.js';
import {EXRLoader} from 'three/addons/loaders/EXRLoader.js';

// Create renderer
const renderer = new THREE.WebGLRenderer({antialias:true});
renderer.outputColorSpace = THREE.SRGBColorSpace;
renderer.toneMapping = THREE.ACESFilmicToneMapping;

// Get the canvas
const canvas = renderer.domElement;
const sceneElement = document.getElementById('scene');
if (!sceneElement) {
    throw new Error('Could not find the #scene element.');
}
sceneElement.appendChild(canvas);

// Create the scene
const scene = new THREE.Scene();

const camera = new THREE.PerspectiveCamera(
    90.0,
    window.innerWidth/window.innerHeight,
    0.1,
    1000.0
);
const origin = new THREE.Vector3(0,0,0);
const radius = 5.0;
camera.position.set(0,0,radius);

const controls = new OrbitControls(
    camera,
    canvas
);
controls.target.copy(origin);
controls.enableDamping = true;

// Add camera to scene
scene.add(camera);
//scene.background = new THREE.Color(0xff0ff);

// Add cubemap background (debugging purposes)
const exrLoader = new EXRLoader();
const exrEnvMap = await exrLoader.loadAsync(
    new URL(
        './textures/debug/skybox/198_hdrmaps_com_free_2K.exr', 
        import.meta.url)
        .href
);
exrEnvMap.mapping = THREE.EquirectangularReflectionMapping;

scene.background = exrEnvMap;

// Here are the uniforms that we will use:
// Blackhole position: Entered manually for x, y, and z
// Blackhole mass in solar masses
// Camera FOV
// Camera transformation: Not useful now, but useful when we integrate blackhole shaders with vertex shaders
// Time: the current time since the beginning of the simulation
// Resolution: Window resolution that the scene is rendered on
const uniforms = {
    uTime: {value: 0.0}, // Current time since the website's been running
    uResolution: {value: new THREE.Vector2}, // Resolution of the canvas

    uSingularityPosition: {value: new THREE.Vector3}, // Position of the blackhole
    uSingularityMass_SM: {value: 10.0}, // Mass of the blackhole in solar masses
    
    //uCameraPosition: {value: new THREE.Vector3}, // Position of the camera
    uCameraMatrixWorld: {value: new THREE.Matrix4}, // World transformation of the camera (should I do projection?)
    uCameraFOV_DEG: {value: 90.0}, // Field of view of the camera. Expect a default of 90 degrees

    uEnvMap: {value: null}, // Debug cubemap in our shader
};

// Grab our uniforms

// uTime will be updated when we call render()
// uResolution will be updated everytime we call resize()
uniforms.uResolution.value.set(canvas.width,canvas.height);

uniforms.uSingularityPosition.value.set(0,0,-10); // Arbitrary position for now

// Load our shader
const shaderResponse = await fetch(new URL('./fsh_singularity.glsl', import.meta.url));
if (!shaderResponse.ok) {
    throw new Error(`Could not load fsh_singularity.glsl: ${shaderResponse.status} ${shaderResponse.statusText}`);
}
const fshSDFShader = await shaderResponse.text();
const sdfRenderMaterial = new THREE.ShaderMaterial({
    fragmentShader: fshSDFShader,
    uniforms: uniforms
});

// Create SDFPlane, the geometry that will render our SDF
const sdfplane = new THREE.PlaneGeometry(2,2);
const sdfPlaneMesh = new THREE.Mesh(sdfplane,sdfRenderMaterial);
const planeDistance = 1.0;
sdfPlaneMesh.position.set(0,0,planeDistance);
//camera.add(sdfPlaneMesh); // ignoring for now because I can't see the skybox???*/

// Obligatory resize function
function resize() {
    const width = sceneElement.clientWidth;
    const height = sceneElement.clientHeight;

    renderer.setSize(width,height);
    camera.aspect = width / height;
    camera.updateProjectionMatrix();

    // Clever little resizing system here
    const halfHeight = planeDistance * Math.tan(THREE.MathUtils.degToRad(camera.fov / 2.0));
    sdfPlaneMesh.scale.set(halfHeight * camera.aspect, halfHeight, 1.0);

    // Might as well update our uniforms here
    uniforms.uResolution.value.set(canvas.width, canvas.height);
    uniforms.uCameraFOV_DEG.value = camera.fov;
}

window.addEventListener('resize',resize);
resize();

// We have sliders on the html file. Add events that update accordingly


/*const cameraFovInput = document.getElementById('camera-fov');
const cameraFovValue = document.getElementById('camera-fov-value');
const singularityMassInput = document.getElementById('singularity-mass');
const singularityMassValue = document.getElementById('singularity-mass-value');
const singularityPositionInputs = ['singularity-x', 'singularity-y', 'singularity-z']
    .map((id) => document.getElementById(id));

if (!(cameraFovInput instanceof HTMLInputElement)
    || !(cameraFovValue instanceof HTMLOutputElement)
    || !(singularityMassInput instanceof HTMLInputElement)
    || !(singularityMassValue instanceof HTMLOutputElement)
    || singularityPositionInputs.some((input) => !(input instanceof HTMLInputElement))) {
    throw new Error('Could not find all black hole controls.');
}

cameraFovInput.addEventListener('input', () => {
    const fov = Number(cameraFovInput.value);
    camera.fov = fov;
    camera.updateProjectionMatrix();
    uniforms.uCameraFOV_DEG.value = fov;
    cameraFovValue.value = `${fov}°`;

    const halfHeight = planeDistance * Math.tan(THREE.MathUtils.degToRad(fov / 2.0));
    sdfPlaneMesh.scale.set(halfHeight * camera.aspect, halfHeight, 1.0);
});

singularityMassInput.addEventListener('input', () => {
    const mass = Number(singularityMassInput.value);
    uniforms.uSingularityMass_SM.value = mass;
    singularityMassValue.value = `${mass} solar masses`;
});

function updateSingularityPosition() {
    const position = singularityPositionInputs.map((input) => Number(input.value));
    if (singularityPositionInputs.some((input) => input.value.trim() === '')
        || position.some((coordinate) => !Number.isFinite(coordinate))) {
        return;
    }
    uniforms.uSingularityPosition.value.set(position[0], position[1], position[2]);
}

singularityPositionInputs.forEach((input) => {
    input.addEventListener('input', updateSingularityPosition);
});*/

// uhhhhhhh just try to render it
function animate(time) {
    //console.log(time); // I wanna see what the hell this is
    controls.update();

    // Get our other uniforms
    //uniforms.uCameraMatrixWorld.value.set(camera.matrixWorld);
    //uniforms.uCameraFOV_DEG.value = camera.fov;

    //requestAnimationFrame(animate);
    renderer.render(scene, camera);
}

renderer.setAnimationLoop(animate);