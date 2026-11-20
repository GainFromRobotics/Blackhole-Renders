import * as THREE from "three";
import { OrbitControls } from "three/addons/controls/OrbitControls.js";

const scene = new THREE.Scene();
const camera = new THREE.PerspectiveCamera(75, window.innerWidth / window.innerHeight, 0.1, 1000);
const renderer = new THREE.WebGLRenderer({ antialias: true });

renderer.setSize(window.innerWidth, window.innerHeight);
renderer.setClearColor(0x090909); // Just testing stuff out
document.body.appendChild(renderer.domElement);

// Orbital Controls
camera.position.z = 5; // arbitrary distance away. Maybe we can adjust it such that the scroll wheel changes the position

const controls = new OrbitControls(camera, renderer.domElement);
controls.enableDamping = true;
controls.dampingFactor = 0.25;

function resize() {
    camera.aspect = window.innerWidth / window.innerHeight;
    camera.updateProjectionMatrix();
    renderer.setSize(window.innerWidth, window.innerHeight);
    renderer.render(scene, camera);
}

function adjustFOV(newFOV) {
    camera.fov = newFOV;
    camera.updateProjectionMatrix();
    renderer.render(scene, camera);
}

window.addEventListener("resize", resize);

function animate() {
    requestAnimationFrame(animate);
    controls.update();
    renderer.render(scene, camera);
}
animate();

// Load SDF shaders. This will be the main proponent of our set up

let SDFfsh = null;
let SDFvsh = null;

async function loadshaders() {
    SDFvsh = await (await fetch('sdf.vsh')).text();
    console.log(SDFvsh);
    SDFfsh = await (await fetch('sdf.fsh')).text();
    console.log(SDFfsh);
}
await loadshaders();

const environmentMap = await new THREE.CubeTextureLoader()
    .setPath("assets/starcubemap/skybox")
    .loadAsync(["front.png", "back.png", "top.png", "bottom.png", "left.png", "right.png"]);

const sdfrendermaterial = new THREE.ShaderMaterial( {
    uniforms: {
        uTime: {value: 1.0},
        uResolution: {value: new THREE.Vector2()},
        uCameraOri: {value: new THREE.Vector3()},
        uCameraDir: {value: new THREE.Vector3()},
        uCameraFOV: {value: 75.0},
        uEnvMap: {value: environmentMap}
    },
    vertexShader: SDFvsh,
    fragmentShader: SDFfsh
});
