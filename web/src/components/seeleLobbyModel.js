import * as THREE from 'three'

export function createSeeleLobbyModel() {
  const figure = new THREE.Group()
  const sphere = new THREE.SphereGeometry(1, 24, 16)
  const bands = new THREE.DataTexture(new Uint8Array([80, 161, 250]), 3, 1, THREE.RedFormat)
  bands.magFilter = bands.minFilter = THREE.NearestFilter
  bands.needsUpdate = true
  const material = (color) => new THREE.MeshToonMaterial({ color, gradientMap: bands })
  const flat = (color) => new THREE.MeshBasicMaterial({ color, toneMapped: false })
  const skin = material(0xffe3d6)
  const hair = material(0x463956)
  const hairTip = material(0x635074)
  const hairShine = material(0x796785)
  const midnight = material(0x443650)
  const lilac = material(0xa193c1)
  const ice = material(0xe4d9f0)
  const sole = material(0x292139)
  const alloy = material(0xd7b689)
  const eye = flat(0x321e37)
  const iris = flat(0x8271b8)
  const pupil = flat(0x4f3e75)
  const cheek = material(0xdc95a6)
  const light = flat(0xfff5ee)
  const ink = new THREE.MeshBasicMaterial({ color: 0x2d1b31, side: THREE.BackSide, toneMapped: false })
  const outlined = new Set([skin, hair, midnight, lilac, ice, sole, alloy])

  function joint(parent, x, y, z) {
    const group = new THREE.Group()
    group.position.set(x, y, z)
    parent.add(group)
    return group
  }

  function mesh(parent, geometry, surface, x, y, z) {
    const item = new THREE.Mesh(geometry, surface)
    item.position.set(x, y, z)
    if (outlined.has(surface)) {
      const edge = new THREE.Mesh(geometry, ink)
      edge.scale.setScalar(1.042)
      item.add(edge)
    }
    parent.add(item)
    return item
  }

  function oval(parent, surface, x, y, z, w, h, d) {
    const item = mesh(parent, sphere, surface, x, y, z)
    item.scale.set(w, h, d)
    return item
  }

  function taper(parent, surface, top, bottom, height, x, y, z, depth = 1) {
    const item = mesh(parent, new THREE.CylinderGeometry(top, bottom, height, 24), surface, x, y, z)
    item.scale.z = depth
    return item
  }

  const torso = joint(figure, 0, 0.72, 0)
  taper(torso, midnight, 0.17, 0.30, 0.27, 0, -0.12, 0, 0.78)
  taper(torso, lilac, 0.28, 0.31, 0.069, 0, -0.24, 0, 0.79)
  oval(torso, lilac, 0, 0.15, 0, 0.216, 0.23, 0.143)
  oval(torso, ice, 0, 0.22, 0.108, 0.115, 0.158, 0.047)
  taper(torso, midnight, 0.172, 0.18, 0.052, 0, 0.008, 0, 0.85)
  oval(torso, skin, 0, 0.357, 0, 0.086, 0.083, 0.077)
  oval(torso, alloy, 0, 0.179, 0.153, 0.024, 0.034, 0.014)
  for (const side of [-1, 1]) {
    const lapel = oval(torso, midnight, side * 0.117, 0.201, 0.124, 0.056, 0.153, 0.021)
    lapel.rotation.z = side * -0.33
    const panel = oval(torso, lilac, side * 0.205, -0.137, 0.135, 0.048, 0.117, 0.027)
    panel.rotation.z = side * 0.24
  }

  const legs = [-1, 1].map((side) => {
    const leg = joint(figure, side * 0.105, 0.50, 0)
    oval(leg, midnight, 0, -0.148, 0, 0.074, 0.181, 0.072)
    taper(leg, midnight, 0.083, 0.073, 0.164, 0, -0.333, 0)
    taper(leg, lilac, 0.085, 0.084, 0.038, 0, -0.255, 0)
    oval(leg, sole, 0, -0.443, 0.043, 0.091, 0.058, 0.143)
    oval(leg, midnight, 0, -0.405, 0.06, 0.084, 0.067, 0.124)
    oval(leg, ice, 0, -0.388, 0.15, 0.049, 0.018, 0.031)
    oval(leg, lilac, side * 0.049, -0.301, 0.056, 0.014, 0.056, 0.012)
    return leg
  })

  const arms = [-1, 1].map((side) => {
    const arm = joint(torso, side * 0.191, 0.258, 0)
    oval(arm, lilac, side * 0.031, -0.051, 0, 0.081, 0.101, 0.079)
    oval(arm, midnight, side * 0.036, -0.164, 0, 0.063, 0.152, 0.063)
    taper(arm, ice, 0.063, 0.06, 0.046, side * 0.037, -0.263, 0)
    oval(arm, skin, side * 0.039, -0.315, 0.002, 0.055, 0.073, 0.054)
    return arm
  })

  const head = joint(figure, 0, 1.405, 0)
  head.scale.set(1.16, 1.09, 1.11)
  oval(head, hair, 0, 0.037, -0.078, 0.388, 0.365, 0.341)
  oval(head, hairTip, 0, -0.16, -0.145, 0.349, 0.174, 0.214)
  oval(head, skin, 0, -0.025, 0.067, 0.323, 0.281, 0.272)
  for (const side of [-1, 1]) {
    const lock = oval(head, hair, side * 0.319, -0.053, 0.084, 0.092, 0.247, 0.172)
    lock.rotation.z = side * -0.14
    const tip = oval(head, hairTip, side * 0.309, -0.22, 0.092, 0.073, 0.083, 0.145)
    tip.rotation.z = side * -0.37
    const x = side * 0.116
    oval(head, eye, x, -0.058, 0.317, 0.083, 0.067, 0.025).rotation.z = side * 0.13
    oval(head, light, x, -0.068, 0.333, 0.071, 0.051, 0.015).rotation.z = side * 0.13
    oval(head, iris, x, -0.069, 0.346, 0.039, 0.050, 0.013)
    oval(head, pupil, x, -0.067, 0.357, 0.017, 0.030, 0.006)
    oval(head, light, x - 0.014, -0.043, 0.363, 0.011, 0.012, 0.004)
    const lash = oval(head, eye, side * 0.182, -0.025, 0.315, 0.022, 0.008, 0.011)
    lash.rotation.z = side * 0.4
    oval(head, cheek, side * 0.187, -0.134, 0.282, 0.047, 0.019, 0.012)
  }
  const fringe = [
    [-0.191, 0.157, 0.21, 0.106, 0.155, 0.113, -0.36],
    [-0.081, 0.206, 0.235, 0.109, 0.167, 0.104, -0.44],
    [0.044, 0.216, 0.237, 0.109, 0.146, 0.093, 0.41],
    [0.176, 0.154, 0.216, 0.139, 0.161, 0.096, 0.46],
  ]
  for (const [x, y, z, w, h, d, tilt] of fringe) oval(head, hair, x, y, z, w, h, d).rotation.z = tilt
  oval(head, hairShine, -0.173, 0.228, 0.324, 0.051, 0.014, 0.011).rotation.z = 0.51
  oval(head, hairShine, 0.113, 0.239, 0.322, 0.045, 0.011, 0.014).rotation.z = -0.44
  const smile = new THREE.QuadraticBezierCurve3(
    new THREE.Vector3(-0.037, -0.167, 0.305),
    new THREE.Vector3(0, -0.199, 0.314),
    new THREE.Vector3(0.037, -0.167, 0.305),
  )
  mesh(head, new THREE.TubeGeometry(smile, 12, 0.006, 6), cheek, 0, 0, 0)
  const ornament = joint(head, 0.266, 0.23, 0.076)
  ornament.rotation.z = -0.32
  oval(ornament, alloy, 0.01, 0, 0.098, 0.038, 0.04, 0.018)
  oval(ornament, ice, 0.01, 0.093, 0.026, 0.042, 0.115, 0.018).rotation.z = -0.37
  oval(ornament, lilac, 0.075, 0.022, 0.038, 0.033, 0.082, 0.022).rotation.z = -0.74

  figure.rotation.y = 0.45
  return {
    figure,
    dispose() { bands.dispose() },
    animate({ dt, elapsed, stride, moving, greeting, airborne, heading }) {
      if (moving || greeting) {
        const delta = Math.atan2(Math.sin(heading - figure.rotation.y), Math.cos(heading - figure.rotation.y))
        figure.rotation.y += delta * (1 - Math.exp(-12 * dt))
      }
      const step = moving && !airborne ? stride * 0.6 : 0
      torso.position.y = 0.72 + (moving ? Math.abs(stride) * 0.043 : Math.sin(elapsed * 3) * 0.013)
      head.rotation.z = greeting ? -0.075 : step * 0.05
      legs[0].rotation.x = airborne ? 0.32 : step
      legs[1].rotation.x = airborne ? -0.25 : -step
      arms[0].rotation.x = -step * 0.72
      arms[1].rotation.x = step * 0.72
      arms[0].rotation.z = airborne ? -0.44 : -0.16
      arms[1].rotation.z = greeting ? 2.22 + Math.sin(elapsed * 24) * 0.25 : airborne ? 0.44 : 0.16
    },
  }
}
