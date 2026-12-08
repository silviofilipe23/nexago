import * as THREE from 'three';
import { RoomEnvironment } from 'three/examples/jsm/environments/RoomEnvironment.js';
import { JOURNEY, PLACES, type StopNote, type Vec3, journeyState } from '../open-journey';
import { BALL_RADIUS, createBall } from './ball';
import { createAthletes, createBlobShadow, createCourt, createGround, createPlan, createReferee, createSideCourts, type Court, type Plan } from './court';
import { BACKDROP, Kit, disposeTree } from './kit';
import { type SponsorArt, type Stage, createAcaiMachine, createBench, createFruitTable, createGifts, createPrizes, createStage } from './places';

/**
 * Cena 3D da página do Open: a bola oficial e a arena em maquete. A página só informa a rolagem
 * (`setProgress`), o ponteiro e os botões do hero; a cena devolve, a cada quadro, onde as
 * legendas técnicas caem na tela (`onFrame`). Carregada sob demanda, fora do pacote inicial.
 */

export interface ScreenPoint {
  readonly x: number;
  readonly y: number;
  readonly visible: boolean;
}

export interface SceneFrame {
  /** Parada com a legenda na tela. */
  readonly stop: number;
  /** 0 a 1: quanto a legenda aparece. */
  readonly focus: number;
  /** Um ponto por nota da parada, na ordem dos dados. */
  readonly notes: readonly ScreenPoint[];
}

export interface OpenSceneOptions {
  readonly canvas: HTMLCanvasElement;
  /** Celular: menos pixels, textura menor, menos grãos. */
  readonly lite: boolean;
  /** `prefers-reduced-motion`: sem giro, sem faíscas, sem reação ao ponteiro; a câmera salta de parada em parada. */
  readonly calm: boolean;
  readonly art: SponsorArt;
  onFrame(frame: SceneFrame): void;
}

const FOV = 35;
const HERO_BALL_HEIGHT = 0.5;
const EXPLODE_LIFT = { lines: 1.4, net: 3.0, antennas: 4.7 } as const;
const AERIAL_SECONDS = 1.1;
const FOG_NEAR = 14;
const FOG_FAR = 80;
/** Parada do show: as faíscas só soltam perto dela. */
const SHOW_STOP = JOURNEY.findIndex((stop) => stop.id === 'show');
const SERVE_SECONDS = 1.5;

function vec(value: Vec3): THREE.Vector3 {
  return new THREE.Vector3(value[0], value[1], value[2]);
}

function ease(t: number): number {
  return t * t * (3 - 2 * t);
}

export class OpenScene {
  private readonly renderer: THREE.WebGLRenderer;
  private readonly scene = new THREE.Scene();
  private readonly camera = new THREE.PerspectiveCamera(FOV, 1, 0.02, 220);
  private readonly kit = new Kit();
  private readonly ball: THREE.Group;
  private readonly shadow: THREE.Mesh;
  private readonly court: Court;
  private readonly plan: Plan;
  private readonly athletes: THREE.MeshStandardMaterial;
  private readonly athletesRoot: THREE.Group;
  private readonly stage: Stage;
  private readonly fog = new THREE.Fog(BACKDROP, FOG_NEAR, FOG_FAR);
  private readonly clock = new THREE.Clock();
  private readonly pointer = new THREE.Vector2();
  private readonly pointerEased = new THREE.Vector2();
  private readonly cameraPosition = new THREE.Vector3();
  private readonly cameraTarget = new THREE.Vector3();
  private readonly projected = new THREE.Vector3();
  private readonly keys = JOURNEY.map((stop) => ({ ball: vec(stop.ball), camera: vec(stop.camera), look: vec(stop.look) }));

  private progress = 0;
  private spin = 0.45;
  private aerial = 0;
  private aerialTarget = 0;
  private serveStartedAt = -1;
  private frameHandle = 0;
  private running = false;
  private width = 1;
  private height = 1;

  constructor(private readonly options: OpenSceneOptions) {
    const { canvas, lite, calm, art } = options;
    this.renderer = new THREE.WebGLRenderer({ canvas, antialias: true, alpha: false, powerPreference: 'high-performance' });
    this.renderer.setPixelRatio(Math.min(window.devicePixelRatio, lite ? 1.5 : 2));
    this.renderer.setClearColor(BACKDROP);
    this.renderer.toneMapping = THREE.ACESFilmicToneMapping;
    this.renderer.toneMappingExposure = 1.12;

    const pmrem = new THREE.PMREMGenerator(this.renderer);
    const room = new RoomEnvironment();
    this.scene.environment = pmrem.fromScene(room, 0.04).texture;
    this.scene.environmentIntensity = 0.32;
    room.dispose();
    pmrem.dispose();
    this.scene.fog = this.fog;

    // Noite de refletor: uma luz quente de frente e um contraluz laranja, a cor da marca.
    const key = new THREE.DirectionalLight(0xfff1dc, 2.4);
    key.position.set(-6, 14, 9);
    const rim = new THREE.DirectionalLight(0xff6a1a, 2.2);
    rim.position.set(8, 5, -12);
    this.scene.add(key, rim, new THREE.HemisphereLight(0xffffff, 0x1a1512, 0.45));

    this.ball = createBall({ lite, anisotropy: this.renderer.capabilities.getMaxAnisotropy() });
    this.shadow = createBlobShadow();
    this.court = createCourt(this.kit);
    this.plan = createPlan(this.kit);
    const athletes = createAthletes(this.kit);
    this.athletes = athletes.material;
    this.athletesRoot = athletes.root;
    this.stage = createStage(this.kit, [...PLACES.stage], calm);

    this.scene.add(
      createGround(),
      this.court.root,
      this.plan.root,
      createSideCourts(this.kit),
      this.athletesRoot,
      createReferee(this.kit, [...PLACES.referee]),
      createBench(this.kit, [...PLACES.bench], art),
      createFruitTable(this.kit, [...PLACES.fruit]),
      createAcaiMachine(this.kit, [...PLACES.acai], art),
      createPrizes(this.kit, [...PLACES.prizes]),
      this.stage.root,
      createGifts(this.kit, [...PLACES.gifts], art),
      this.shadow,
      this.ball,
    );

    this.resize();
    this.render();
  }

  /** Rolagem do palco, de 0 (hero) a 1 (última parada). */
  setProgress(progress: number): void {
    this.progress = progress;
  }

  /** Ponteiro em coordenadas de -1 a 1 dentro do palco. */
  setPointer(x: number, y: number): void {
    this.pointer.set(x, y);
  }

  setAerial(on: boolean): void {
    this.aerialTarget = on ? 1 : 0;
  }

  /** O saque: a bola dispara para a frente e volta a seguir a rolagem. */
  serve(): void {
    this.serveStartedAt = this.clock.elapsedTime;
  }

  resize(): void {
    const canvas = this.options.canvas;
    this.width = Math.max(1, canvas.clientWidth);
    this.height = Math.max(1, canvas.clientHeight);
    this.renderer.setSize(this.width, this.height, false);
    this.camera.aspect = this.width / this.height;
    this.camera.updateProjectionMatrix();
    if (!this.running) this.render();
  }

  start(): void {
    if (this.running) return;
    this.running = true;
    this.clock.getDelta();
    const loop = (): void => {
      this.frameHandle = requestAnimationFrame(loop);
      this.render();
    };
    this.frameHandle = requestAnimationFrame(loop);
  }

  stop(): void {
    this.running = false;
    cancelAnimationFrame(this.frameHandle);
  }

  dispose(): void {
    this.stop();
    disposeTree(this.scene);
    this.scene.environment?.dispose();
    this.renderer.dispose();
  }

  private render(): void {
    const delta = Math.min(this.clock.getDelta(), 0.1);
    const time = this.clock.elapsedTime;
    const { calm } = this.options;
    const portrait = this.camera.aspect < 0.9;

    const raw = journeyState(this.progress, JOURNEY.length);
    const state = calm ? { ...raw, blend: raw.active === raw.to ? 1 : 0, focus: 1 } : raw;
    const from = JOURNEY[state.from];
    const to = JOURNEY[state.to];
    const blend = state.blend;
    const position = this.progress * (JOURNEY.length - 1);

    // Vista aérea e reação ao ponteiro andam aos poucos até o alvo.
    const aerialStep = delta / AERIAL_SECONDS;
    this.aerial = calm ? this.aerialTarget : THREE.MathUtils.clamp(this.aerial + Math.sign(this.aerialTarget - this.aerial) * aerialStep, 0, 1);
    const aerial = ease(this.aerial);
    if (!calm) this.pointerEased.lerp(this.pointer, 1 - Math.exp(-delta * 4));

    // Camadas da quadra e silhuetas.
    const explode = THREE.MathUtils.lerp(from.explode, to.explode, blend) * (1 - aerial);
    this.court.lines.position.y = explode * EXPLODE_LIFT.lines;
    this.court.net.position.y = explode * EXPLODE_LIFT.net;
    this.court.antennas.position.y = explode * EXPLODE_LIFT.antennas;
    const athletes = THREE.MathUtils.lerp(from.athletes, to.athletes, blend);
    this.athletes.opacity = athletes;
    this.athletesRoot.visible = athletes > 0.01;

    // Bola: vai de uma parada à outra em arco, girando com o caminho.
    const a = this.keys[state.from];
    const b = this.keys[state.to];
    const ball = this.ball.position.lerpVectors(a.ball, b.ball, blend);
    const hop = Math.min(2.2, 0.35 + a.ball.distanceTo(b.ball) * 0.09);
    if (state.from > 0) ball.y += Math.sin(Math.PI * blend) * hop;
    if (!calm) ball.y += Math.sin(time * 1.3) * 0.012 * Math.min(1, position + 0.4);

    const serve = this.serveAmount(time);
    ball.x += serve * 1.1;
    ball.y += serve * 0.5;
    ball.z -= serve * 2.4;

    if (!calm) this.spin += delta * (0.1 + serve * 14);
    const heroness = THREE.MathUtils.clamp(1 - position, 0, 1);
    this.ball.rotation.set(
      position * 2.6 + this.pointerEased.y * 0.35 * heroness + serve * 3,
      -1.0 + this.spin + position * 1.7 + this.pointerEased.x * 0.5 * heroness,
      0.16 * heroness,
    );

    this.shadow.position.set(ball.x, 0.02, ball.z);
    const shadowSize = 0.34 + ball.y * 0.22;
    this.shadow.scale.set(shadowSize, shadowSize, 1);
    (this.shadow.material as THREE.MeshBasicMaterial).opacity = THREE.MathUtils.clamp(0.75 - ball.y * 0.14, 0, 0.75);

    // Câmera: no hero ela se mede pela bola, para o corte na borda valer em qualquer tela.
    this.cameraPosition.lerpVectors(a.camera, b.camera, blend);
    this.cameraTarget.lerpVectors(a.look, b.look, blend);
    const tanHalf = Math.tan(THREE.MathUtils.degToRad(FOV / 2));
    if (state.from === 0) {
      const heroDistance = BALL_RADIUS / (tanHalf * 2 * HERO_BALL_HEIGHT * (portrait ? 0.58 : 1));
      const hero = this.keys[0];
      const heroCamera = new THREE.Vector3(hero.ball.x - this.pointerEased.x * 0.012, hero.ball.y - heroDistance * 0.16 + this.pointerEased.y * 0.008, hero.ball.z + heroDistance);
      this.cameraPosition.lerpVectors(heroCamera, b.camera, blend);
      this.cameraTarget.lerpVectors(hero.ball, b.look, blend);
    }

    const heroShift: readonly [number, number] = portrait ? [0.3, -0.5] : [0.5, -0.04];
    const stopShift: readonly [number, number] = portrait ? [0, 0.3] : [0.3, 0];
    const shiftOf = (index: number): readonly [number, number] => (index === 0 ? heroShift : stopShift);
    let shiftX = THREE.MathUtils.lerp(shiftOf(state.from)[0], shiftOf(state.to)[0], blend);
    let shiftY = THREE.MathUtils.lerp(shiftOf(state.from)[1], shiftOf(state.to)[1], blend);

    // Tela em pé enxerga menos para os lados: a câmera recua, mais nas vistas abertas.
    if (portrait && state.to > 0) {
      const reach = this.cameraPosition.distanceTo(this.cameraTarget);
      const back = 1 + (0.25 + Math.min(0.75, reach * 0.04)) * (state.from === 0 ? blend : 1);
      this.cameraPosition.sub(this.cameraTarget).multiplyScalar(back).add(this.cameraTarget);
    }

    this.plan.setOpacity(aerial);
    // Lá de cima a névoa apagaria a quadra: ela recua junto com a subida da câmera.
    this.fog.near = THREE.MathUtils.lerp(FOG_NEAR, 200, aerial);
    this.fog.far = THREE.MathUtils.lerp(FOG_FAR, 400, aerial);
    if (aerial > 0) {
      const height = portrait ? 6.9 / (tanHalf * this.camera.aspect) : Math.max(7.6 / tanHalf, 12 / (tanHalf * this.camera.aspect));
      const above = portrait ? new THREE.Vector3(0.4, height, 0) : new THREE.Vector3(0, height, 0.4);
      this.cameraPosition.lerp(above, aerial);
      this.cameraTarget.lerp(new THREE.Vector3(0, 0, 0), aerial);
      shiftX *= 1 - aerial;
      shiftY *= 1 - aerial;
    }

    this.camera.position.copy(this.cameraPosition);
    this.camera.lookAt(this.cameraTarget);
    this.camera.setViewOffset(this.width, this.height, (-shiftX * this.width) / 2, (shiftY * this.height) / 2, this.width, this.height);

    this.stage.update(time, Math.abs(position - SHOW_STOP) < 1.3);
    this.renderer.render(this.scene, this.camera);

    const anatomy = JOURNEY[state.active].explode > 0;
    this.options.onFrame({
      stop: state.active,
      focus: state.focus * (1 - aerial) * (serve > 0.02 ? 0 : 1),
      notes: JOURNEY[state.active].notes.map((note) => this.project(note, anatomy ? this.liftCorrection(note, explode) : 0)),
    });
  }

  /** As notas da anatomia acompanham as camadas enquanto elas ainda estão subindo. */
  private liftCorrection(note: StopNote, explode: number): number {
    const full = note.label === 'Linhas' ? EXPLODE_LIFT.lines : note.label === 'Rede' ? EXPLODE_LIFT.net : note.label === 'Antena' ? EXPLODE_LIFT.antennas : 0;
    return full * (explode - 1);
  }

  private project(note: StopNote, lift: number): ScreenPoint {
    this.projected.set(note.at[0], note.at[1] + lift, note.at[2]).project(this.camera);
    return {
      x: (this.projected.x * 0.5 + 0.5) * this.width,
      y: (-this.projected.y * 0.5 + 0.5) * this.height,
      visible: this.projected.z < 1 && Math.abs(this.projected.x) < 1.1 && Math.abs(this.projected.y) < 1.1,
    };
  }

  /** 0 parado; sobe rápido no saque e devolve a bola à rolagem aos poucos. */
  private serveAmount(time: number): number {
    if (this.serveStartedAt < 0) return 0;
    const t = (time - this.serveStartedAt) / SERVE_SECONDS;
    if (t >= 1) {
      this.serveStartedAt = -1;
      return 0;
    }
    return t < 0.25 ? ease(t / 0.25) : 1 - ease((t - 0.25) / 0.75);
  }
}
