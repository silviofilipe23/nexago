import * as THREE from 'three';

/**
 * Peças de montagem da cena: tudo na arena é maquete (volume escuro com as arestas riscadas em
 * claro, como desenho técnico à noite). Cor de verdade só na bola e em poucos detalhes.
 */

export const INK = 0xf4f4f5;
export const PAPER = 0x1b1b1f;
export const OCEAN = 0x34343b;
export const SUN = 0xff6a1a;
export const SAND = 0xe6cfa4;
export const BACKDROP = 0x050505;

export class Kit {
  readonly paper = new THREE.MeshStandardMaterial({ color: PAPER, roughness: 0.95 });
  readonly ocean = new THREE.MeshStandardMaterial({ color: OCEAN, roughness: 0.85 });
  readonly sun = new THREE.MeshStandardMaterial({ color: SUN, roughness: 0.7 });
  /** Areia: linhas da quadra, rede e silhuetas. */
  readonly sand = new THREE.MeshStandardMaterial({ color: SAND, roughness: 0.9 });
  readonly silver = new THREE.MeshStandardMaterial({ color: 0xdfe2e6, roughness: 0.22, metalness: 1 });
  readonly ink = new THREE.LineBasicMaterial({ color: INK, transparent: true, opacity: 0.34 });
  private readonly loader = new THREE.TextureLoader();

  /** Material liso de uma cor fora da paleta base (frutas, açaí, medalhas). */
  tone(color: number, extra: THREE.MeshStandardMaterialParameters = {}): THREE.MeshStandardMaterial {
    return new THREE.MeshStandardMaterial({ color, roughness: 0.8, ...extra });
  }

  /** Malha com as arestas riscadas por cima. */
  solid(geometry: THREE.BufferGeometry, material: THREE.Material = this.paper, edges = true): THREE.Mesh {
    const mesh = new THREE.Mesh(geometry, material);
    if (edges) mesh.add(new THREE.LineSegments(new THREE.EdgesGeometry(geometry, 28), this.ink));
    return mesh;
  }

  box(w: number, h: number, d: number, material?: THREE.Material, edges = true): THREE.Mesh {
    return this.solid(new THREE.BoxGeometry(w, h, d), material, edges);
  }

  cyl(top: number, bottom: number, h: number, material?: THREE.Material, segments = 20, edges = true): THREE.Mesh {
    return this.solid(new THREE.CylinderGeometry(top, bottom, h, segments), material, edges);
  }

  ball(radius: number, material: THREE.Material): THREE.Mesh {
    return new THREE.Mesh(new THREE.SphereGeometry(radius, 16, 12), material);
  }

  /** Barra arredondada de um ponto a outro: pernas de cadeira, braços, treliça. */
  limb(from: THREE.Vector3Tuple, to: THREE.Vector3Tuple, radius: number, material: THREE.Material = this.ocean): THREE.Mesh {
    const start = new THREE.Vector3(...from);
    const end = new THREE.Vector3(...to);
    const length = start.distanceTo(end);
    const mesh = new THREE.Mesh(new THREE.CapsuleGeometry(radius, length, 3, 8), material);
    mesh.position.copy(start).add(end).multiplyScalar(0.5);
    mesh.quaternion.setFromUnitVectors(new THREE.Vector3(0, 1, 0), end.sub(start).normalize());
    return mesh;
  }

  /** Placa com uma imagem de `public/` (logo de patrocinador). `height` em metros; a largura segue a proporção. */
  picture(url: string, height: number): THREE.Mesh {
    const material = new THREE.MeshBasicMaterial({ transparent: true, opacity: 0 });
    const mesh = new THREE.Mesh(new THREE.PlaneGeometry(1, 1), material);
    mesh.scale.set(height, height, 1);
    this.loader.load(url, (texture) => {
      texture.colorSpace = THREE.SRGBColorSpace;
      const image = texture.image as { width: number; height: number };
      mesh.scale.set((height * image.width) / image.height, height, 1);
      material.map = texture;
      material.opacity = 1;
      material.needsUpdate = true;
    });
    return mesh;
  }

  /** Placa com um desenho feito em canvas (números do pódio, placar, regata). */
  drawing(w: number, h: number, pixels: number, draw: (ctx: CanvasRenderingContext2D, width: number, height: number) => void): THREE.Mesh {
    const canvas = document.createElement('canvas');
    canvas.width = pixels;
    canvas.height = Math.round((pixels * h) / w);
    const ctx = canvas.getContext('2d');
    if (ctx) draw(ctx, canvas.width, canvas.height);
    const texture = new THREE.CanvasTexture(canvas);
    texture.colorSpace = THREE.SRGBColorSpace;
    return new THREE.Mesh(new THREE.PlaneGeometry(w, h), new THREE.MeshBasicMaterial({ map: texture, transparent: true, side: THREE.DoubleSide }));
  }
}

/** Posiciona e devolve o próprio objeto, para montar peças em uma linha. */
export function at<T extends THREE.Object3D>(object: T, x: number, y: number, z: number): T {
  object.position.set(x, y, z);
  return object;
}

export function group(position: THREE.Vector3Tuple, ...children: THREE.Object3D[]): THREE.Group {
  const result = new THREE.Group();
  result.position.set(...position);
  if (children.length > 0) result.add(...children);
  return result;
}

/** Libera geometrias, materiais e texturas de tudo que está embaixo de `root`. */
export function disposeTree(root: THREE.Object3D): void {
  const materials = new Set<THREE.Material>();
  root.traverse((object) => {
    const item = object as Partial<THREE.Mesh>;
    item.geometry?.dispose();
    const material = item.material;
    if (Array.isArray(material)) material.forEach((entry) => materials.add(entry));
    else if (material) materials.add(material);
  });
  for (const material of materials) {
    for (const value of Object.values(material)) {
      if (value instanceof THREE.Texture) value.dispose();
    }
    material.dispose();
  }
}
