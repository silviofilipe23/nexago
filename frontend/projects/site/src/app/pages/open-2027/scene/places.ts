import * as THREE from 'three';
import { Kit, at, group } from './kit';

/**
 * Os lugares por onde a bola passa fora da quadra: cadeiras do tempo com o cooler, mesa de frutas,
 * máquina de açaí, premiação, palco e mesa de brindes. Cada função monta o lugar em torno da
 * origem e o devolve já na posição da arena.
 */

export interface SponsorArt {
  readonly ice: string;
  readonly acai: string;
  readonly acaiTube: string;
}

const ACAI_PURPLE = 0x4a0f45;

function chair(kit: Kit): THREE.Group {
  const result = new THREE.Group();
  result.add(at(kit.box(0.46, 0.04, 0.46), 0, 0.46, 0), at(kit.box(0.46, 0.5, 0.03), 0, 0.78, -0.22));
  for (const x of [-0.2, 0.2]) for (const z of [-0.2, 0.2]) result.add(kit.limb([x, 0, z], [x, 0.44, z], 0.014));
  return result;
}

function table(kit: Kit, width: number, depth: number): THREE.Group {
  const result = new THREE.Group();
  result.add(at(kit.box(width, 0.04, depth), 0, 0.9, 0), at(kit.box(width - 0.06, 0.5, depth - 0.06), 0, 0.63, 0));
  for (const x of [-1, 1]) for (const z of [-1, 1]) result.add(kit.limb([x * (width / 2 - 0.08), 0, z * (depth / 2 - 0.08)], [x * (width / 2 - 0.08), 0.4, z * (depth / 2 - 0.08)], 0.018));
  return result;
}

/** Cadeiras do tempo, guarda-sol e o cooler aberto com o gelo da patrocinadora. */
export function createBench(kit: Kit, position: THREE.Vector3Tuple, art: SponsorArt): THREE.Group {
  // As cadeiras ficam de frente para quem chega (a câmera), com a toalha no encosto de uma delas.
  const towel = at(kit.box(0.4, 0.3, 0.05, kit.sun, false), -0.55, 0.92, 0.565);
  const chairs = group([0, 0, 0], towel);
  for (const x of [-1.2, -0.55]) {
    const seat = at(chair(kit), x, 0, 0.3);
    seat.rotation.y = Math.PI;
    chairs.add(seat);
  }

  const parasol = new THREE.Group();
  parasol.add(kit.limb([0, 0, 0], [0, 2.3, 0], 0.02), at(kit.solid(new THREE.ConeGeometry(1.35, 0.42, 8)), 0, 2.42, 0));
  parasol.position.set(-0.9, 0, 0.95);

  const cooler = new THREE.Group();
  const ice = kit.tone(0xe2f1fa, { transparent: true, opacity: 0.86, roughness: 0.15 });
  const bottle = kit.tone(0xbcdcf0, { transparent: true, opacity: 0.8, roughness: 0.2 });
  cooler.add(at(kit.box(0.72, 0.4, 0.44, kit.ocean), 0, 0.2, 0));
  cooler.add(at(kit.box(0.72, 0.05, 0.03), 0, 0.42, 0.205), at(kit.box(0.72, 0.05, 0.03), 0, 0.42, -0.205));
  cooler.add(at(kit.box(0.03, 0.05, 0.44), 0.345, 0.42, 0), at(kit.box(0.03, 0.05, 0.44), -0.345, 0.42, 0));
  const lid = at(kit.box(0.72, 0.045, 0.44, kit.ocean), 0, 0.6, 0.34);
  lid.rotation.x = -1.15;
  cooler.add(lid);
  for (let i = 0; i < 46; i++) {
    const cube = at(kit.box(0.055, 0.055, 0.055, ice, false), (Math.random() - 0.5) * 0.6, 0.41 + Math.random() * 0.07, (Math.random() - 0.5) * 0.33);
    cube.rotation.set(Math.random() * 3, Math.random() * 3, Math.random() * 3);
    cooler.add(cube);
  }
  for (const [x, z, tilt] of [[-0.2, 0.05, 0.3], [0.05, -0.06, -0.25], [0.24, 0.07, 0.2]] as const) {
    const body = at(kit.cyl(0.03, 0.032, 0.2, bottle, 12, false), x, 0.52, z);
    body.rotation.z = tilt;
    body.add(at(kit.cyl(0.014, 0.014, 0.03, kit.ocean, 10, false), 0, 0.115, 0));
    cooler.add(body);
  }
  const logo = at(kit.picture(art.ice, 0.24), 0, 0.21, -0.23);
  logo.rotation.y = Math.PI;
  const plate = at(kit.box(0.56, 0.3, 0.008, kit.paper, false), 0, 0.21, -0.221);
  cooler.add(plate, logo);
  cooler.position.set(0.5, 0, -0.5);
  cooler.rotation.y = 0.18;

  return group(position, chairs, parasol, cooler);
}

/** Mesa de frutas dos atletas. */
export function createFruitTable(kit: Kit, position: THREE.Vector3Tuple): THREE.Group {
  const result = group(position, table(kit, 2.3, 0.85));
  const orange = kit.tone(0xf0913f);
  const red = kit.tone(0xd9584b);
  const yellow = kit.tone(0xe8c552);
  const green = kit.tone(0x5f8f58);
  const grape = kit.tone(0x5a2f6b);
  const top = 0.92;

  const bowl = (x: number, z: number, fruit: THREE.Material, count: number): void => {
    result.add(at(kit.cyl(0.22, 0.13, 0.1), x, top + 0.05, z));
    for (let i = 0; i < count; i++) {
      const angle = (i / count) * Math.PI * 2;
      const ring = i < count - 2 ? 0.11 : 0.03;
      result.add(at(kit.ball(0.045, fruit), x + Math.cos(angle) * ring, top + (i < count - 2 ? 0.13 : 0.19), z + Math.sin(angle) * ring));
    }
  };
  bowl(-0.75, 0.05, orange, 9);
  bowl(0.1, 0.12, red, 9);

  for (let i = 0; i < 4; i++) {
    const banana = new THREE.Mesh(new THREE.TorusGeometry(0.11, 0.02, 8, 14, Math.PI * 0.62), yellow);
    banana.position.set(-0.32 + i * 0.035, top + 0.03, -0.2 - i * 0.012);
    banana.rotation.set(Math.PI / 2, 0, 0.5 + i * 0.12);
    result.add(banana);
  }
  for (let i = 0; i < 3; i++) {
    const slice = new THREE.Group();
    slice.add(new THREE.Mesh(new THREE.CylinderGeometry(0.17, 0.17, 0.04, 20, 1, false, 0, Math.PI), red));
    slice.add(new THREE.Mesh(new THREE.CylinderGeometry(0.185, 0.185, 0.038, 20, 1, false, 0, Math.PI), green));
    slice.position.set(0.62 + i * 0.09, top + 0.02, -0.15);
    slice.rotation.set(0, 0, Math.PI / 2);
    slice.rotation.y = 0.25;
    result.add(slice);
  }
  result.add(at(kit.cyl(0.075, 0.085, 0.2, yellow, 10, true), 0.9, top + 0.1, 0.2), at(kit.solid(new THREE.ConeGeometry(0.07, 0.2, 6), green), 0.9, top + 0.3, 0.2));
  for (let i = 0; i < 16; i++) {
    result.add(at(kit.ball(0.022, grape), -0.3 + (i % 4) * 0.035 + Math.random() * 0.01, top + 0.03 + Math.floor(i / 8) * 0.03, 0.22 + Math.floor((i % 8) / 4) * 0.035));
  }
  return result;
}

/** Máquina de açaí da Fast Açaí, com o balcão dos copos. A frente fica para o lado da quadra. */
export function createAcaiMachine(kit: Kit, position: THREE.Vector3Tuple, art: SponsorArt): THREE.Group {
  const purple = kit.tone(ACAI_PURPLE);
  const cup = (x: number, y: number, z: number, full: boolean): THREE.Object3D => {
    const result = at(kit.cyl(0.045, 0.034, 0.1, kit.paper, 14), x, y + 0.05, z);
    if (full) result.add(at(kit.cyl(0.043, 0.043, 0.012, purple, 14, false), 0, 0.05, 0));
    return result;
  };

  const machine = new THREE.Group();
  machine.add(at(kit.box(0.76, 1.56, 0.7), 0, 0.78, 0), at(kit.box(0.82, 0.34, 0.74, purple), 0, 1.73, 0));
  machine.add(at(kit.picture(art.acai, 0.28), 0, 1.73, 0.376));
  machine.add(at(kit.box(0.56, 0.46, 0.02, kit.ocean), 0, 1.2, 0.352), at(kit.box(0.6, 0.03, 0.22), 0, 0.76, 0.44));
  for (const x of [-0.14, 0.14]) {
    machine.add(at(kit.cyl(0.03, 0.022, 0.1, kit.silver, 12, false), x, 0.99, 0.4));
    machine.add(kit.limb([x, 1.08, 0.37], [x, 1.16, 0.47], 0.012, kit.sun));
  }
  machine.add(cup(-0.14, 0.775, 0.42, true));

  const counter = new THREE.Group();
  counter.add(at(kit.box(0.95, 0.92, 0.62), 0, 0.46, 0));
  for (let i = 0; i < 5; i++) counter.add(at(kit.cyl(0.045, 0.034, 0.1, kit.paper, 14), -0.3, 0.92 + 0.05 + i * 0.022, 0.05));
  counter.add(cup(0.0, 0.92, 0.12, true), cup(0.14, 0.92, 0.02, true), cup(0.28, 0.92, 0.14, true));
  counter.position.set(1.0, 0, 0.02);

  const result = group(position, machine, counter);
  result.rotation.y = Math.PI / 2;
  return result;
}

function medal(kit: Kit, x: number, ribbon: THREE.Material, metal: THREE.Material): THREE.Group {
  const result = new THREE.Group();
  result.add(at(kit.box(0.035, 0.24, 0.004, ribbon, false), 0, -0.12, 0));
  const disc = at(kit.cyl(0.05, 0.05, 0.008, metal, 28, false), 0, -0.28, 0);
  disc.rotation.x = Math.PI / 2;
  result.add(disc);
  result.position.set(x, 1.5, 0.75);
  return result;
}

/** Pódio, medalhas penduradas e os anéis de campeão na caixa aberta. */
export function createPrizes(kit: Kit, position: THREE.Vector3Tuple): THREE.Group {
  const result = group(position);
  const steps: readonly (readonly [number, number, string])[] = [
    [0, 0.7, '1'],
    [-1.02, 0.5, '2'],
    [1.02, 0.35, '3'],
  ];
  for (const [x, height, place] of steps) {
    result.add(at(kit.box(1, height, 0.8), x, height / 2, 0));
    const number = kit.drawing(0.3, 0.3, 128, (ctx, w, h) => {
      ctx.font = `700 ${h * 0.8}px "Space Grotesk", system-ui, sans-serif`;
      ctx.textAlign = 'center';
      ctx.textBaseline = 'middle';
      ctx.fillStyle = place === '1' ? '#ff6a2b' : '#15161a';
      ctx.fillText(place, w / 2, h * 0.55);
    });
    result.add(at(number, x, height / 2, 0.405));
  }

  result.add(kit.limb([-0.62, 0, 0.75], [-0.62, 1.5, 0.75], 0.014), kit.limb([0.12, 0, 0.75], [0.12, 1.5, 0.75], 0.014), kit.limb([-0.62, 1.5, 0.75], [0.12, 1.5, 0.75], 0.012));
  result.add(
    medal(kit, -0.47, kit.sun, kit.tone(0xd9a441, { metalness: 1, roughness: 0.3 })),
    medal(kit, -0.25, kit.ocean, kit.silver),
    medal(kit, -0.03, kit.paper, kit.tone(0xb0764a, { metalness: 1, roughness: 0.35 })),
  );

  const plinth = group([-0.9, 0, 1.2], at(kit.cyl(0.17, 0.17, 1.0, kit.paper, 28), 0, 0.5, 0));
  plinth.add(at(kit.box(0.2, 0.05, 0.15, kit.ocean), 0, 1.025, 0));
  const lid = at(kit.box(0.2, 0.015, 0.15, kit.ocean), 0, 1.1, -0.095);
  lid.rotation.x = 1.25;
  plinth.add(lid);
  const gem = kit.tone(0xffffff, { emissive: 0xffffff, emissiveIntensity: 0.6, roughness: 0.05 });
  for (const x of [-0.048, 0.048]) {
    const band = new THREE.Mesh(new THREE.TorusGeometry(0.026, 0.0065, 14, 40), kit.silver);
    band.position.set(x, 1.078, 0.005);
    band.rotation.y = x < 0 ? 0.5 : -0.5;
    band.add(at(new THREE.Mesh(new THREE.OctahedronGeometry(0.011, 0), gem), 0, 0.033, 0));
    plinth.add(band);
  }
  result.add(plinth);
  result.rotation.y = Math.PI / 2;
  return result;
}

/** Faísca redonda: sem isto cada ponto sai como um quadrado. */
function sparkDot(): THREE.CanvasTexture {
  const canvas = document.createElement('canvas');
  canvas.width = canvas.height = 32;
  const ctx = canvas.getContext('2d');
  if (ctx) {
    ctx.fillStyle = '#fff';
    ctx.beginPath();
    ctx.arc(16, 16, 14, 0, Math.PI * 2);
    ctx.fill();
  }
  return new THREE.CanvasTexture(canvas);
}

export interface Stage {
  readonly root: THREE.Group;
  /** Anima as faíscas (`time` em segundos); com `on` falso elas somem. */
  update(time: number, on: boolean): void;
}

const SPARKS_PER_FOUNTAIN = 150;
const SPARK_LIFE = 1.4;

/** Palco do show ao vivo, com as duas fontes de faísca da entrada das finais. */
export function createStage(kit: Kit, position: THREE.Vector3Tuple, calm: boolean): Stage {
  const root = group(position);
  root.add(at(kit.box(7, 0.6, 4), 0, 0.3, 0.5), at(kit.box(6.6, 3.3, 0.06), 0, 2.45, 2.4), at(kit.box(6.6, 0.5, 0.07, kit.ocean), 0, 3.6, 2.36));
  for (const x of [-3.35, 3.35]) {
    for (const z of [-1.35, 2.35]) root.add(at(kit.box(0.14, 3.9, 0.14), x, 2.55, z));
    root.add(at(kit.box(0.14, 0.14, 3.84), x, 4.5, 0.5));
    root.add(at(kit.box(0.62, 0.9, 0.5, kit.ocean), x * 0.86, 1.05, -1.0), at(kit.box(0.62, 0.9, 0.5, kit.ocean), x * 0.86, 1.97, -1.0));
  }
  root.add(at(kit.box(6.84, 0.14, 0.14), 0, 4.5, -1.35), at(kit.box(6.84, 0.14, 0.14), 0, 4.5, 2.35));

  const beam = new THREE.MeshBasicMaterial({ color: 0xff6a2b, transparent: true, opacity: 0.06, depthWrite: false, side: THREE.DoubleSide });
  for (let i = 0; i < 5; i++) {
    const x = -2.4 + i * 1.2;
    root.add(at(kit.cyl(0.09, 0.12, 0.2, kit.ocean, 12), x, 4.34, -1.35));
    root.add(at(new THREE.Mesh(new THREE.ConeGeometry(0.75, 3.6, 20, 1, true), beam), x, 2.44, -1.0));
  }

  // O dueto: dois microfones, dois bancos e um teclado.
  for (const x of [-0.7, 0.7]) {
    root.add(kit.limb([x, 0.6, -0.5], [x, 2.02, -0.5], 0.014), at(kit.ball(0.04, kit.ocean), x, 2.08, -0.52));
    root.add(at(kit.cyl(0.17, 0.17, 0.05), x, 1.3, 0), kit.limb([x, 0.6, 0], [x, 1.28, 0], 0.02));
  }
  root.add(at(kit.box(1.1, 0.07, 0.34, kit.ocean), -1.75, 1.52, -0.1), kit.limb([-2.2, 0.6, -0.1], [-1.3, 1.48, -0.1], 0.014), kit.limb([-1.3, 0.6, -0.1], [-2.2, 1.48, -0.1], 0.014));

  const fountains: readonly THREE.Vector3Tuple[] = [
    [-2.6, 0, -1.9],
    [2.6, 0, -1.9],
  ];
  const count = SPARKS_PER_FOUNTAIN * fountains.length;
  const positions = new Float32Array(count * 3);
  const seeds = Array.from({ length: count }, () => ({ phase: Math.random(), angle: Math.random() * Math.PI * 2, spread: Math.random() * 0.5, lift: 3.6 + Math.random() * 1.6 }));
  const geometry = new THREE.BufferGeometry();
  geometry.setAttribute('position', new THREE.BufferAttribute(positions, 3));
  const sparks = new THREE.Points(geometry, new THREE.PointsMaterial({ color: 0xff6a2b, size: 0.045, map: sparkDot(), alphaTest: 0.4, transparent: true, depthWrite: false }));
  for (const [x, , z] of fountains) root.add(at(kit.cyl(0.07, 0.09, 0.26, kit.ocean, 12), x, 0.13, z));
  root.add(sparks);

  const update = (time: number): void => {
    for (let i = 0; i < count; i++) {
      const seed = seeds[i];
      const [x, , z] = fountains[Math.floor(i / SPARKS_PER_FOUNTAIN)];
      const age = ((time / SPARK_LIFE + seed.phase) % 1) * SPARK_LIFE;
      positions[i * 3] = x + Math.cos(seed.angle) * seed.spread * age;
      positions[i * 3 + 1] = 0.26 + seed.lift * age - 2.6 * age * age;
      positions[i * 3 + 2] = z + Math.sin(seed.angle) * seed.spread * age;
    }
    geometry.attributes['position'].needsUpdate = true;
  };
  update(calm ? 0.6 : 0);

  return {
    root,
    update: (time, on) => {
      sparks.visible = on;
      if (on && !calm) update(time);
    },
  };
}

function jersey(kit: Kit): THREE.Mesh {
  return kit.drawing(0.62, 0.78, 512, (ctx, w, h) => {
    ctx.beginPath();
    ctx.moveTo(w * 0.24, h * 0.03);
    ctx.quadraticCurveTo(w * 0.5, h * 0.2, w * 0.76, h * 0.03);
    ctx.lineTo(w * 0.9, h * 0.06);
    ctx.quadraticCurveTo(w * 0.8, h * 0.3, w * 0.94, h * 0.42);
    ctx.lineTo(w * 0.94, h * 0.97);
    ctx.lineTo(w * 0.06, h * 0.97);
    ctx.lineTo(w * 0.06, h * 0.42);
    ctx.quadraticCurveTo(w * 0.2, h * 0.3, w * 0.1, h * 0.06);
    ctx.closePath();
    ctx.fillStyle = '#1e2a3a';
    ctx.fill();
    ctx.lineWidth = w * 0.022;
    ctx.strokeStyle = '#ff6a2b';
    ctx.stroke();
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.fillStyle = '#f4f1ec';
    ctx.font = `700 ${h * 0.065}px "Space Mono", ui-monospace, monospace`;
    ctx.fillText('SEU NOME', w / 2, h * 0.36);
    ctx.font = `700 ${h * 0.34}px "Space Grotesk", system-ui, sans-serif`;
    ctx.fillText('10', w / 2, h * 0.64);
  });
}

/** Mesa do kit e dos brindes: uniforme com nome e número, toalha, Carbogel, tubo de açaí e presentes. */
export function createGifts(kit: Kit, position: THREE.Vector3Tuple, art: SponsorArt): THREE.Group {
  const result = group(position, table(kit, 2.4, 0.85));
  const top = 0.92;

  const present = (x: number, z: number, size: number, turn: number): void => {
    const box = at(kit.box(size, size, size), x, top + size / 2, z);
    box.rotation.y = turn;
    box.add(kit.box(size * 1.02, size * 1.02, size * 0.16, kit.sun, false), kit.box(size * 0.16, size * 1.02, size * 1.02, kit.sun, false));
    result.add(box);
  };
  present(-0.75, 0.05, 0.26, 0.3);
  present(-0.42, -0.16, 0.17, -0.2);
  present(-1.0, -0.2, 0.14, 0.6);

  for (let i = 0; i < 3; i++) result.add(at(kit.box(0.34, 0.045, 0.24), -0.05, top + 0.024 + i * 0.047, 0.08));
  result.add(at(kit.box(0.34, 0.047, 0.05, kit.sun, false), -0.05, top + 0.118, 0.0));

  for (let i = 0; i < 4; i++) {
    const sachet = at(kit.box(0.05, 0.11, 0.012, kit.sun), 0.3 + i * 0.07, top + 0.055, -0.18);
    sachet.rotation.x = 0.18;
    result.add(sachet);
  }
  const tube = at(kit.picture(art.acaiTube, 0.34), 0.72, top + 0.17, -0.1);
  tube.rotation.y = Math.PI;
  result.add(tube);

  const bag = at(kit.box(0.34, 0.38, 0.12, kit.ocean), 0.5, top + 0.19, 0.2);
  const handle = new THREE.Mesh(new THREE.TorusGeometry(0.08, 0.008, 6, 16, Math.PI), kit.ocean);
  handle.position.y = 0.19;
  bag.add(handle);
  result.add(bag);

  const shirt = at(jersey(kit), 1.05, 1.52, 0.25);
  shirt.rotation.y = Math.PI;
  result.add(shirt, kit.limb([1.05, 0, 0.27], [1.05, 1.9, 0.27], 0.016), kit.limb([0.8, 1.9, 0.27], [1.3, 1.9, 0.27], 0.012));
  return result;
}
