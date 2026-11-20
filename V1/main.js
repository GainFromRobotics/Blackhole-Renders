import * as THREE from 'three';

async function loadglsl() {
    let ret = await ( await fetch('st_cubemap.glsl')).text();
    return ret;
}

async function main() {
    const renderer = new THREE.WebGLRenderer({antialias: true});
    renderer.autoClearColor = false;
    const canvas = renderer.domElement;

    const camera = new THREE.OrthographicCamera(
        -1, // left
        +1, // right
        +1, // top
        -1, // bottom
        -1, // near
        +1 // far
    );

    // Attach renderer to document
    renderer.setSize(window.innerWidth, window.innerHeight);
    renderer.setClearColor(0x090909); // Just testing stuff out
    document.body.appendChild(renderer.domElement);

    const scene = new THREE.Scene();
    const plane = new THREE.PlaneGeometry(2,2);

    // Load any necessary textures here for now (not worrying about dynamic texturing rn)
    const format = ".jpg";
    const environmentMap = await new THREE.CubeTextureLoader()
        .setPath("assets/yokohamacubemap/Yokohama3/")
        .loadAsync(["posx"+format, "negx"+format, "posy"+format, "negy"+format, "posz"+format, "negz"+format]);

    // Implement the shadertoy fragment shader
    const fsh = await loadglsl();
    const uniforms = {
        iTime: {value: 0},
        iResolution: {value: new THREE.Vector3()},
        iMouse: {value: new THREE.Vector4()},
        uCubemap: {value: environmentMap}
    };

    const material = new THREE.ShaderMaterial({
        fragmentShader: fsh,
        uniforms: uniforms
    });
    scene.add(new THREE.Mesh(plane,material));

    // Add resize functionality
    function resize() {
        renderer.setSize(window.innerWidth, window.innerHeight);
        renderer.render(scene, camera);
    }
    window.addEventListener("resize", resize);

    // Update the shader mouse position while a pointer is held and moved.
    let activePointerId = null;
    function updateMousePosition(event) {
        const rect = canvas.getBoundingClientRect();
        const x = (event.clientX - rect.left) * canvas.width/rect.width;
        const y = (rect.bottom - event.clientY) * canvas.height/rect.height;

        uniforms.iMouse.value.set(x,y,0,0);
    }
    canvas.addEventListener('pointerdown', event => {
        activePointerId = event.pointerId;
        canvas.setPointerCapture(event.pointerId);
        updateMousePosition(event);
    });
    canvas.addEventListener('pointermove', event => {
        if (event.pointerId === activePointerId) {
            updateMousePosition(event);
        }
    });
    function endPointer(event) {
        if (event.pointerId === activePointerId) {
            activePointerId = null;
        }
    }
    canvas.addEventListener('pointerup', endPointer);
    canvas.addEventListener('pointercancel', endPointer);
    canvas.addEventListener('lostpointercapture', endPointer);

    // Render
    function render(time) {
        time *= 0.001;
        resize();
        
        const canvas = renderer.domElement;
        uniforms.iResolution.value.set(canvas.width,canvas.height,1);
        uniforms.iTime.value = time;
        
        renderer.render(scene, camera);

        requestAnimationFrame(render);
    }

    // was this do???
    requestAnimationFrame(render);
}

main();