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
    10000.0
);
const origin = new THREE.Vector3(0,0,0);
const radius = 240.0;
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
    //uViewMatrix: {value: new THREE.Matrix4}, // World transformation of the camera (should I do projection?)
    //uProjectionMatrix: {value: new THREE.Matrix4}, // Perspecctive Transform
    uProjectionMatrixInverse: { value: new THREE.Matrix4() },
    uCameraWorldMatrix: { value: new THREE.Matrix4() },
    uCameraFOV_DEG: {value: 90.0}, // Field of view of the camera. Expect a default of 90 degrees

    uAccretionDisc: {value: null}, // sampler2D
    uEnvMap: {value: null}, // Debug cubemap in our shader
};

// Grab our uniforms

// uTime will be updated when we call render()
// uResolution will be updated everytime we call resize()
uniforms.uResolution.value.set(canvas.width,canvas.height);
uniforms.uSingularityPosition.value.set(0,0,0);

// exr loader
const exrLoader = new EXRLoader();

// Add star map to world
const starExrMap = await exrLoader.loadAsync(
    new URL(
        './textures/debug/skybox/starmap_2020_4k.exr', 
        import.meta.url)
        .href
);
starExrMap.mapping = THREE.EquirectangularReflectionMapping;

// Get our debugging environmental map
const devExrMap = await exrLoader.loadAsync(
    new URL(
        './textures/debug/skybox/dev.exr', 
        import.meta.url)
        .href
);
devExrMap.mapping = THREE.EquirectangularReflectionMapping;

scene.background = starExrMap;

// Convert from equirectangular to cube texture
const starCubeMap = new THREE.WebGLCubeRenderTarget(starExrMap.height);
starCubeMap.fromEquirectangularTexture(renderer, starExrMap);
uniforms.uEnvMap.value = starCubeMap.texture;

// Convert from equirectangular to cube texture
const devCubeMap = new THREE.WebGLCubeRenderTarget(devExrMap.height);
devCubeMap.fromEquirectangularTexture(renderer, devExrMap);
//uniforms.uEnvMap.value = constructCubeMap.texture;

// Load our accretion disc texture
const accretionDiscTexture = await new THREE.TextureLoader().loadAsync(
    new URL(
        './textures/accretion_disc.png', 
        import.meta.url)
        .href
);
// HACK: The "blurry rings" disappear when we use nearest filtering
accretionDiscTexture.magFilter = THREE.NearestFilter; // sharp, pixelated when enlarged
accretionDiscTexture.minFilter = THREE.NearestFilter; // sharp when reduced
accretionDiscTexture.generateMipmaps = false;

uniforms.uAccretionDisc.value = accretionDiscTexture;

// Load debug texture for the accretion disc
const devTexture = await new THREE.TextureLoader().loadAsync(
    new URL(
        './textures/debug/dev.png', 
        import.meta.url)
        .href
);
devTexture.magFilter = THREE.NearestFilter; // sharp, pixelated when enlarged
devTexture.minFilter = THREE.NearestFilter; // sharp when reduced
devTexture.generateMipmaps = false;

//devTexture.wrapS = THREE.RepeatWrapping;
//devTexture.wrapT = THREE.RepeatWrapping;
devTexture.needsUpdate = true;

//uniforms.uAccretionDisc.value = devTexture;

// Load our shader
const shaderResponse = await fetch(new URL('./fsh_singularity.glsl', import.meta.url));
if (!shaderResponse.ok) {
    throw new Error(`Could not load fsh_singularity.glsl: ${shaderResponse.status} ${shaderResponse.statusText}`);
}
const fshSDFShader = await shaderResponse.text();
const sdfRenderMaterial = new THREE.ShaderMaterial({
    fragmentShader: fshSDFShader,
    uniforms: uniforms,
    transparent: true,
    depthWrite: false,
});

// Create SDFPlane, the geometry that will render our SDF
const sdfplane = new THREE.PlaneGeometry(2,2);
const sdfPlaneMesh = new THREE.Mesh(sdfplane,sdfRenderMaterial);
const planeDistance = 1.0;
sdfPlaneMesh.position.set(0,0,-planeDistance);
camera.add(sdfPlaneMesh); // ignoring for now because I can't see the skybox???*/

function resizeSDFPlane() {
    const halfHeight = planeDistance * Math.tan(THREE.MathUtils.degToRad(camera.fov / 2.0));
    sdfPlaneMesh.scale.set(halfHeight * camera.aspect, halfHeight, 1.0);
}

// Add a grid helper for debugging
const size = 900.0;
const divisions = 25.0;
const gridhelper = new THREE.GridHelper(size, divisions, 0x442211, 0x444444);
gridhelper.renderOrder = 999; // above everything
gridhelper.material.depthTest = false; // Ignore depth tests
gridhelper.material.transparent = true; // Don't write over everything...
scene.add(gridhelper);

// Obligatory resize function
function resize() {
    const width = sceneElement.clientWidth;
    const height = sceneElement.clientHeight;

    renderer.setSize(width,height);
    camera.aspect = width / height;
    camera.updateProjectionMatrix();

    // Clever little resizing system here
    resizeSDFPlane();

    // Might as well update our uniforms here
    uniforms.uResolution.value.set(canvas.width, canvas.height);
    uniforms.uCameraFOV_DEG.value = camera.fov;
}

window.addEventListener('resize',resize);
resize();

// Grab the values of our sliders

// Get HTML elements
const slider_cameraFOV = document.getElementById('camera-fov');
const slider_massSingularity = document.getElementById('singularity-mass');
const fieldset_posSingularity = ['singularity-x', 'singularity-y', 'singularity-z']
    .map((id) => document.getElementById(id));

const button_toggleGridHelper = document.getElementById('toggle-grid');
const button_toggleSkybox = document.getElementById('toggle-skybox');

// Create update functions
function updateCameraFOV() {
    const fCameraFOV = Number(slider_cameraFOV.value);

    camera.fov = fCameraFOV;
    camera.updateProjectionMatrix(); // THREE.js caches the projection matrix, so you gotta call this to update it
    uniforms.uCameraFOV_DEG.value = camera.fov;

    // Also updating the sdf plane
    resizeSDFPlane();

    //console.log("updated camera field of view!");
}

function updateSingularityMass() {
    const fSingularityMass = Number(slider_massSingularity.value);

    uniforms.uSingularityMass_SM.value = fSingularityMass;
}

function updateSingularityPosition() {
    const position = fieldset_posSingularity.map((input) => Number(input.value));
    const v3SingularityPosition = new THREE.Vector3();
    if (fieldset_posSingularity.every((input) => input.value.trim() !== '') && position.every(Number.isFinite)) {
        v3SingularityPosition.set(position[0], position[1], position[2]);
    }

    //console.log("Notice me dammit");

    uniforms.uSingularityPosition.value.copy(v3SingularityPosition);
}

function toggleGridHelper() {
    gridhelper.visible = !gridhelper.visible;
    button_toggleGridHelper.setAttribute('aria-pressed',String(gridhelper.visible));
}

let useStarSkybox = false;
function toggleSkybox() {
    useStarSkybox = !useStarSkybox;
    uniforms.uEnvMap.value = useStarSkybox ? starCubeMap.texture : devCubeMap.texture;
    button_toggleSkybox.setAttribute('aria-pressed',String(useStarSkybox));
}

// Add event listeners
slider_cameraFOV.addEventListener('input', updateCameraFOV);
slider_massSingularity.addEventListener('input', updateSingularityMass);
fieldset_posSingularity.forEach((e) => { e.addEventListener('input', updateSingularityPosition); });

button_toggleGridHelper.addEventListener('click', toggleGridHelper);
button_toggleSkybox.addEventListener('click',toggleSkybox);

// Run it on page load
updateCameraFOV();
updateSingularityMass();
updateSingularityPosition();

// uhhhhhhh just try to render it
function animate(time_ms) {
    //console.log(time); // I wanna see what the hell this is
    controls.update();
    camera.updateMatrixWorld(true);
    camera.updateProjectionMatrix(); // Do I need both functions here?

    // Get our other uniforms
    uniforms.uTime.value = time_ms*0.001; // seconds

    // Get our transformation matrices to pass to the fragment shader
    uniforms.uProjectionMatrixInverse.value.copy(camera.projectionMatrixInverse);
    uniforms.uCameraWorldMatrix.value.copy(camera.matrixWorld);
    //uniforms.uCameraFOV_DEG.value = camera.fov;

    //console.log(camera.matrixWorldInverse);

    //requestAnimationFrame(animate);
    renderer.render(scene, camera);

    // Apply any HTML changes
    let cameraPositionText = document.getElementById("camera-position");
    cameraPositionText.textContent =
    `Camera: (${camera.position.x.toFixed(2)}, ` +
    `${camera.position.y.toFixed(2)}, ` +
    `${camera.position.z.toFixed(2)})`;
}

renderer.setAnimationLoop(animate);