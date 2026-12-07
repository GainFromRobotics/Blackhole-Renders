// File was AI generated, then I reformatted it to hell and back. It's mine now!!! >:)

const cameraFovInput = document.getElementById('camera-fov');
const cameraFovValue = document.getElementById('camera-fov-value');

cameraFovInput.addEventListener('input', () => {
  cameraFovValue.value = `${cameraFovInput.value}°`;
});


const singularityMassInput = document.getElementById('singularity-mass');
const singularityMassValue = document.getElementById('singularity-mass-value');

singularityMassInput.addEventListener('input', () => {
  singularityMassValue.value = singularityMassInput.value;
});


const singularityPosInputX = document.getElementById('singularity-x');
const singularityPosInputY = document.getElementById('singularity-y');
const singularityPosInputZ = document.getElementById('singularity-z');

const stepThreshold_px = 8;
const step_size = 25.0;

function attachDragStep(inputElement) {

  inputElement.style.cursor = 'ew-resize';

  // This event will get our current mouse location
  let initialDragPosition = null;
  inputElement.addEventListener('pointerdown', (event) => {
    const v = Number(inputElement.value);
    event.preventDefault();
    //inputElement.focus();
    inputElement.setPointerCapture(event.pointerId);

    initialDragPosition =  {
      pointerId: event.pointerId,
      X: event.clientX,
      value: v
    };

  });

  // This event will allow us to move our mouse to adjust our value
  inputElement.addEventListener('pointermove', (event) => {
    if (!initialDragPosition || event.pointerId !== initialDragPosition.pointerId) return;

    const steps = Math.trunc((event.clientX - initialDragPosition.X) / stepThreshold_px);

    const v = initialDragPosition.value + steps*step_size;

    // change the value, then trigger the input event
    inputElement.value = String(Number(v).toFixed(2));
    inputElement.dispatchEvent(new Event('input',{bubbles: true}));
  });

  // Remove focus and clear our drag position
  const eventEndDrag = (event) => {
    if (initialDragPosition?.pointerId === event.pointerId) {
      initialDragPosition = null;
    }
    //inputElement.blur();
  };

  inputElement.addEventListener('pointerup', eventEndDrag);
  inputElement.addEventListener('pointercancel', eventEndDrag);
}

attachDragStep(singularityPosInputX);
attachDragStep(singularityPosInputY);
attachDragStep(singularityPosInputZ);


