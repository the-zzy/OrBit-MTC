import * as THREE from 'three'
import { OrbitControls } from 'three/addons/controls/OrbitControls.js'
import villAtlas from '../assets/lobby-vill-v.webp'
import { createSeeleLobbyModel } from './seeleLobbyModel.js'

const LIMIT = { x: 5.15, z: 3.65 }
const SPAWNS = [[0.55, 1.55], [-2.05, 1.15], [2.85, 0.8], [-1.75, -1.2], [2, -1.75], [-3.9, 2.2], [3.8, 2.35], [0.25, -1.9]]
const ROUTE = [[-3, -1.25], [0, -1.65], [3, -0.75], [3.25, 2.15], [0, 2.85], [-3, 1.95]]
const FRAME_MS = {
  idle: [280, 110, 110, 140, 140, 320],
  right: [120, 120, 120, 120, 120, 120, 120, 220],
  left: [120, 120, 120, 120, 120, 120, 120, 220],
  wave: [140, 140, 140, 280],
}
const ROWS = { idle: 0, right: 1, left: 2, wave: 3 }
const WAVE_SECONDS = FRAME_MS.wave.reduce((sum, frameMs) => sum + frameMs, 0) / 1000
const STEP = 1 / 120

function visibleFrame(action, seconds) {
  const durations = FRAME_MS[action]
  let time = (seconds * 1000) % durations.reduce((sum, delay) => sum + delay, 0)
  return durations.findIndex((duration) => (time -= duration) < 0)
}

function createRoom(scene) {
  const palette = {
    edge: 0x222b45, floor: 0x3b4662, tile: 0x60728d, wall: 0x282f49,
    steel: 0x4b5d76, bronze: 0xc78e61, teal: 0x6ee7dc, amber: 0xffc184, violet: 0xc2a0ff,
  }
  const materials = Object.fromEntries(Object.entries(palette).map(([name, color]) => [
    name, /^(teal|amber|violet)$/.test(name)
      ? new THREE.MeshBasicMaterial({ color })
      : new THREE.MeshStandardMaterial({ color, roughness: 0.68, metalness: 0.16 }),
  ]))
  const unitBox = new THREE.BoxGeometry(1, 1, 1)
  const obstacles = []

  function box(parent, material, x, y, z, w, h, d) {
    const mesh = new THREE.Mesh(unitBox, materials[material])
    mesh.position.set(x, y, z)
    mesh.scale.set(w, h, d)
    parent.add(mesh)
    return mesh
  }

  function ring(x, y, z, r, thickness, material) {
    const mesh = new THREE.Mesh(new THREE.RingGeometry(r - thickness, r, 64), materials[material])
    mesh.rotation.x = -Math.PI / 2
    mesh.position.set(x, y, z)
    scene.add(mesh)
    return mesh
  }

  box(scene, 'edge', 0, -0.32, 0, 11.9, 0.54, 8.8)
  box(scene, 'steel', 0, -0.63, 0, 11.32, 0.14, 8.25)
  box(scene, 'floor', 0, -0.075, 0, 11.55, 0.15, 8.4)
  for (let x = -5; x <= 5; x += 1) box(scene, 'tile', x, 0.003, 0, 0.012, 0.004, 8.2)
  for (let z = -4; z <= 4; z += 1) box(scene, 'tile', 0, 0.003, z, 11.4, 0.004, 0.012)
  for (const z of [-4.12, 4.12]) {
    box(scene, 'steel', 0, 0.041, z, 11.5, 0.08, 0.12)
    box(scene, 'teal', 0, 0.012, z * 0.97, 10.8, 0.01, 0.032)
    box(scene, 'teal', 0, -0.31, z * 1.072, 8.2, 0.034, 0.025)
  }
  for (const x of [-5.68, 5.68]) {
    box(scene, 'steel', x, 0.041, 0, 0.14, 0.08, 8.4)
    box(scene, 'teal', x * 0.97, 0.012, 0, 0.032, 0.01, 7.9)
    for (const z of [-3.95, 3.95]) box(scene, 'amber', x, 0.07, z, 0.24, 0.1, 0.25)
  }

  const back = new THREE.Group()
  scene.add(back)
  box(back, 'wall', 0, 1.31, -4.23, 11.6, 2.62, 0.2)
  box(back, 'steel', 0, 2.63, -4.23, 11.6, 0.11, 0.24)
  box(back, 'teal', 0, 2.32, -4.105, 10.9, 0.036, 0.032)
  for (const x of [-4.65, -2.35, 0, 2.35, 4.65]) {
    box(back, 'edge', x, 1.39, -4.108, 1.9, 1.27, 0.08)
    box(back, 'steel', x, 1.53, -4.057, 1.66, 0.78, 0.035)
    for (const offset of [-0.42, -0.18, 0.06, 0.3, 0.54]) {
      box(back, 'tile', x + offset, 1.53, -4.035, 0.025, 0.74, 0.012)
    }
    box(back, 'violet', x, 1.61, -4.026, 0.95, 0.022, 0.015)
    box(back, 'teal', x + 0.24, 1.42, -4.026, 0.56, 0.018, 0.015)
  }
  const left = new THREE.Group()
  scene.add(left)
  box(left, 'wall', -5.76, 0.93, -0.96, 0.19, 1.86, 6.25)
  box(left, 'steel', -5.76, 1.88, -0.96, 0.24, 0.08, 6.25)
  box(left, 'violet', -5.64, 1.58, -1.24, 0.026, 0.033, 5.15)
  for (const z of [-3.8, -2.1, -0.4, 1.3]) box(left, 'steel', -5.63, 0.85, z, 0.15, 1.21, 0.18)

  for (const [x, z, w, d, glow] of [[-3.23, -3.16, 3.1, 0.84, 'violet'], [2.99, -3.11, 3.05, 0.96, 'teal']]) {
    box(scene, 'edge', x, 0.28, z, w - 0.14, 0.55, d - 0.14)
    box(scene, 'steel', x, 0.62, z, w, 0.13, d)
    box(scene, glow, x, 0.56, z + d / 2, w - 0.36, 0.026, 0.02)
    box(scene, 'edge', x + 0.34, 0.94, z - 0.2, 0.95, 0.51, 0.12)
    box(scene, glow, x + 0.34, 0.96, z - 0.128, 0.69, 0.21, 0.015)
    box(scene, 'bronze', x - 0.76, 0.73, z + 0.12, 0.38, 0.08, 0.24)
    obstacles.push({ x, z, w: w / 2, d: d / 2 })
  }
  box(scene, 'edge', -4.91, 0.21, 0.72, 0.52, 0.41, 1.88)
  box(scene, 'bronze', -4.91, 0.45, 0.72, 0.57, 0.13, 1.9)
  obstacles.push({ x: -4.91, z: 0.72, w: 0.29, d: 0.95 })
  ring(0.55, 0.009, 1.4, 1.34, 0.018, 'tile')
  ring(0.55, 0.01, 1.4, 1.22, 0.023, 'teal')
  ring(0.55, 0.012, 1.4, 0.89, 0.014, 'tile')
  const marker = ring(0, 0.026, 0, 0.28, 0.057, 'amber')
  marker.visible = false
  return { back, left, obstacles, marker }
}

function resolveFixture(body, obstacle) {
  const dx = body.x - obstacle.x
  const dz = body.z - obstacle.z
  const edgeX = Math.abs(dx) - obstacle.w
  const edgeZ = Math.abs(dz) - obstacle.d
  if (edgeX >= body.radius || edgeZ >= body.radius) return

  if (edgeX > edgeZ) {
    const sign = Math.sign(dx) || 1
    body.x = obstacle.x + sign * (obstacle.w + body.radius)
    if (body.vx * sign < 0) body.vx *= -0.22
  } else {
    const sign = Math.sign(dz) || 1
    body.z = obstacle.z + sign * (obstacle.d + body.radius)
    if (body.vz * sign < 0) body.vz *= -0.22
  }
}

function separate(a, b) {
  if (Math.abs(a.y - b.y) > 0.65) return
  const dx = b.x - a.x
  const dz = b.z - a.z
  const distance = Math.hypot(dx, dz)
  const overlap = a.radius + b.radius - distance
  if (overlap <= 0) return
  const nx = distance ? dx / distance : 1
  const nz = distance ? dz / distance : 0
  a.x -= nx * overlap / 2
  a.z -= nz * overlap / 2
  b.x += nx * overlap / 2
  b.z += nz * overlap / 2
  const closingSpeed = (a.vx - b.vx) * nx + (a.vz - b.vz) * nz
  if (closingSpeed <= 0) return
  const impulse = closingSpeed * 0.58
  a.vx -= nx * impulse
  a.vz -= nz * impulse
  b.vx += nx * impulse
  b.vz += nz * impulse
}

function confine(body) {
  const maxX = LIMIT.x - body.radius
  const maxZ = LIMIT.z - body.radius
  if (Math.abs(body.x) > maxX) {
    body.vx *= -0.24
    body.x = THREE.MathUtils.clamp(body.x, -maxX, maxX)
  }
  if (Math.abs(body.z) > maxZ) {
    body.vz *= -0.24
    body.z = THREE.MathUtils.clamp(body.z, -maxZ, maxZ)
  }
}

export function createCyberLobby(host, { onSelect, onUnavailable }) {
  const renderer = new THREE.WebGLRenderer({ alpha: true, antialias: true })
  renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2))
  renderer.outputColorSpace = THREE.SRGBColorSpace
  const canvas = renderer.domElement
  canvas.setAttribute('aria-hidden', 'true')
  host.append(canvas)

  const scene = new THREE.Scene()
  const camera = new THREE.OrthographicCamera(-8, 8, 5, -5, 0.1, 90)
  const controls = new OrbitControls(camera, canvas)
  controls.enablePan = false
  controls.enableDamping = true
  controls.minPolarAngle = 0.34
  controls.maxPolarAngle = 1.38
  controls.minZoom = 0.66
  controls.maxZoom = 2.65
  const resetCamera = () => {
    camera.position.set(9.6, 8.5, 12.9)
    controls.target.set(0, 0.64, -0.1)
    camera.zoom = 1
    camera.updateProjectionMatrix()
    controls.update()
  }
  resetCamera()

  scene.add(new THREE.HemisphereLight(0xdce9ff, 0x686077, 2.15))
  const sun = new THREE.DirectionalLight(0xffd9bb, 2.2)
  sun.position.set(2, 9, 6)
  scene.add(sun)
  const room = createRoom(scene)

  const textures = new Map()
  const loadingPortraits = new Set()
  const actorShadows = new THREE.CircleGeometry(0.42, 36)
  const actorRings = new THREE.RingGeometry(0.44, 0.465, 48)
  const baseShape = new THREE.CylinderGeometry(0.30, 0.36, 0.16, 32)
  const villCanvas = document.createElement('canvas')
  villCanvas.width = 192
  villCanvas.height = 208
  const context = villCanvas.getContext('2d')
  const villTexture = new THREE.CanvasTexture(villCanvas)
  villTexture.colorSpace = THREE.SRGBColorSpace
  villTexture.generateMipmaps = false
  villTexture.minFilter = THREE.LinearFilter
  const atlas = new Image()
  atlas.src = villAtlas
  let lastFrame = -1

  function drawVill(row, col) {
    const index = row * 8 + col
    if (!atlas.complete || !atlas.naturalWidth || lastFrame === index) return
    lastFrame = index
    context.clearRect(0, 0, 192, 208)
    context.drawImage(atlas, col * 192, row * 208, 192, 208, 0, 0, 192, 208)
    villTexture.needsUpdate = true
  }

  function avatarTexture(url) {
    if (!textures.has(url)) {
      const portrait = document.createElement('canvas')
      portrait.width = portrait.height = 128
      const paint = portrait.getContext('2d')
      const texture = new THREE.CanvasTexture(portrait)
      texture.colorSpace = THREE.SRGBColorSpace
      const image = new Image(128, 128)
      loadingPortraits.add(image)
      image.onload = () => {
        paint.save()
        paint.beginPath()
        paint.arc(64, 64, 62, 0, Math.PI * 2)
        paint.clip()
        paint.drawImage(image, 0, 0, 128, 128)
        paint.restore()
        texture.needsUpdate = true
        loadingPortraits.delete(image)
      }
      image.onerror = () => loadingPortraits.delete(image)
      image.src = url
      textures.set(url, texture)
    }
    return textures.get(url)
  }

  const bodies = new Map()
  let selected = 'vill-v'
  let roaming = !window.matchMedia('(prefers-reduced-motion: reduce)').matches
  let elapsed = 0
  let tick = 0
  let accumulator = 0
  let pointerStart
  let pointerInside = false
  const cursor = new THREE.Vector2()
  const head = new THREE.Vector3()

  function makeActor(member, index) {
    const hero = member.id === 'vill-v'
    const group = new THREE.Group()
    scene.add(group)
    const shadow = new THREE.Mesh(actorShadows, new THREE.MeshBasicMaterial({
      color: 0x111423, opacity: 0.26, transparent: true, depthWrite: false,
    }))
    shadow.rotation.x = -Math.PI / 2
    shadow.position.y = 0.018
    group.add(shadow)
    const halo = new THREE.Mesh(actorRings, new THREE.MeshBasicMaterial({
      color: hero ? 0xffc184 : member.color, transparent: true, opacity: 0.44, depthWrite: false,
    }))
    halo.rotation.x = -Math.PI / 2
    halo.position.y = 0.024
    group.add(halo)
    const model = new THREE.Group()
    group.add(model)
    const rig = member.id === 'seele' ? createSeeleLobbyModel() : null
    let face
    let pick
    if (rig) {
      pick = new THREE.Mesh(new THREE.BoxGeometry(0.92, 1.89, 0.75), new THREE.MeshBasicMaterial({ visible: false }))
      pick.position.y = 0.95
      model.add(rig.figure, pick)
    } else {
      face = new THREE.Sprite(new THREE.SpriteMaterial({
        map: hero ? villTexture : avatarTexture(member.avatar),
        transparent: true, alphaTest: 0.09, depthWrite: false, toneMapped: false,
      }))
      pick = face
      model.add(face)
    }
    pick.userData.actor = member.id
    if (hero) {
      face.center.set(0.5, 1 - 203 / 208)
      face.scale.set(2.12, 2.12 * 208 / 192, 1)
      face.position.y = 0.034
    } else if (face) {
      face.scale.set(0.79, 0.79, 1)
      face.position.y = 0.58
      const base = new THREE.Mesh(baseShape, new THREE.MeshStandardMaterial({
        color: 0x344365, emissive: member.color, emissiveIntensity: 0.25, metalness: 0.4, roughness: 0.35,
      }))
      base.position.y = 0.11
      model.add(base)
    }
    const [x, z] = SPAWNS[index % SPAWNS.length]
    const materials = []
    group.traverse((node) => { if (node.material) materials.push(node.material) })
    return {
      hero, x, z, y: 0, vx: 0, vz: 0, vy: 0, radius: hero ? 0.43 : 0.37,
      group, halo, shadow, model, face, pick, rig, materials, destination: null, waveUntil: 0,
      autoAt: elapsed + 2 + index * 0.38, nextStop: index % ROUTE.length, action: 'idle', actionStart: 0,
    }
  }

  function setCast(cast) {
    const current = new Set(cast.map((member) => member.id))
    for (const [id, body] of bodies) {
      if (current.has(id)) continue
      scene.remove(body.group)
      body.materials.forEach((material) => material.dispose())
      bodies.delete(id)
    }
    cast.forEach((member, index) => {
      if (!bodies.has(member.id)) bodies.set(member.id, makeActor(member, index))
    })
  }

  function stepBody(body, dt) {
    const goal = body.destination
    const distance = goal ? Math.hypot(goal.x - body.x, goal.z - body.z) : 0
    const pushing = goal && distance > 0.17 && elapsed < goal.expires
    if (goal && !pushing) {
      body.destination = null
      body.autoAt = elapsed + 0.8 + Math.random() * 2
    }
    if (roaming && !body.destination && elapsed > body.autoAt && elapsed >= body.waveUntil) {
      body.nextStop = (body.nextStop + 1) % ROUTE.length
      const [x, z] = ROUTE[body.nextStop]
      body.destination = { x, z, expires: elapsed + 5, manual: false }
    }
    const force = 1 - Math.exp(-9 * dt)
    const speed = body.hero ? 2.25 : 1.45
    body.vx += ((pushing ? (goal.x - body.x) * speed / distance : 0) - body.vx) * force
    body.vz += ((pushing ? (goal.z - body.z) * speed / distance : 0) - body.vz) * force
    body.x += body.vx * dt
    body.z += body.vz * dt
    if (body.y > 0 || body.vy > 0) {
      body.vy -= 15 * dt
      body.y += body.vy * dt
      if (body.y <= 0) {
        body.y = 0
        body.vy = body.vy < -3 ? -body.vy * 0.22 : 0
      }
    }
  }

  const screenRight = new THREE.Vector3()
  function animate(now) {
    const dt = tick ? Math.min((now - tick) / 1000, 0.05) : 0
    tick = now
    elapsed += dt
    accumulator += dt
    const actors = [...bodies.values()]
    while (accumulator >= STEP) {
      for (const actor of actors) stepBody(actor, STEP)
      for (const [index, actor] of actors.entries()) {
        for (let other = index + 1; other < actors.length; other += 1) separate(actor, actors[other])
        for (const obstacle of room.obstacles) resolveFixture(actor, obstacle)
        confine(actor)
      }
      accumulator -= STEP
    }
    controls.update()
    screenRight.setFromMatrixColumn(camera.matrixWorld, 0)
    for (const [id, body] of bodies) {
      const active = id === selected
      body.group.position.set(body.x, 0, body.z)
      const moving = Math.hypot(body.vx, body.vz) > 0.35
      const stride = moving ? Math.sin(elapsed * 13) : 0
      const greeting = elapsed < body.waveUntil
      body.model.position.y = body.y + (!body.hero && !body.rig && moving ? Math.abs(stride) * 0.055 : 0)
      if (body.rig) {
        const heading = greeting
          ? Math.atan2(camera.position.x - body.x, camera.position.z - body.z)
          : Math.atan2(body.vx, body.vz)
        body.rig.animate({ dt, elapsed, stride, moving, greeting, airborne: body.y > 0.03, heading })
      } else if (!body.hero) {
        body.face.material.rotation = greeting ? Math.sin(elapsed * 24) * 0.22 : stride * 0.04
      }
      body.halo.material.opacity = active ? 0.97 : 0.35
      body.halo.scale.setScalar(active ? 1.22 : 0.91)
      body.shadow.scale.setScalar(1 + body.y * 0.26)
      body.shadow.material.opacity = 0.25 / (1 + body.y * 1.3)
      if (!body.hero) continue
      const velocity = body.vx * screenRight.x + body.vz * screenRight.z
      const action = greeting ? 'wave' : moving ? (velocity < 0 ? 'left' : 'right') : 'idle'
      if (body.action !== action) {
        body.action = action
        body.actionStart = elapsed
      }
      body.face.position.y = 0.034
      if (body.y > 0.04 && action !== 'wave') {
        const frame = body.vy > 1 ? 1 : body.vy < -1 ? 3 : 2
        const spriteLift = frame === 2 ? 44 : 25
        body.face.position.y -= spriteLift * body.face.scale.y / 208
        drawVill(4, frame)
        continue
      }
      if (action === 'idle' && pointerInside && !pointerStart) {
        head.set(body.x, 1.68, body.z).project(camera)
        const dx = (cursor.x - head.x) * host.clientWidth
        const dy = (cursor.y - head.y) * host.clientHeight
        if (Math.hypot(dx, dy) >= 40) {
          const angle = (Math.round(Math.atan2(dx, dy) * 8 / Math.PI) + 16) % 16
          drawVill(9 + Math.floor(angle / 8), angle % 8)
          continue
        }
      }
      drawVill(ROWS[action], visibleFrame(action, elapsed - body.actionStart))
    }
    room.back.visible = camera.position.z > -3.8
    room.left.visible = camera.position.x > -5.35
    room.marker.visible = !!bodies.get(selected)?.destination?.manual
    renderer.render(scene, camera)
  }

  const ray = new THREE.Raycaster()
  const screen = new THREE.Vector2()
  const floor = new THREE.Plane(new THREE.Vector3(0, 1, 0), 0)
  const destination = new THREE.Vector3()
  const pointerDown = (event) => {
    if (event.isPrimary && event.button === 0) pointerStart = [event.clientX, event.clientY]
  }
  function pointerMove(event) {
    if (event.pointerType === 'touch') return
    const rect = canvas.getBoundingClientRect()
    cursor.set((event.clientX - rect.left) / rect.width * 2 - 1, 1 - (event.clientY - rect.top) / rect.height * 2)
    pointerInside = true
  }
  function pointerLeave() { pointerInside = false }
  function pointerCancel() { pointerStart = null }

  function pointerUp(event) {
    if (!event.isPrimary || !pointerStart) return
    const moved = Math.hypot(event.clientX - pointerStart[0], event.clientY - pointerStart[1])
    pointerStart = null
    if (moved > 7) return
    const rect = canvas.getBoundingClientRect()
    screen.set((event.clientX - rect.left) / rect.width * 2 - 1, 1 - (event.clientY - rect.top) / rect.height * 2)
    ray.setFromCamera(screen, camera)
    const hit = ray.intersectObjects([...bodies.values()].map(({ pick }) => pick)).find(({ object, uv }) =>
      object.userData.actor !== 'vill-v' || (uv && uv.x > 0.24 && uv.x < 0.8 && uv.y < 0.9))
    if (hit) {
      onSelect(hit.object.userData.actor)
      return
    }
    const body = bodies.get(selected)
    if (!body || !ray.ray.intersectPlane(floor, destination)) return
    if (Math.abs(destination.x) > LIMIT.x || Math.abs(destination.z) > LIMIT.z) return
    const goal = { x: destination.x, z: destination.z, radius: body.radius, vx: 0, vz: 0 }
    for (const obstacle of room.obstacles) resolveFixture(goal, obstacle)
    confine(goal)
    body.destination = { x: goal.x, z: goal.z, expires: elapsed + 6, manual: true }
    room.marker.position.set(goal.x, 0.026, goal.z)
  }

  const contextLost = (event) => {
    event.preventDefault()
    renderer.setAnimationLoop(null)
    onUnavailable()
  }
  canvas.addEventListener('pointerdown', pointerDown)
  canvas.addEventListener('pointerup', pointerUp)
  canvas.addEventListener('pointermove', pointerMove)
  canvas.addEventListener('pointerleave', pointerLeave)
  canvas.addEventListener('pointercancel', pointerCancel)
  canvas.addEventListener('webglcontextlost', contextLost)
  const resize = () => {
    const width = Math.max(1, host.clientWidth)
    const height = Math.max(1, host.clientHeight)
    const aspect = width / height
    const vertical = Math.max(5, 6.2 / aspect)
    camera.left = -vertical * aspect
    camera.right = vertical * aspect
    camera.top = vertical
    camera.bottom = -vertical
    camera.updateProjectionMatrix()
    renderer.setSize(width, height, false)
  }
  const observer = new ResizeObserver(resize)
  observer.observe(host)
  resize()
  renderer.setAnimationLoop(animate)

  return {
    setCast,
    select(id) { selected = id },
    setRoaming(value) {
      roaming = value
      if (!value) for (const body of bodies.values()) if (!body.destination?.manual) body.destination = null
    },
    jump() {
      const body = bodies.get(selected)
      if (body && body.y <= 0.02 && body.vy <= 0.01) body.vy = 4.65
    },
    greet() {
      const body = bodies.get(selected)
      if (!body) return
      body.waveUntil = elapsed + WAVE_SECONDS
      body.actionStart = elapsed
      body.destination = null
      body.autoAt = body.waveUntil + 0.6
    },
    zoom(factor) {
      camera.zoom = THREE.MathUtils.clamp(camera.zoom * factor, controls.minZoom, controls.maxZoom)
      camera.updateProjectionMatrix()
    },
    rotate(angle) {
      camera.position.sub(controls.target).applyAxisAngle(camera.up, angle).add(controls.target)
      controls.update()
    },
    resetCamera,
    dispose() {
      renderer.setAnimationLoop(null)
      observer.disconnect()
      canvas.removeEventListener('pointerdown', pointerDown)
      canvas.removeEventListener('pointerup', pointerUp)
      canvas.removeEventListener('pointermove', pointerMove)
      canvas.removeEventListener('pointerleave', pointerLeave)
      canvas.removeEventListener('pointercancel', pointerCancel)
      canvas.removeEventListener('webglcontextlost', contextLost)
      controls.dispose()
      const geometries = new Set([actorShadows, actorRings, baseShape])
      const materials = new Set()
      scene.traverse((node) => {
        if (node.geometry) geometries.add(node.geometry)
        if (node.material) materials.add(node.material)
      })
      geometries.forEach((geometry) => geometry.dispose())
      materials.forEach((material) => material.dispose())
      for (const body of bodies.values()) body.rig?.dispose()
      for (const image of loadingPortraits) image.onload = image.onerror = null
      textures.forEach((texture) => texture.dispose())
      villTexture.dispose()
      renderer.dispose()
      renderer.forceContextLoss()
      canvas.remove()
    },
  }
}
