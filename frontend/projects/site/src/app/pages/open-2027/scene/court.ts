import * as THREE from 'three';
import { Kit, SAND, at, group } from './kit';

/** A quadra central com as medidas oficiais, as silhuetas dos atletas, a arbitragem e o chão de areia. */

const HALF_LENGTH = 8;
const HALF_WIDTH = 4;
const TAPE = 0.05;
const NET_TOP = 2.43;
const NET_HEIGHT = 1;
const NET_LENGTH = 8.5;
const ANTENNA = 1.8;
const POST_Z = 5;

export interface Court {
  readonly root: THREE.Group;
  /** Camadas que se separam na parada da anatomia. */
  readonly lines: THREE.Group;
  readonly net: THREE.Group;
  readonly antennas: THREE.Group;
}

function netMesh(): THREE.Mesh {
  const canvas = document.createElement('canvas');
  canvas.width = 1024;
  canvas.height = 128;
  const ctx = canvas.getContext('2d');
  if (ctx) {
    ctx.strokeStyle = 'rgba(21, 22, 26, 0.55)';
    ctx.lineWidth = 1.5;
    const cell = 128 / 10;
    for (let x = 0; x <= 1024; x += cell) {
      ctx.beginPath();
      ctx.moveTo(x, 0);
      ctx.lineTo(x, 128);
      ctx.stroke();
    }
    for (let y = 0; y <= 128; y += cell) {
      ctx.beginPath();
      ctx.moveTo(0, y);
      ctx.lineTo(1024, y);
      ctx.stroke();
    }
  }
  const texture = new THREE.CanvasTexture(canvas);
  texture.anisotropy = 4;
  const material = new THREE.MeshBasicMaterial({ map: texture, transparent: true, side: THREE.DoubleSide, depthWrite: false });
  const mesh = new THREE.Mesh(new THREE.PlaneGeometry(NET_LENGTH, NET_HEIGHT), material);
  mesh.rotation.y = Math.PI / 2;
  return mesh;
}

function courtLines(kit: Kit): THREE.Group {
  const lines = new THREE.Group();
  for (const z of [-HALF_WIDTH, HALF_WIDTH]) lines.add(at(kit.box(HALF_LENGTH * 2 + TAPE, 0.012, TAPE, kit.ocean, false), 0, 0.012, z));
  for (const x of [-HALF_LENGTH, HALF_LENGTH]) lines.add(at(kit.box(TAPE, 0.012, HALF_WIDTH * 2 + TAPE, kit.ocean, false), x, 0.012, 0));
  return lines;
}

function netGroup(kit: Kit): THREE.Group {
  const net = new THREE.Group();
  net.add(at(netMesh(), 0, NET_TOP - NET_HEIGHT / 2, 0));
  net.add(at(kit.box(0.025, 0.07, NET_LENGTH, kit.ocean, false), 0, NET_TOP - 0.035, 0));
  net.add(at(kit.box(0.025, 0.05, NET_LENGTH, kit.ocean, false), 0, NET_TOP - NET_HEIGHT + 0.025, 0));
  for (const z of [-POST_Z, POST_Z]) {
    net.add(at(kit.cyl(0.05, 0.05, 2.55, kit.ocean, 12, false), 0, 1.275, z));
    net.add(at(kit.cyl(0.13, 0.13, 1.7, kit.paper, 16), 0, 0.85, z));
  }
  return net;
}

export function createCourt(kit: Kit): Court {
  const lines = courtLines(kit);
  const net = netGroup(kit);
  const antennas = new THREE.Group();
  for (const z of [-HALF_WIDTH, HALF_WIDTH]) {
    antennas.add(at(kit.cyl(0.01, 0.01, ANTENNA, kit.sun, 8, false), 0, NET_TOP + 0.8 - ANTENNA / 2, z));
    net.add(at(kit.box(0.03, NET_HEIGHT, 0.05, kit.paper, false), 0, NET_TOP - NET_HEIGHT / 2, z));
  }
  const root = new THREE.Group();
  root.add(lines, net, antennas);
  return { root, lines, net, antennas };
}

export interface Plan {
  readonly root: THREE.Group;
  /** 0 a 1: quanto as cotas aparecem. */
  setOpacity(value: number): void;
}

/** Cotas da vista aérea, deitadas na areia como em planta técnica: comprimento, largura e altura da rede. */
export function createPlan(kit: Kit): Plan {
  const ink = new THREE.MeshBasicMaterial({ color: 0x15161a, transparent: true, opacity: 0 });
  const materials: THREE.Material[] = [ink];
  const root = new THREE.Group();
  const bar = (w: number, d: number, x: number, z: number): void => {
    root.add(at(new THREE.Mesh(new THREE.BoxGeometry(w, 0.004, d), ink), x, 0.03, z));
  };
  const text = (value: string, width: number, x: number, z: number, turn: number): void => {
    const plate = kit.drawing(width, 0.9, 640, (ctx, w, h) => {
      ctx.font = `400 ${h * 0.46}px "Space Mono", ui-monospace, monospace`;
      ctx.textAlign = 'center';
      ctx.textBaseline = 'middle';
      ctx.fillStyle = '#15161a';
      ctx.fillText(value, w / 2, h / 2);
    });
    const material = plate.material as THREE.MeshBasicMaterial;
    material.opacity = 0;
    materials.push(material);
    plate.rotation.set(-Math.PI / 2, 0, turn);
    root.add(at(plate, x, 0.03, z));
  };

  const long = HALF_WIDTH + 1.6;
  bar(HALF_LENGTH * 2, 0.06, 0, long);
  for (const x of [-HALF_LENGTH, HALF_LENGTH]) bar(0.06, 0.6, x, long);
  text('16 m', 4, -4, long - 0.6, 0);

  const short = HALF_LENGTH + 0.9;
  bar(0.06, HALF_WIDTH * 2, short, 0);
  for (const z of [-HALF_WIDTH, HALF_WIDTH]) bar(0.6, 0.06, short, z);
  text('8 m', 3.2, short + 0.7, 0, Math.PI / 2);

  text('REDE 2,43 m · 2,24 m', 11, -5.4, -(HALF_WIDTH + 0.95), 0);
  root.visible = false;

  return {
    root,
    setOpacity: (value) => {
      root.visible = value > 0.01;
      for (const material of materials) material.opacity = value;
    },
  };
}

/** As outras quadras de jogo e a de aquecimento, só em traço, para a arena não parecer vazia. */
export function createSideCourts(kit: Kit): THREE.Group {
  const root = new THREE.Group();
  const spots: readonly THREE.Vector3Tuple[] = [
    [-20, 0, -21],
    [2, 0, -21],
    [24, 0, -21],
    [27, 0, 2],
  ];
  for (const spot of spots) root.add(group(spot, courtLines(kit), netGroup(kit)));
  return root;
}

export function createGround(): THREE.Mesh {
  const canvas = document.createElement('canvas');
  canvas.width = 512;
  canvas.height = 512;
  const ctx = canvas.getContext('2d');
  if (ctx) {
    ctx.fillStyle = '#efe9dd';
    ctx.fillRect(0, 0, 512, 512);
    for (let i = 0; i < 9000; i++) {
      const dark = Math.random() < 0.6;
      ctx.fillStyle = dark ? `rgba(120, 100, 70, ${Math.random() * 0.1})` : `rgba(255, 255, 255, ${Math.random() * 0.35})`;
      ctx.fillRect(Math.random() * 512, Math.random() * 512, 1 + Math.random() * 1.6, 1 + Math.random() * 1.6);
    }
  }
  const texture = new THREE.CanvasTexture(canvas);
  texture.colorSpace = THREE.SRGBColorSpace;
  texture.wrapS = texture.wrapT = THREE.RepeatWrapping;
  texture.repeat.set(90, 90);
  const ground = new THREE.Mesh(new THREE.CircleGeometry(160, 48), new THREE.MeshStandardMaterial({ color: SAND, map: texture, roughness: 1 }));
  ground.rotation.x = -Math.PI / 2;
  return ground;
}

/** Sombra de contato da bola: um borrão que cresce e some conforme ela sobe. */
export function createBlobShadow(): THREE.Mesh {
  const canvas = document.createElement('canvas');
  canvas.width = canvas.height = 128;
  const ctx = canvas.getContext('2d');
  if (ctx) {
    const gradient = ctx.createRadialGradient(64, 64, 0, 64, 64, 64);
    gradient.addColorStop(0, 'rgba(21, 22, 26, 0.5)');
    gradient.addColorStop(1, 'rgba(21, 22, 26, 0)');
    ctx.fillStyle = gradient;
    ctx.fillRect(0, 0, 128, 128);
  }
  const material = new THREE.MeshBasicMaterial({ map: new THREE.CanvasTexture(canvas), transparent: true, depthWrite: false });
  const shadow = new THREE.Mesh(new THREE.PlaneGeometry(1, 1), material);
  shadow.rotation.x = -Math.PI / 2;
  return shadow;
}

type Point = THREE.Vector3Tuple;

interface Pose {
  readonly head: Point;
  readonly neck: Point;
  readonly hips: Point;
  /** Cada membro: ombro ou quadril, cotovelo ou joelho, mão ou pé. */
  readonly limbs: readonly (readonly [Point, Point, Point])[];
}

function figure(kit: Kit, material: THREE.Material, pose: Pose): THREE.Group {
  const body = new THREE.Group();
  body.add(at(kit.ball(0.115, material), ...pose.head));
  body.add(kit.limb(pose.hips, pose.neck, 0.15, material));
  for (const [root, joint, tip] of pose.limbs) {
    body.add(kit.limb(root, joint, 0.055, material), kit.limb(joint, tip, 0.048, material));
  }
  return body;
}

/** Duas silhuetas: o bloqueio subindo na rede e a defesa baixa no fundo. O material controla o surgimento. */
export function createAthletes(kit: Kit): { readonly root: THREE.Group; readonly material: THREE.MeshStandardMaterial } {
  const material = kit.tone(0x1e2a3a, { transparent: true, opacity: 0, roughness: 0.9 });
  const blocker = figure(kit, material, {
    head: [0.5, 2.1, 0.9],
    neck: [0.52, 1.86, 0.9],
    hips: [0.6, 1.32, 0.9],
    limbs: [
      [[0.5, 1.84, 1.1], [0.42, 2.28, 1.08], [0.3, 2.72, 1.02]],
      [[0.5, 1.84, 0.7], [0.42, 2.28, 0.72], [0.3, 2.72, 0.78]],
      [[0.6, 1.3, 1.0], [0.66, 0.86, 1.02], [0.74, 0.4, 1.02]],
      [[0.6, 1.3, 0.8], [0.66, 0.86, 0.78], [0.74, 0.4, 0.78]],
    ],
  });
  const defender = figure(kit, material, {
    head: [4.28, 1.34, -1.1],
    neck: [4.38, 1.14, -1.1],
    hips: [4.72, 0.78, -1.1],
    limbs: [
      [[4.36, 1.12, -0.9], [4.12, 0.94, -1.0], [3.9, 0.9, -1.08]],
      [[4.36, 1.12, -1.3], [4.12, 0.94, -1.2], [3.9, 0.9, -1.12]],
      [[4.72, 0.76, -0.9], [4.36, 0.56, -0.78], [4.52, 0.06, -0.7]],
      [[4.72, 0.76, -1.3], [4.36, 0.56, -1.42], [4.52, 0.06, -1.5]],
    ],
  });
  const root = new THREE.Group();
  root.add(blocker, defender);
  return { root, material };
}

/** Cadeira alta do árbitro ao lado do poste e o placar eletrônico da quadra. */
export function createReferee(kit: Kit, position: THREE.Vector3Tuple): THREE.Group {
  const stand = new THREE.Group();
  const deck = 1.05;
  for (const x of [-1, 1]) {
    for (const z of [-1, 1]) stand.add(kit.limb([x * 0.42, 0, z * 0.4], [x * 0.3, deck, z * 0.3], 0.025));
    stand.add(kit.limb([x * 0.3, deck, -0.3], [x * 0.3, deck + 1.05, -0.3], 0.02));
  }
  for (let step = 1; step <= 3; step++) {
    const y = (deck * step) / 4;
    const spread = 0.42 - (0.12 * step) / 4;
    stand.add(kit.limb([-spread, y, -0.4 + (0.1 * step) / 4], [spread, y, -0.4 + (0.1 * step) / 4], 0.016));
  }
  stand.add(at(kit.box(0.7, 0.05, 0.7), 0, deck, 0));
  stand.add(kit.limb([-0.3, deck + 1.05, -0.3], [0.3, deck + 1.05, -0.3], 0.02));
  stand.add(
    figure(kit, kit.ocean, {
      head: [0, deck + 1.62, 0],
      neck: [0, deck + 1.4, 0],
      hips: [0, deck + 0.88, 0],
      limbs: [
        [[-0.2, deck + 1.38, 0], [-0.3, deck + 1.1, 0.06], [-0.26, deck + 0.9, 0.2]],
        [[0.2, deck + 1.38, 0], [0.42, deck + 1.42, 0.1], [0.66, deck + 1.56, 0.2]],
        [[-0.1, deck + 0.86, 0], [-0.11, deck + 0.45, 0], [-0.12, deck + 0.04, 0]],
        [[0.1, deck + 0.86, 0], [0.11, deck + 0.45, 0], [0.12, deck + 0.04, 0]],
      ],
    }),
  );

  const board = new THREE.Group();
  board.add(kit.limb([0, 0, 0], [0, 1.3, 0], 0.025), at(kit.box(1.5, 0.86, 0.06, kit.ocean), 0, 1.72, 0));
  const face = kit.drawing(1.4, 0.76, 700, (ctx, w, h) => {
    ctx.fillStyle = '#15161a';
    ctx.fillRect(0, 0, w, h);
    ctx.textBaseline = 'middle';
    ctx.textAlign = 'center';
    ctx.font = `700 ${h * 0.52}px "Space Mono", ui-monospace, monospace`;
    ctx.fillStyle = '#f4f1ec';
    ctx.fillText('20', w * 0.25, h * 0.56);
    ctx.fillStyle = '#ff6a2b';
    ctx.fillText('19', w * 0.75, h * 0.56);
    ctx.fillStyle = 'rgba(244, 241, 236, 0.6)';
    ctx.font = `400 ${h * 0.08}px "Space Mono", ui-monospace, monospace`;
    ctx.fillText('SET 1  ·  QUADRA CENTRAL', w / 2, h * 0.13);
  });
  face.rotation.y = Math.PI;
  board.add(at(face, 0, 1.72, -0.035));
  board.position.set(-1.7, 0, -0.5);

  return group(position, stand, board);
}
