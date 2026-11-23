const cameraFovInput = document.getElementById('camera-fov');
const cameraFovValue = document.getElementById('camera-fov-value');
const singularityMassInput = document.getElementById('singularity-mass');
const singularityMassValue = document.getElementById('singularity-mass-value');

if (!(cameraFovInput instanceof HTMLInputElement)
    || !(cameraFovValue instanceof HTMLOutputElement)
    || !(singularityMassInput instanceof HTMLInputElement)
    || !(singularityMassValue instanceof HTMLOutputElement)) {
  throw new Error('Could not find the black hole range controls.');
}

cameraFovInput.addEventListener('input', () => {
  cameraFovValue.value = `${cameraFovInput.value}°`;
});

singularityMassInput.addEventListener('input', () => {
  singularityMassValue.value = singularityMassInput.value;
});
