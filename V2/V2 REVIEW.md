# V2 INTENT

Improve the blackhole look, and add customizability to it.

# V2 GOALS

1. Use THREE.js camera logic
2. Customize the position and mass of the singularity
3. Improve the glsl logic of the blackhole
4. Add a basic accretion disc to the simulation.

# V2 REVIEW

This part of the project lagged on for a WHILE because I kept on debugging the glsl code.

Eventually all I wanted was a crappy accretion disc before I called it quits.

There are still MANY THINGS that I want to improve for v3. These things are:

1. Simulation does not allow for variable-time steps
2. Simulation still used newtonian gravity
3. Light calculations are hand-wavy and not based on real physics
4. No charge and spin are considered!
5. The entire simulation runs on a shader and has no interaction with the rest of the THREE.js scene

Overall I'm happy with V2, and I will take a break to work on other projects before working on V3