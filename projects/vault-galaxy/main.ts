import { App, ItemView, Plugin, PluginSettingTab, Setting, WorkspaceLeaf } from "obsidian";
import * as THREE from "three";
import { OrbitControls } from "three/examples/jsm/controls/OrbitControls.js";
import { EffectComposer } from "three/examples/jsm/postprocessing/EffectComposer.js";
import { RenderPass } from "three/examples/jsm/postprocessing/RenderPass.js";
import { UnrealBloomPass } from "three/examples/jsm/postprocessing/UnrealBloomPass.js";
import * as GL from "./shaders";

export const VIEW_TYPE = "vault-galaxy";

interface GalaxySettings {
	excludedFolders: string;
}

const DEFAULT_SETTINGS: GalaxySettings = {
	excludedFolders: "Millionaires-Club/github/\nMillionaires-Club/external/\nattachments/",
};

const FOLDER_COLORS: Record<string, string> = {
	chats: "#7aa2ff",
	"free-resources": "#4dffc3",
	important: "#ffb347",
	support: "#ff6fb5",
	tips: "#ffe066",
	"ai-maxing": "#b388ff",
	"millionaires-club": "#4fd1ff",
};
const ROOT_COLOR = "#d6d0ff";
const CORE_COLOR = "#c9a2ff";
const ROOT = "";
const HUB_COUNT = 25;

// Galaxy geometry, in world units. Arms are logarithmic spirals: theta = phase + k * 2pi/ARMS + cot(pitch) * ln(r / R0).
const H = 70; // event horizon radius
const ARMS = 4; // two major arms and two minor ones in between
const PITCH = (17 * Math.PI) / 180;
const COT_P = 1 / Math.tan(PITCH);
const COS_P = Math.cos(PITCH);
const SIN_P = Math.sin(PITCH);
const ARM_PHASE = 0.6;
const R0 = 680; // arms leave the bulge here
const R_MAX = 1650; // outer end of the arms
const ROOT_R0 = 520;
const ROOT_R1 = 640;
const LANE = 0.6; // dust lanes sit this many arm widths inside the arm crest
const GALAXY_PARTICLES = 64000;

// Rendering.
const BLOOM_LAYER = 1;
const HOLE_LAYER = 2;
const BLOOM_STRENGTH = 0.9;
const BLOOM_RADIUS = 0.6;
const BLOOM_THRESHOLD = 0.12;
const EXPOSURE = 1.0;
const LINK_OPACITY = 0.2;
const ROLL = 0.12; // camera roll so the galaxy plane sits tilted like a photograph
const DISK_VIEW_TILT = 0.24; // the accretion disk is always seen this close to edge-on
const HOME_RADIUS = 2150;
const HOME_ELEVATION = 0.56;

type Rgb = [number, number, number];
type Vec3 = [number, number, number];

interface GNode {
	path: string;
	name: string;
	/** Display name; "Folder/Name" when basenames collide. */
	label: string;
	top: string;
	sub: string;
	css: string;
	color: Rgb;
	degree: number;
	hub: boolean;
	core: boolean;
	attachment: boolean;
	size: number;
	x: number;
	y: number;
	z: number;
}

interface Cluster {
	name: string;
	css: string;
	color: Rgb;
	members: number[];
	arm: number;
	/** Radial span of the folder's region along its arm. */
	r0: number;
	r1: number;
	title: Vec3;
}

interface Graph {
	nodes: GNode[];
	/** Flat pairs of node indices, a < b. */
	edges: number[];
	adj: number[][];
	core: number;
	hubs: number[];
	clusters: Cluster[];
	rootMembers: number[];
}

// ---------- helpers ----------

/** CSS hex to linear RGB. */
function hexRgb(hex: string): Rgb {
	const n = parseInt(hex.slice(1), 16);
	const lin = (v: number) => {
		const c = v / 255;
		return c <= 0.04045 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4);
	};
	return [lin((n >> 16) & 255), lin((n >> 8) & 255), lin(n & 255)];
}

function mixRgb(a: Rgb, b: Rgb, t: number): Rgb {
	return [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t];
}

function hashString(s: string): number {
	let h = 0x811c9dc5;
	for (let i = 0; i < s.length; i++) {
		h ^= s.charCodeAt(i);
		h = Math.imul(h, 0x01000193);
	}
	return h >>> 0;
}

function mulberry32(seed: number): () => number {
	let a = seed >>> 0;
	return () => {
		a = (a + 0x6d2b79f5) >>> 0;
		let t = a;
		t = Math.imul(t ^ (t >>> 15), t | 1);
		t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
		return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
	};
}

function gauss(rng: () => number): number {
	let u = 0;
	while (u === 0) u = rng();
	return Math.sqrt(-2 * Math.log(u)) * Math.cos(2 * Math.PI * rng());
}

const clamp01 = (v: number): number => Math.min(1, Math.max(0, v));
const smooth = (a: number, b: number, v: number): number => {
	const t = clamp01((v - a) / (b - a));
	return t * t * (3 - 2 * t);
};
const easeInOut = (t: number): number => (t < 0.5 ? 4 * t * t * t : 1 - Math.pow(-2 * t + 2, 3) / 2);
const easeIntro = (t: number): number => t * t * t * (t * (t * 6 - 15) + 10);

function armTheta(arm: number, r: number): number {
	return ARM_PHASE + (arm * 2 * Math.PI) / ARMS + COT_P * Math.log(Math.max(r, 1) / R0);
}

function armWidth(r: number): number {
	return 34 + 0.07 * r;
}

function armStrength(arm: number): number {
	return arm % 2 === 0 ? 1 : 0.55;
}

/** Point on an arm at radius r, moved `across` world units off the crest (positive = outward). */
function armPoint(arm: number, r: number, across: number, y: number): Vec3 {
	const th = armTheta(arm, r);
	const rr = Math.max(0, r + across / COS_P);
	return [Math.cos(th) * rr, y, Math.sin(th) * rr];
}

/** Direction of the arm in the plane at radius r, as an angle for in-plane sprites. */
function armHeading(arm: number, r: number, across: number): number {
	const a = armPoint(arm, r, across, 0);
	const b = armPoint(arm, r + 2, across, 0);
	return Math.atan2(b[2] - a[2], b[0] - a[0]);
}

function normalizeFolders(text: string): string[] {
	return text
		.split(/\r?\n/)
		.map((l) => l.trim().replace(/^\/+|\/+$/g, ""))
		.filter((l) => l.length > 0);
}

function isExcluded(path: string, folders: string[]): boolean {
	return folders.some((f) => path === f || path.startsWith(f + "/"));
}

// ---------- procedural textures ----------

function valueNoise3(seed: number): (x: number, y: number, z: number) => number {
	const hash = (i: number, j: number, k: number): number => {
		let h = Math.imul(i, 374761393) ^ Math.imul(j, 668265263) ^ Math.imul(k, 2147483647) ^ seed;
		h = Math.imul(h ^ (h >>> 13), 1274126177);
		return ((h ^ (h >>> 16)) >>> 0) / 4294967296;
	};
	const fade = (t: number) => t * t * (3 - 2 * t);
	return (x, y, z) => {
		const i = Math.floor(x);
		const j = Math.floor(y);
		const k = Math.floor(z);
		const u = fade(x - i);
		const v = fade(y - j);
		const w = fade(z - k);
		const l = (a: number, b: number, t: number) => a + (b - a) * t;
		return l(
			l(l(hash(i, j, k), hash(i + 1, j, k), u), l(hash(i, j + 1, k), hash(i + 1, j + 1, k), u), v),
			l(l(hash(i, j, k + 1), hash(i + 1, j, k + 1), u), l(hash(i, j + 1, k + 1), hash(i + 1, j + 1, k + 1), u), v),
			w,
		);
	};
}

function fbm3(noise: (x: number, y: number, z: number) => number, x: number, y: number, z: number, octaves: number): number {
	let v = 0;
	let a = 0.5;
	let norm = 0;
	for (let o = 0; o < octaves; o++) {
		v += a * noise(x, y, z);
		norm += a;
		x = x * 2.03 + 3.1;
		y = y * 2.03 + 1.7;
		z = z * 2.03 + 5.3;
		a *= 0.5;
	}
	return v / norm;
}

const SKY_GAIN = 0.16;

/** Equirect nebula sky: deep navy base, purple and blue clouds, a faint band along the galactic plane. */
function bakeSky(): THREE.DataTexture {
	const W = 512;
	const Hh = 256;
	const data = new Uint8Array(W * Hh * 4);
	const noise = valueNoise3(0x51a7);
	for (let y = 0; y < Hh; y++) {
		const lat = ((y + 0.5) / Hh - 0.5) * Math.PI;
		const cl = Math.cos(lat);
		const dy = Math.sin(lat);
		for (let x = 0; x < W; x++) {
			const lon = ((x + 0.5) / W - 0.5) * 2 * Math.PI;
			const dx = cl * Math.cos(lon);
			const dz = cl * Math.sin(lon);
			const band = Math.exp(-dy * dy * 5);
			const n = fbm3(noise, dx * 2.2, dy * 2.2, dz * 2.2, 5);
			const m = fbm3(noise, dx * 4.4 + 7, dy * 4.4, dz * 4.4 + 2, 4);
			const pn = smooth(0.42, 0.8, n);
			const pm = smooth(0.45, 0.82, m);
			let r = 0.012 + 0.008 * band;
			let g = 0.012 + 0.008 * band;
			let b = 0.05 + 0.03 * band;
			r += 0.07 * pn * pn * (0.45 + band) + 0.02 * pm * pm;
			g += 0.022 * pn * pn * (0.45 + band) + 0.05 * pm * pm * (0.4 + band);
			b += 0.14 * pn * pn * (0.45 + band) + 0.12 * pm * pm * (0.4 + band);
			const o = (y * W + x) * 4;
			data[o] = Math.round(255 * Math.sqrt(clamp01(r / SKY_GAIN)));
			data[o + 1] = Math.round(255 * Math.sqrt(clamp01(g / SKY_GAIN)));
			data[o + 2] = Math.round(255 * Math.sqrt(clamp01(b / SKY_GAIN)));
			data[o + 3] = 255;
		}
	}
	const tex = new THREE.DataTexture(data, W, Hh, THREE.RGBAFormat);
	tex.wrapS = THREE.RepeatWrapping;
	tex.wrapT = THREE.ClampToEdgeWrapping;
	tex.magFilter = THREE.LinearFilter;
	tex.minFilter = THREE.LinearFilter;
	tex.needsUpdate = true;
	return tex;
}

/** 2x2 atlas of soft cloud puffs (R) and wispy dust (G), each cell falling to zero at its border. */
function bakeCloudAtlas(): THREE.DataTexture {
	const S = 256;
	const C = S / 2;
	const data = new Uint8Array(S * S * 4);
	const noise = valueNoise3(0xc10d);
	for (let y = 0; y < S; y++) {
		for (let x = 0; x < S; x++) {
			const cell = (y >= C ? 2 : 0) + (x >= C ? 1 : 0);
			const u = ((x % C) + 0.5) / C - 0.5;
			const v = ((y % C) + 0.5) / C - 0.5;
			const d = Math.hypot(u, v) * 2;
			const fall = 1 - smooth(0.15, 0.98, d);
			const z = cell * 13.7;
			const puff = fbm3(noise, u * 4.5, v * 4.5, z, 5);
			const wisp = fbm3(noise, u * 3 + 40, v * 9, z + 40, 5);
			const cloud = fall * fall * smooth(0.28, 0.75, puff) * (0.55 + 0.45 * fall);
			const dust = fall * smooth(0.32, 0.7, wisp);
			const o = (y * S + x) * 4;
			data[o] = Math.round(255 * clamp01(cloud * 1.25));
			data[o + 1] = Math.round(255 * clamp01(dust * 1.2));
			data[o + 2] = 0;
			data[o + 3] = 255;
		}
	}
	const tex = new THREE.DataTexture(data, S, S, THREE.RGBAFormat);
	tex.magFilter = THREE.LinearFilter;
	tex.minFilter = THREE.LinearMipmapLinearFilter;
	tex.generateMipmaps = true;
	tex.needsUpdate = true;
	return tex;
}

// ---------- graph ----------

function findCore(nodes: GNode[]): number {
	for (const target of ["home", "index"]) {
		const exact = nodes.findIndex((n) => n.path.toLowerCase() === `${target}.md`);
		if (exact >= 0) return exact;
		let best = -1;
		nodes.forEach((n, i) => {
			if (n.name.toLowerCase() === target && (best < 0 || n.path.length < nodes[best].path.length)) best = i;
		});
		if (best >= 0) return best;
	}
	let best = 0;
	nodes.forEach((n, i) => {
		if (n.degree > nodes[best].degree) best = i;
	});
	return best;
}

/** Colliding basenames get the shortest path suffix that tells them apart. */
function assignLabels(nodes: GNode[]): void {
	const groups = new Map<string, GNode[]>();
	for (const n of nodes) {
		const key = n.name.toLowerCase();
		const list = groups.get(key);
		if (list) list.push(n);
		else groups.set(key, [n]);
	}
	for (const group of groups.values()) {
		if (group.length < 2) continue;
		const parts = group.map((n) => n.path.replace(/\.md$/i, "").split("/"));
		const depth = Math.max(...parts.map((p) => p.length));
		for (let k = 2; k <= depth; k++) {
			const labels = parts.map((p) => p.slice(-k).join("/"));
			group.forEach((n, i) => (n.label = labels[i]));
			if (new Set(labels.map((l) => l.toLowerCase())).size === labels.length) break;
		}
	}
}

function buildGraph(app: App, excluded: string[]): Graph {
	const files = app.vault
		.getMarkdownFiles()
		.filter((f) => !isExcluded(f.path, excluded))
		.sort((a, b) => a.path.localeCompare(b.path));

	const index = new Map<string, number>();
	const nodes: GNode[] = files.map((f, i) => {
		index.set(f.path, i);
		const parts = f.path.split("/");
		const top = parts.length > 1 ? parts[0] : ROOT;
		const sub = parts.length > 2 ? parts[1] : "";
		const css = top === ROOT ? ROOT_COLOR : FOLDER_COLORS[top.toLowerCase()] ?? ROOT_COLOR;
		return {
			path: f.path,
			name: f.basename,
			label: f.basename,
			top,
			sub,
			css,
			color: hexRgb(css),
			degree: 0,
			hub: false,
			core: false,
			attachment: /(^|\/)attachments\//i.test(f.path),
			size: 0,
			x: 0,
			y: 0,
			z: 0,
		};
	});

	const adjSets = nodes.map(() => new Set<number>());
	const resolved = app.metadataCache.resolvedLinks;
	for (const src of Object.keys(resolved)) {
		const a = index.get(src);
		if (a === undefined) continue;
		for (const tgt of Object.keys(resolved[src])) {
			const b = index.get(tgt);
			if (b === undefined || b === a) continue;
			adjSets[a].add(b);
			adjSets[b].add(a);
		}
	}

	const edges: number[] = [];
	const adj = adjSets.map((set, a) => {
		const list = Array.from(set);
		for (const b of list) if (a < b) edges.push(a, b);
		return list;
	});
	nodes.forEach((n, i) => (n.degree = adj[i].length));
	assignLabels(nodes);

	const graph: Graph = { nodes, edges, adj, core: -1, hubs: [], clusters: [], rootMembers: [] };
	if (nodes.length === 0) return graph;

	graph.core = findCore(nodes);
	const core = nodes[graph.core];
	core.core = true;
	core.css = CORE_COLOR;
	core.color = hexRgb(CORE_COLOR);

	graph.hubs = nodes
		.map((_, i) => i)
		.filter((i) => i !== graph.core && nodes[i].degree > 0)
		.sort((a, b) => nodes[b].degree - nodes[a].degree)
		.slice(0, HUB_COUNT);
	for (const i of graph.hubs) nodes[i].hub = true;

	const maxDeg = Math.max(1, ...nodes.map((n) => n.degree));
	nodes.forEach((n) => {
		const k = Math.sqrt(n.degree / maxDeg);
		const jitter = mulberry32(hashString(n.path) ^ 0x9e3779b9)();
		n.size = n.core ? 0 : n.hub ? 18 + 16 * k : n.attachment ? 3.4 + jitter : 5 + 5 * k + jitter * 1.5;
	});

	layoutGraph(graph);
	return graph;
}

/** Root notes ring the bulge; each top-level folder claims a stretch of one spiral arm. */
function layoutGraph(g: Graph): void {
	const { nodes } = g;
	const groups = new Map<string, number[]>();
	nodes.forEach((n, i) => {
		const list = groups.get(n.top);
		if (list) list.push(i);
		else groups.set(n.top, [i]);
	});

	g.rootMembers = groups.get(ROOT) ?? [];
	for (const i of g.rootMembers) {
		const n = nodes[i];
		if (n.core) continue;
		const rng = mulberry32(hashString(n.path));
		const r = ROOT_R0 + Math.pow(rng(), n.hub ? 1.5 : 0.9) * (ROOT_R1 - ROOT_R0);
		const th = rng() * Math.PI * 2;
		n.x = Math.cos(th) * r;
		n.z = Math.sin(th) * r;
		n.y = gauss(rng) * (n.hub ? 3 : 7);
	}

	// Biggest folders first; each goes to the arm with the least load relative to its strength.
	const ordered = Array.from(groups.entries())
		.filter(([name]) => name !== ROOT)
		.sort((a, b) => b[1].length - a[1].length || a[0].localeCompare(b[0]));
	const weight = (count: number) => Math.sqrt(count) + 3;
	const load = new Array<number>(ARMS).fill(0);
	const perArm: Array<Array<[string, number[]]>> = Array.from({ length: ARMS }, () => []);
	for (const entry of ordered) {
		let best = 0;
		let bestScore = Infinity;
		for (let a = 0; a < ARMS; a++) {
			const score = (load[a] + weight(entry[1].length)) / armStrength(a);
			if (score < bestScore) {
				bestScore = score;
				best = a;
			}
		}
		perArm[best].push(entry);
		load[best] += weight(entry[1].length);
	}

	perArm.forEach((list, arm) => {
		if (list.length === 0) return;
		const gap = list.length > 1 ? Math.min(45, ((R_MAX - R0) * 0.25) / (list.length - 1)) : 0;
		const span = R_MAX - R0 - gap * (list.length - 1);
		let cursor = R0;
		for (const [name, members] of list) {
			const r0 = cursor;
			const r1 = cursor + (span * weight(members.length)) / load[arm];
			cursor = r1 + gap;

			// Subfolders tile the folder's span, so related notes stay together.
			const subs = new Map<string, number[]>();
			for (const i of members) {
				const key = nodes[i].sub;
				const l = subs.get(key);
				if (l) l.push(i);
				else subs.set(key, [i]);
			}
			let acc = 0;
			for (const key of Array.from(subs.keys()).sort()) {
				const list2 = subs.get(key) ?? [];
				const f0 = acc / members.length;
				const f1 = (acc + list2.length) / members.length;
				acc += list2.length;
				for (const i of list2) {
					const n = nodes[i];
					if (n.core) continue;
					const rng = mulberry32(hashString(n.path));
					const f = f0 + (f1 - f0) * (n.hub ? 0.3 + 0.4 * rng() : rng());
					const r = r0 + (r1 - r0) * f;
					const across = gauss(rng) * armWidth(r) * (n.hub ? 0.22 : 0.42);
					const y = gauss(rng) * (n.hub ? 3 : 4 + r * 0.01);
					[n.x, n.y, n.z] = armPoint(arm, r, across, y);
				}
			}

			const css = FOLDER_COLORS[name.toLowerCase()] ?? ROOT_COLOR;
			const rm = (r0 + r1) / 2;
			g.clusters.push({
				name,
				css,
				color: hexRgb(css),
				members,
				arm,
				r0,
				r1,
				title: armPoint(arm, rm, armWidth(rm) * 1.7, 14),
			});
		}
	});

	const core = nodes[g.core];
	core.x = core.y = core.z = 0;
}

// ---------- scene building blocks ----------

function quadGeometry(): THREE.InstancedBufferGeometry {
	const g = new THREE.InstancedBufferGeometry();
	g.setAttribute("position", new THREE.BufferAttribute(new Float32Array([-1, -1, 0, 1, -1, 0, 1, 1, 0, -1, 1, 0]), 3));
	g.setIndex([0, 1, 2, 0, 2, 3]);
	return g;
}

/** Collects per-instance sprite data for quadGeometry(). */
class SpriteBuffer {
	pos: number[] = [];
	col: number[] = [];
	size: number[] = [];
	rot: number[] = [];
	cell: number[] = [];
	alpha: number[] = [];

	push(p: Vec3, c: Rgb, k: number, size: number, rot: number, cell: number, alpha = 1): void {
		this.pos.push(p[0], p[1], p[2]);
		this.col.push(c[0] * k, c[1] * k, c[2] * k);
		this.size.push(size);
		this.rot.push(rot);
		this.cell.push(cell);
		this.alpha.push(alpha);
	}

	geometry(): THREE.InstancedBufferGeometry {
		const g = quadGeometry();
		const attr = (name: string, data: number[], n: number) => g.setAttribute(name, new THREE.InstancedBufferAttribute(new Float32Array(data), n));
		attr("iPos", this.pos, 3);
		attr("iColor", this.col, 3);
		attr("iSize", this.size, 1);
		attr("iRot", this.rot, 1);
		attr("iCell", this.cell, 1);
		attr("iAlpha", this.alpha, 1);
		g.instanceCount = this.size.length;
		return g;
	}
}

interface Label {
	el: HTMLElement;
	/** Node index, or -1 for a cluster title. */
	node: number;
	title: boolean;
	x: number;
	y: number;
	z: number;
	shown: boolean;
	/** Measured size in CSS px; 0 until first measured. */
	w: number;
	h: number;
}

interface Flight {
	elapsed: number;
	duration: number;
	fromPos: THREE.Vector3;
	toPos: THREE.Vector3;
	fromTarget: THREE.Vector3;
	toTarget: THREE.Vector3;
	arc: number;
	ease: (t: number) => number;
	/** When set, the camera travels in spherical coordinates around the target (intro swoop). */
	sphFrom?: THREE.Spherical;
	sphTo?: THREE.Spherical;
	done?: () => void;
}

interface StageHost {
	canvasHost: HTMLElement;
	labelLayer: HTMLElement;
	tooltip: HTMLElement;
	openNote: (path: string) => void;
}

type Disposable3D = THREE.Object3D & {
	geometry?: THREE.BufferGeometry;
	material?: THREE.Material | THREE.Material[];
};

// ---------- the galaxy renderer ----------

class GalaxyStage {
	readonly graph: Graph;
	private host: StageHost;
	private renderer: THREE.WebGLRenderer;
	private scene = new THREE.Scene();
	private camera: THREE.PerspectiveCamera;
	private controls: OrbitControls;
	private sceneRT: THREE.WebGLRenderTarget;
	private holeRT: THREE.WebGLRenderTarget;
	private bloomComposer: EffectComposer;
	private renderPass: RenderPass;
	private bloom: UnrealBloomPass;
	private post = new THREE.Scene();
	private postCam = new THREE.OrthographicCamera(-1, 1, 1, -1, 0, 1);
	private postMat: THREE.ShaderMaterial;
	private textures: THREE.Texture[] = [];
	private resizeObserver: ResizeObserver;

	private uTime = { value: 0 };
	private uScale = { value: 1 };
	private uRes = { value: new THREE.Vector2(1, 1) };
	private uFocus = { value: 0 };
	private uDim = { value: 1 };
	private uBoost = { value: 0 };
	private uCamLocal = { value: new THREE.Vector3() };
	private scaleCss = 1;
	private width = 0;
	private height = 0;

	private sky: THREE.Mesh;
	/** Camera-facing quads; they follow the un-rolled camera so they line up with the hole's disk. */
	private billboards: THREE.Object3D[] = [];
	private hole: THREE.Group;
	private accretion: THREE.Mesh;
	private atlas: THREE.DataTexture;
	private hiArray: Float32Array;
	private hiAttr: THREE.InstancedBufferAttribute;
	private linkMat: THREE.LineBasicMaterial;
	private hiLines: THREE.LineSegments;
	private lit: number[] = [];
	private labels: Label[] = [];
	private labelByNode = new Map<number, Label>();
	private focusLabel: Label;
	/** Screen rects (x0, y0, x1, y1) of labels placed this frame. */
	private placed: number[] = [];

	private hovered = -1;
	private selected = -1;
	private focused = -1;
	private mouse = { x: 0, y: 0, inside: false, down: false, downX: 0, downY: 0 };
	private flight: Flight | null = null;
	private autoRotate = false;
	private interacting = false;
	private resumeTimer = 0;
	private raf = 0;
	private last = 0;
	private age = 0;
	private disposed = false;
	private tmp = new THREE.Vector3();
	private tmp2 = new THREE.Vector3();
	private sph = new THREE.Spherical();
	private baseQuat = new THREE.Quaternion();
	private domListeners: Array<[EventTarget, string, EventListener]> = [];

	constructor(graph: Graph, host: StageHost) {
		this.graph = graph;
		this.host = host;

		const renderer = new THREE.WebGLRenderer({ antialias: false, powerPreference: "high-performance" });
		renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 1.5));
		renderer.setClearColor(0x000000, 1);
		renderer.domElement.classList.add("vg-canvas");
		host.canvasHost.appendChild(renderer.domElement);
		this.renderer = renderer;

		this.camera = new THREE.PerspectiveCamera(50, 1, 2, 40000);
		this.camera.position.set(0, 3000, 3000);

		const controls = new OrbitControls(this.camera, renderer.domElement);
		controls.enableDamping = true;
		controls.dampingFactor = 0.06;
		controls.rotateSpeed = 0.5;
		controls.zoomSpeed = 0.8;
		controls.panSpeed = 0.6;
		controls.minDistance = 45;
		controls.maxDistance = 6000;
		controls.autoRotateSpeed = 0.22;
		controls.addEventListener("start", this.onControlsStart);
		controls.addEventListener("end", this.onControlsEnd);
		this.controls = controls;

		// The main scene and the black hole render to separate HDR targets so the lens
		// bends the galaxy behind the hole but never the hole's own disk.
		this.sceneRT = new THREE.WebGLRenderTarget(1, 1, { type: THREE.HalfFloatType, samples: 4, depthBuffer: false });
		this.holeRT = new THREE.WebGLRenderTarget(1, 1, { type: THREE.HalfFloatType, depthBuffer: true });

		// Selective bloom: this composer only sees BLOOM_LAYER objects, at half resolution.
		const bloomTarget = new THREE.WebGLRenderTarget(1, 1, { type: THREE.HalfFloatType });
		this.bloomComposer = new EffectComposer(renderer, bloomTarget);
		this.bloomComposer.renderToScreen = false;
		this.renderPass = new RenderPass(this.scene, this.camera, undefined, new THREE.Color(0x000000), 1);
		this.bloom = new UnrealBloomPass(new THREE.Vector2(256, 256), BLOOM_STRENGTH, BLOOM_RADIUS, BLOOM_THRESHOLD);
		this.bloomComposer.addPass(this.renderPass);
		this.bloomComposer.addPass(this.bloom);

		this.postMat = new THREE.ShaderMaterial({
			uniforms: {
				tScene: { value: this.sceneRT.texture },
				tHole: { value: this.holeRT.texture },
				tBloom: { value: null },
				uRes: this.uRes,
				uHoleC: { value: new THREE.Vector2() },
				uHoleR: { value: 0 },
				uExposure: { value: 0 },
				uBloom: { value: 0.75 },
				uCA: { value: 0.012 },
				uVignette: { value: 0.5 },
				uTime: this.uTime,
			},
			vertexShader: GL.FINAL_VERT,
			fragmentShader: GL.FINAL_FRAG,
			depthTest: false,
			depthWrite: false,
		});
		const quad = new THREE.Mesh(new THREE.PlaneGeometry(2, 2), this.postMat);
		quad.frustumCulled = false;
		this.post.add(quad);

		this.atlas = bakeCloudAtlas();
		this.textures.push(this.atlas);

		this.sky = this.buildSky();
		this.buildDiskGlow();
		this.buildBulge();
		this.buildGalaxy();
		this.buildNebulae();
		this.buildDust();
		this.linkMat = this.buildLinks();
		const stars = this.buildNodes();
		this.hiArray = stars.hiArray;
		this.hiAttr = stars.hiAttr;
		this.hiLines = this.buildHighlightLines();
		const hole = this.buildBlackHole();
		this.hole = hole.group;
		this.accretion = hole.disk;

		const focusEl = host.labelLayer.createDiv({ cls: "vg-label vg-label-focus is-lit" });
		focusEl.style.display = "none";
		this.focusLabel = { el: focusEl, node: -1, title: false, x: 0, y: 0, z: 0, shown: false, w: 0, h: 0 };
		this.buildLabels();

		const canvas = renderer.domElement;
		this.listen(canvas, "pointermove", (e) => this.onPointerMove(e as PointerEvent));
		this.listen(canvas, "pointerdown", (e) => this.onPointerDown(e as PointerEvent));
		this.listen(canvas, "pointerup", (e) => this.onPointerUp(e as PointerEvent));
		this.listen(canvas, "pointerleave", () => this.onPointerLeave());

		this.resizeObserver = new ResizeObserver(() => this.resize());
		this.resizeObserver.observe(host.canvasHost);
		this.resize();

		// Intro: swoop down from high above while the galaxy turns underneath.
		const to = new THREE.Spherical(HOME_RADIUS, Math.PI / 2 - HOME_ELEVATION, 0.5);
		const from = new THREE.Spherical(5200, 0.16, to.theta - 2.3);
		this.camera.position.setFromSpherical(from);
		this.startFlight(this.tmp.setFromSpherical(to).clone(), new THREE.Vector3(), 6.5, easeIntro, 0);
		if (this.flight) {
			this.flight.sphFrom = from;
			this.flight.sphTo = to;
		}

		this.last = performance.now();
		this.raf = requestAnimationFrame(this.frame);
	}

	// ----- public API -----

	focusNode(i: number): void {
		if (i < 0 || i >= this.graph.nodes.length) return;
		this.selected = i;
		this.updateFocus();
		this.flyTo(i);
	}

	clearSelection(): void {
		this.selected = -1;
		this.updateFocus();
	}

	dispose(): void {
		if (this.disposed) return;
		this.disposed = true;
		cancelAnimationFrame(this.raf);
		window.clearTimeout(this.resumeTimer);
		this.flight = null;
		this.resizeObserver.disconnect();
		for (const [t, type, fn] of this.domListeners) t.removeEventListener(type, fn);
		this.domListeners = [];
		this.controls.removeEventListener("start", this.onControlsStart);
		this.controls.removeEventListener("end", this.onControlsEnd);
		this.controls.dispose();

		const release = (root: THREE.Object3D) => {
			root.traverse((obj) => {
				const o = obj as Disposable3D;
				o.geometry?.dispose();
				const m = o.material;
				if (Array.isArray(m)) m.forEach((x) => x.dispose());
				else m?.dispose();
			});
			root.clear();
		};
		release(this.scene);
		release(this.post);
		for (const t of this.textures) t.dispose();
		this.textures = [];

		this.sceneRT.dispose();
		this.holeRT.dispose();
		this.bloom.dispose();
		this.renderPass.dispose();
		this.bloomComposer.dispose();
		this.renderer.dispose();
		this.renderer.forceContextLoss();
		this.renderer.domElement.remove();

		for (const l of this.labels) l.el.remove();
		this.labels = [];
		this.labelByNode.clear();
		this.focusLabel.el.remove();
		this.host.labelLayer.classList.remove("has-focus");
		this.host.tooltip.classList.remove("is-visible");
	}

	// ----- scene construction -----

	private additive(vert: string, frag: string, uniforms: Record<string, THREE.IUniform>): THREE.ShaderMaterial {
		return new THREE.ShaderMaterial({
			uniforms,
			vertexShader: vert,
			fragmentShader: frag,
			transparent: true,
			depthWrite: false,
			blending: THREE.AdditiveBlending,
		});
	}

	private buildSky(): THREE.Mesh {
		const tex = bakeSky();
		this.textures.push(tex);
		const mat = new THREE.ShaderMaterial({
			uniforms: { uSky: { value: tex }, uGain: { value: SKY_GAIN } },
			vertexShader: GL.SKY_VERT,
			fragmentShader: GL.SKY_FRAG,
			side: THREE.BackSide,
			depthWrite: false,
		});
		const sky = new THREE.Mesh(new THREE.SphereGeometry(20000, 48, 32), mat);
		sky.renderOrder = -10;
		sky.frustumCulled = false;
		this.scene.add(sky);
		return sky;
	}

	private buildDiskGlow(): void {
		const size = R_MAX * 2.6;
		const mesh = new THREE.Mesh(
			new THREE.PlaneGeometry(size, size),
			this.additive(GL.WORLD_VERT, GL.DISK_GLOW_FRAG, {
				uR0: { value: R0 },
				uRMax: { value: R_MAX },
				uCot: { value: COT_P },
				uSinP: { value: SIN_P },
				uPhase: { value: ARM_PHASE },
				uLane: { value: LANE },
				uGain: { value: 0.42 },
				uDim: this.uDim,
			}),
		);
		mesh.material.side = THREE.DoubleSide;
		mesh.rotation.x = -Math.PI / 2;
		mesh.renderOrder = -5;
		this.scene.add(mesh);
	}

	private buildBulge(): void {
		const R = 1100;
		const mesh = new THREE.Mesh(
			new THREE.PlaneGeometry(R * 2, R * 2),
			this.additive(GL.PLANE_VERT, GL.BULGE_FRAG, { uR: { value: R }, uGain: { value: 0.5 } }),
		);
		mesh.renderOrder = -4;
		this.billboards.push(mesh);
		this.scene.add(mesh);
	}

	/** All decorative stars in one Points draw: arms, disk, bulge, folder clumps and distant field stars. */
	private buildGalaxy(): void {
		const g = this.graph;
		const rng = mulberry32(1337);
		const N = GALAXY_PARTICLES;
		const pos = new Float32Array(N * 3);
		const col = new Float32Array(N * 3);
		const size = new Float32Array(N);
		const phase = new Float32Array(N);
		let k = 0;
		const put = (x: number, y: number, z: number, c: Rgb, b: number, s: number) => {
			if (k >= N) return;
			pos[k * 3] = x;
			pos[k * 3 + 1] = y;
			pos[k * 3 + 2] = z;
			col[k * 3] = c[0] * b;
			col[k * 3 + 1] = c[1] * b;
			col[k * 3 + 2] = c[2] * b;
			size[k] = s;
			phase[k] = rng();
			k++;
		};
		const white: Rgb = [1, 1, 1];
		const young: Rgb = [0.62, 0.72, 1];
		const violet: Rgb = [0.72, 0.52, 1];
		const pink: Rgb = [1, 0.4, 0.75];
		const warm: Rgb = [1, 0.74, 0.46];
		const amber: Rgb = [1, 0.55, 0.3];
		const bright = () => Math.pow(rng(), 7);

		const regions: Cluster[][] = Array.from({ length: ARMS }, () => []);
		for (const c of g.clusters) regions[c.arm].push(c);
		const tinted = (arm: number, r: number, c: Rgb): Rgb => {
			for (const cl of regions[arm]) {
				const t = Math.min(r - (cl.r0 - 40), cl.r1 + 40 - r) / 80;
				if (t > 0) return mixRgb(c, cl.color, 0.62 * clamp01(t));
			}
			return c;
		};

		const strengthSum = Array.from({ length: ARMS }, (_, a) => armStrength(a)).reduce((a, b) => a + b, 0);
		const pickArm = () => {
			let u = rng() * strengthSum;
			for (let a = 0; a < ARMS; a++) {
				u -= armStrength(a);
				if (u <= 0) return a;
			}
			return ARMS - 1;
		};

		// Spiral arms.
		const armCount = Math.round(N * 0.46);
		for (let i = 0; i < armCount; i++) {
			const arm = pickArm();
			const r = R0 * 0.7 + (R_MAX * 1.08 - R0 * 0.7) * Math.pow(rng(), 1.15);
			const w = armWidth(r);
			let across = gauss(rng) * w * 0.5;
			// Keep the dust lane on the inner edge starved of stars.
			if (across < -0.35 * w && across > -0.85 * w && rng() < 0.7) across = -across * 0.6;
			const [x, , z] = armPoint(arm, r, across, 0);
			const roll = rng();
			let c = roll < 0.05 ? pink : roll < 0.11 ? white : mixRgb(young, violet, rng());
			c = tinted(arm, r, c);
			put(x, gauss(rng) * (4 + r * 0.012), z, c, (0.3 + bright() * 3) * (0.7 + 0.3 * armStrength(arm)), 1.8 + rng() * 2.6);
		}

		// Folder clumps: denser, folder-colored star fields around real notes.
		const clumpCount = Math.round(N * 0.08);
		const owners: Array<[number[], Rgb]> = g.clusters.map((c) => [c.members, c.color]);
		if (g.rootMembers.length > 0) owners.push([g.rootMembers, hexRgb(ROOT_COLOR)]);
		const weights = owners.map(([m]) => Math.sqrt(m.length));
		const wsum = weights.reduce((a, b) => a + b, 0);
		if (wsum > 0) {
			owners.forEach(([members, color], oi) => {
				const count = Math.round((clumpCount * weights[oi]) / wsum);
				for (let i = 0; i < count; i++) {
					const n = g.nodes[members[Math.floor(rng() * members.length)]];
					if (n.core) continue;
					const sp = 14 + (n.hub ? 16 : 0);
					const c = mixRgb(color, white, rng() * 0.3);
					put(n.x + gauss(rng) * sp, n.y + gauss(rng) * sp * 0.3, n.z + gauss(rng) * sp, c, 0.25 + bright() * 1.6, 1.6 + rng() * 2);
				}
			});
		}

		// Bulge: dense, warm, slightly flattened.
		const bulgeCount = Math.round(N * 0.12);
		for (let i = 0; i < bulgeCount; i++) {
			const rho = H * 2.2 - 190 * Math.log(1 - 0.995 * rng());
			const u = rng() * 2 - 1;
			const th = rng() * Math.PI * 2;
			const s = Math.sqrt(1 - u * u);
			const c = rng() < 0.08 ? white : mixRgb(warm, amber, rng());
			put(Math.cos(th) * s * rho, u * rho * 0.5, Math.sin(th) * s * rho, c, (0.14 + bright() * 1.4) * (1 + 0.6 * Math.exp(-rho / 220)), 1.6 + rng() * 2.2);
		}

		// Distant field stars on a thick shell, crowding toward the galactic plane.
		const fieldCount = Math.round(N * 0.07);
		const palette: Rgb[] = [white, [0.75, 0.82, 1], [0.86, 0.76, 1], [1, 0.88, 0.78], [0.7, 0.95, 1]];
		for (let i = 0; i < fieldCount; i++) {
			const u = (rng() * 2 - 1) * (i % 3 === 0 ? 0.3 : 1);
			const th = rng() * Math.PI * 2;
			const s = Math.sqrt(1 - u * u);
			const R = 6000 + rng() * 5000;
			put(Math.cos(th) * s * R, u * R, Math.sin(th) * s * R, palette[i % palette.length], 0.2 + bright() * 2.2, 9 + rng() * 12);
		}

		// Old disk population fills the rest, between and beyond the arms.
		while (k < N) {
			const r = Math.min(R_MAX * 1.25, H * 2 - 520 * Math.log(1 - 0.97 * rng()));
			const th = rng() * Math.PI * 2;
			const c = mixRgb(mixRgb(warm, violet, smooth(250, 900, r)), white, rng() * 0.3);
			put(Math.cos(th) * r, gauss(rng) * (5 + r * 0.016), Math.sin(th) * r, c, 0.12 + bright() * 1.3, 1.6 + rng() * 2.2);
		}

		const geo = new THREE.BufferGeometry();
		geo.setAttribute("position", new THREE.BufferAttribute(pos, 3));
		geo.setAttribute("aColor", new THREE.BufferAttribute(col, 3));
		geo.setAttribute("aSize", new THREE.BufferAttribute(size, 1));
		geo.setAttribute("aPhase", new THREE.BufferAttribute(phase, 1));
		const points = new THREE.Points(
			geo,
			this.additive(GL.GALAXY_VERT, GL.GALAXY_FRAG, { uScale: this.uScale, uTime: this.uTime, uDim: this.uDim }),
		);
		points.frustumCulled = false;
		this.scene.add(points);
	}

	/** Soft volumetric-looking clouds: one colored nebula per folder, star-forming knots along the arms, bulge haze. */
	private buildNebulae(): void {
		const g = this.graph;
		const rng = mulberry32(23);
		const buf = new SpriteBuffer();
		const deep: Rgb = [0.3, 0.16, 0.9];
		const cell = () => Math.floor(rng() * 4);
		const spin = () => rng() * Math.PI * 2;

		for (const c of g.clusters) {
			const count = Math.min(110, 26 + Math.round(4 * Math.sqrt(c.members.length)));
			for (let i = 0; i < count; i++) {
				const r = c.r0 + rng() * (c.r1 - c.r0);
				const p = armPoint(c.arm, r, gauss(rng) * armWidth(r) * 0.5, gauss(rng) * 9);
				const tint = mixRgb(c.color, deep, rng() * 0.3);
				buf.push(p, tint, 0.05 + rng() * 0.06, 70 + rng() * 110, spin(), cell());
			}
		}
		if (g.rootMembers.length > 0) {
			const root = hexRgb(ROOT_COLOR);
			for (let i = 0; i < 26; i++) {
				const r = ROOT_R0 + rng() * (ROOT_R1 - ROOT_R0);
				const th = rng() * Math.PI * 2;
				buf.push([Math.cos(th) * r, gauss(rng) * 8, Math.sin(th) * r], root, 0.03 + rng() * 0.03, 80 + rng() * 80, spin(), cell());
			}
		}
		const knots: Rgb[] = [
			[1, 0.35, 0.7],
			[0.75, 0.35, 1],
			[0.4, 0.5, 1],
		];
		for (let i = 0; i < 240; i++) {
			const arm = i % ARMS;
			const r = R0 * 0.9 + rng() * (R_MAX - R0 * 0.9);
			const p = armPoint(arm, r, gauss(rng) * armWidth(r) * 0.35, gauss(rng) * 6);
			buf.push(p, knots[i % knots.length], (0.04 + rng() * 0.05) * armStrength(arm), 36 + rng() * 80, spin(), cell());
		}
		const haze: Rgb[] = [
			[1, 0.6, 0.35],
			[0.6, 0.3, 1],
		];
		for (let i = 0; i < 36; i++) {
			const r = H * 3 + rng() * 520;
			const th = rng() * Math.PI * 2;
			buf.push([Math.cos(th) * r, gauss(rng) * 18, Math.sin(th) * r], haze[i % 2], 0.02 + rng() * 0.02, 200 + rng() * 180, spin(), cell());
		}

		const mesh = new THREE.Mesh(
			buf.geometry(),
			this.additive(GL.NEBULA_VERT, GL.NEBULA_FRAG, { uScale: this.uScale, uRes: this.uRes, uDim: this.uDim, uAtlas: { value: this.atlas } }),
		);
		mesh.frustumCulled = false;
		mesh.renderOrder = 1;
		this.scene.add(mesh);
	}

	/** Dark dust lanes along the inner edge of each arm, alpha-blended over the stars and nebulae. */
	private buildDust(): void {
		const rng = mulberry32(41);
		const buf = new SpriteBuffer();
		const none: Rgb = [0, 0, 0];
		for (let i = 0; i < 1100; i++) {
			const arm = i % ARMS;
			const r = R0 * 0.75 + Math.pow(rng(), 0.9) * (R_MAX * 1.02 - R0 * 0.75);
			const w = armWidth(r);
			const across = -LANE * w + gauss(rng) * w * 0.12;
			const p = armPoint(arm, r, across, gauss(rng) * 2);
			buf.push(p, none, 0, w * (0.35 + rng() * 0.5), armHeading(arm, r, across), Math.floor(rng() * 4), (0.16 + rng() * 0.3) * (0.4 + 0.6 * armStrength(arm)));
		}
		const mat = new THREE.ShaderMaterial({
			uniforms: {
				uAtlas: { value: this.atlas },
				uTint: { value: new THREE.Vector3(0.004, 0.003, 0.012) },
				uStretch: { value: 2.8 },
				uScale: this.uScale,
			},
			vertexShader: GL.DUST_VERT,
			fragmentShader: GL.DUST_FRAG,
			transparent: true,
			depthWrite: false,
			side: THREE.DoubleSide,
			blending: THREE.NormalBlending,
		});
		const mesh = new THREE.Mesh(buf.geometry(), mat);
		mesh.frustumCulled = false;
		mesh.renderOrder = 2;
		this.scene.add(mesh);
	}

	/** Default level of detail: only links that touch a hub or the core. */
	private buildLinks(): THREE.LineBasicMaterial {
		const { nodes, edges } = this.graph;
		const pos: number[] = [];
		const col: number[] = [];
		const end = (n: GNode) => {
			const k = n.hub || n.core ? 0.55 : 0.18;
			pos.push(n.x, n.y, n.z);
			col.push(n.color[0] * k, n.color[1] * k, n.color[2] * k);
		};
		for (let e = 0; e < edges.length; e += 2) {
			const a = nodes[edges[e]];
			const b = nodes[edges[e + 1]];
			if (!(a.hub || a.core || b.hub || b.core)) continue;
			end(a);
			end(b);
		}
		const geo = new THREE.BufferGeometry();
		geo.setAttribute("position", new THREE.BufferAttribute(new Float32Array(pos), 3));
		geo.setAttribute("color", new THREE.BufferAttribute(new Float32Array(col), 3));
		const mat = new THREE.LineBasicMaterial({
			vertexColors: true,
			transparent: true,
			opacity: LINK_OPACITY,
			blending: THREE.AdditiveBlending,
			depthWrite: false,
		});
		const lines = new THREE.LineSegments(geo, mat);
		lines.frustumCulled = false;
		lines.renderOrder = 3;
		this.scene.add(lines);
		return mat;
	}

	private buildNodes(): { hiArray: Float32Array; hiAttr: THREE.InstancedBufferAttribute } {
		const nodes = this.graph.nodes;
		const n = nodes.length;
		const maxDeg = Math.max(1, ...nodes.map((x) => x.degree));
		const pos = new Float32Array(n * 3);
		const col = new Float32Array(n * 3);
		const size = new Float32Array(n);
		const kind = new Float32Array(n);
		const phase = new Float32Array(n);
		const hi = new Float32Array(n);
		nodes.forEach((node, i) => {
			pos[i * 3] = node.x;
			pos[i * 3 + 1] = node.y;
			pos[i * 3 + 2] = node.z;
			let c: Rgb = node.color;
			let k: number;
			if (node.hub) {
				c = mixRgb(node.color, [1, 1, 1], 0.3);
				k = 2.4;
			} else if (node.attachment) {
				k = 0.5;
			} else {
				k = 0.75 + 1.1 * Math.sqrt(node.degree / maxDeg);
			}
			col[i * 3] = c[0] * k;
			col[i * 3 + 1] = c[1] * k;
			col[i * 3 + 2] = c[2] * k;
			size[i] = node.size;
			kind[i] = node.hub ? 1 : 0;
			phase[i] = mulberry32(hashString(node.path))();
		});
		const geo = quadGeometry();
		geo.setAttribute("iPos", new THREE.InstancedBufferAttribute(pos, 3));
		geo.setAttribute("iColor", new THREE.InstancedBufferAttribute(col, 3));
		geo.setAttribute("iSize", new THREE.InstancedBufferAttribute(size, 1));
		geo.setAttribute("iKind", new THREE.InstancedBufferAttribute(kind, 1));
		geo.setAttribute("iPhase", new THREE.InstancedBufferAttribute(phase, 1));
		const hiAttr = new THREE.InstancedBufferAttribute(hi, 1);
		hiAttr.setUsage(THREE.DynamicDrawUsage);
		geo.setAttribute("iHi", hiAttr);
		geo.instanceCount = n;

		const mesh = new THREE.Mesh(
			geo,
			this.additive(GL.NODE_VERT, GL.NODE_FRAG, { uScale: this.uScale, uTime: this.uTime, uFocus: this.uFocus, uRes: this.uRes }),
		);
		mesh.frustumCulled = false;
		mesh.renderOrder = 4;
		mesh.layers.enable(BLOOM_LAYER);
		this.scene.add(mesh);
		return { hiArray: hi, hiAttr };
	}

	private buildHighlightLines(): THREE.LineSegments {
		const geo = new THREE.BufferGeometry();
		geo.setAttribute("position", new THREE.BufferAttribute(new Float32Array(0), 3));
		geo.setAttribute("color", new THREE.BufferAttribute(new Float32Array(0), 3));
		const mat = new THREE.LineBasicMaterial({
			vertexColors: true,
			transparent: true,
			opacity: 0.75,
			blending: THREE.AdditiveBlending,
			depthWrite: false,
		});
		const lines = new THREE.LineSegments(geo, mat);
		lines.frustumCulled = false;
		lines.visible = false;
		lines.renderOrder = 5;
		lines.layers.enable(BLOOM_LAYER);
		this.scene.add(lines);
		return lines;
	}

	/** Everything here lives on HOLE_LAYER and renders unlensed on top of the lensed galaxy. */
	private buildBlackHole(): { group: THREE.Group; disk: THREE.Mesh } {
		const onHole = (o: THREE.Object3D, bloom: boolean) => {
			o.layers.set(HOLE_LAYER);
			if (bloom) o.layers.enable(BLOOM_LAYER);
		};
		const group = new THREE.Group();
		group.rotation.order = "YXZ";
		this.scene.add(group);

		// Writes depth so the far half of the disk hides behind it; also occludes bloom.
		const horizon = new THREE.Mesh(new THREE.SphereGeometry(H, 48, 32), new THREE.MeshBasicMaterial({ color: 0x000000 }));
		horizon.renderOrder = 0;
		onHole(horizon, true);
		group.add(horizon);

		const inner = H * 1.5;
		const outer = H * 6.5;
		const disk = new THREE.Mesh(
			new THREE.RingGeometry(inner, outer, 256, 8),
			new THREE.ShaderMaterial({
				uniforms: {
					uTime: this.uTime,
					uInner: { value: inner },
					uOuter: { value: outer },
					uGain: { value: 1.5 },
					uBoost: this.uBoost,
					uCam: this.uCamLocal,
				},
				vertexShader: GL.PLANE_VERT,
				fragmentShader: GL.ACCRETION_FRAG,
				transparent: true,
				depthWrite: false,
				side: THREE.DoubleSide,
				blending: THREE.AdditiveBlending,
			}),
		);
		disk.rotation.x = -Math.PI / 2;
		disk.renderOrder = 2;
		onHole(disk, false);
		group.add(disk);

		// Orbiting debris, Keplerian speeds computed on the GPU, in the disk plane.
		const rng = mulberry32(5);
		const count = 5000;
		const pos = new Float32Array(count * 3);
		const col = new Float32Array(count * 3);
		const size = new Float32Array(count);
		const speed = new Float32Array(count);
		const hot: Rgb = [1, 0.85, 1];
		const cool: Rgb = [0.5, 0.35, 1];
		const span = H * 8.5 - inner;
		for (let i = 0; i < count; i++) {
			const t = Math.pow(rng(), 1.7);
			const r = inner + t * span;
			pos[i * 3] = r;
			pos[i * 3 + 1] = gauss(rng) * (0.5 + t * span * 0.04);
			pos[i * 3 + 2] = rng() * Math.PI * 2;
			const c = mixRgb(hot, cool, t);
			const b = (0.3 + rng() * 0.7) * (1.2 - t * 0.7);
			col[i * 3] = c[0] * b;
			col[i * 3 + 1] = c[1] * b;
			col[i * 3 + 2] = c[2] * b;
			size[i] = 1.4 + rng() * 2;
			speed[i] = 1.5 * Math.pow(inner / r, 1.5);
		}
		const sgeo = new THREE.BufferGeometry();
		sgeo.setAttribute("position", new THREE.BufferAttribute(pos, 3));
		sgeo.setAttribute("aColor", new THREE.BufferAttribute(col, 3));
		sgeo.setAttribute("aSize", new THREE.BufferAttribute(size, 1));
		sgeo.setAttribute("aSpeed", new THREE.BufferAttribute(speed, 1));
		const swarm = new THREE.Points(sgeo, this.additive(GL.SWARM_VERT, GL.SPARK_FRAG, { uScale: this.uScale, uTime: this.uTime }));
		swarm.frustumCulled = false;
		swarm.renderOrder = 3;
		onHole(swarm, false);
		group.add(swarm);

		const R = H * 2.8;
		const arc = new THREE.Mesh(
			new THREE.PlaneGeometry(R * 2, R * 2),
			this.additive(GL.PLANE_VERT, GL.ARC_FRAG, { uTime: this.uTime, uH: { value: H }, uR: { value: R }, uBoost: this.uBoost }),
		);
		arc.renderOrder = 4;
		onHole(arc, false);
		this.billboards.push(arc);
		this.scene.add(arc);

		const RR = H * 1.3;
		const ring = new THREE.Mesh(
			new THREE.PlaneGeometry(RR * 2, RR * 2),
			this.additive(GL.PLANE_VERT, GL.RING_FRAG, { uTime: this.uTime, uH: { value: H }, uBoost: this.uBoost }),
		);
		ring.renderOrder = 5;
		onHole(ring, true);
		this.billboards.push(ring);
		this.scene.add(ring);

		return { group, disk };
	}

	private buildLabels(): void {
		const { nodes, hubs, core, clusters } = this.graph;
		const add = (i: number, cls: string) => {
			const n = nodes[i];
			const el = this.host.labelLayer.createDiv({ cls, text: n.label });
			el.style.setProperty("--vg-c", n.css);
			el.style.display = "none";
			const label: Label = { el, node: i, title: false, x: n.x, y: n.y, z: n.z, shown: false, w: 0, h: 0 };
			this.labels.push(label);
			this.labelByNode.set(i, label);
		};
		// Order is placement priority: core, folder titles, then hubs by degree (hubs is sorted).
		if (core >= 0) add(core, "vg-label vg-label-core");
		for (const c of clusters) {
			const el = this.host.labelLayer.createDiv({ cls: "vg-cluster-title", text: c.name });
			el.style.setProperty("--vg-c", c.css);
			el.style.display = "none";
			this.labels.push({ el, node: -1, title: true, x: c.title[0], y: c.title[1], z: c.title[2], shown: false, w: 0, h: 0 });
		}
		for (const i of hubs) add(i, "vg-label");
	}

	// ----- interaction -----

	private listen(target: EventTarget, type: string, fn: EventListener): void {
		target.addEventListener(type, fn);
		this.domListeners.push([target, type, fn]);
	}

	private onControlsStart = (): void => {
		this.interacting = true;
		this.flight = null;
		this.autoRotate = false;
		window.clearTimeout(this.resumeTimer);
	};

	private onControlsEnd = (): void => {
		this.interacting = false;
		this.scheduleResume(2500);
	};

	private scheduleResume(ms: number): void {
		window.clearTimeout(this.resumeTimer);
		this.resumeTimer = window.setTimeout(() => {
			if (!this.interacting && !this.flight) this.autoRotate = true;
		}, ms);
	}

	private onPointerMove(e: PointerEvent): void {
		const rect = this.renderer.domElement.getBoundingClientRect();
		this.mouse.x = e.clientX - rect.left;
		this.mouse.y = e.clientY - rect.top;
		this.mouse.inside = true;
		if (!this.mouse.down) this.updateHover();
	}

	private onPointerDown(e: PointerEvent): void {
		this.mouse.down = true;
		this.mouse.downX = e.clientX;
		this.mouse.downY = e.clientY;
	}

	private onPointerUp(e: PointerEvent): void {
		this.mouse.down = false;
		if (e.button !== 0) return;
		if (Math.hypot(e.clientX - this.mouse.downX, e.clientY - this.mouse.downY) > 5) return;
		const i = this.hovered;
		if (i < 0) {
			this.clearSelection();
			return;
		}
		// Fly to the star, then open its note on arrival.
		const path = this.graph.nodes[i].path;
		this.focusNode(i);
		if (this.flight) this.flight.done = () => this.host.openNote(path);
		else this.host.openNote(path);
	}

	private onPointerLeave(): void {
		this.mouse.inside = false;
		this.mouse.down = false;
		this.setHovered(-1);
	}

	private pick(): number {
		const { nodes } = this.graph;
		const cam = this.camera.position;
		let best = -1;
		let bestD = Infinity;
		for (let i = 0; i < nodes.length; i++) {
			const n = nodes[i];
			this.tmp.set(n.x, n.y, n.z).project(this.camera);
			if (this.tmp.z > 1 || this.tmp.z < -1) continue;
			const dx = (this.tmp.x + 1) * 0.5 * this.width - this.mouse.x;
			const dy = (1 - this.tmp.y) * 0.5 * this.height - this.mouse.y;
			const d = dx * dx + dy * dy;
			const dist = Math.max(1, Math.hypot(n.x - cam.x, n.y - cam.y, n.z - cam.z));
			const radius = n.core ? (H * 1.25 * this.scaleCss) / dist : Math.max(n.hub ? 9 : 6, ((n.size * this.scaleCss) / dist) * 0.35);
			if (d < radius * radius && d < bestD) {
				bestD = d;
				best = i;
			}
		}
		return best;
	}

	private updateHover(): void {
		if (!this.mouse.inside || this.width < 2) return;
		this.setHovered(this.pick());
		if (this.hovered >= 0) {
			this.host.tooltip.style.transform = `translate(${this.mouse.x + 16}px, ${this.mouse.y + 14}px)`;
		}
	}

	private setHovered(i: number): void {
		if (i === this.hovered) return;
		this.hovered = i;
		const tip = this.host.tooltip;
		this.renderer.domElement.style.cursor = i >= 0 ? "pointer" : "";
		if (i >= 0) {
			const n = this.graph.nodes[i];
			const folder = n.path.includes("/") ? n.path.slice(0, n.path.lastIndexOf("/")) : "Vault root";
			tip.empty();
			tip.createDiv({ cls: "vg-tooltip-name", text: n.label });
			tip.createDiv({ cls: "vg-tooltip-meta", text: `${n.core ? "Core · " : ""}${folder} · ${n.degree} link${n.degree === 1 ? "" : "s"}` });
			tip.style.setProperty("--vg-c", n.css);
			tip.classList.add("is-visible");
		} else {
			tip.classList.remove("is-visible");
		}
		this.updateFocus();
	}

	private updateFocus(): void {
		const f = this.hovered >= 0 ? this.hovered : this.selected;
		if (f === this.focused) return;
		this.focused = f;
		const { nodes, adj } = this.graph;

		for (const i of this.lit) {
			this.hiArray[i] = 0;
			const l = this.labelByNode.get(i);
			if (l) l.el.classList.remove("is-lit", "is-focus");
		}
		this.lit = [];
		const neighbors = f >= 0 ? adj[f] : [];
		if (f >= 0) {
			this.hiArray[f] = 1;
			this.lit.push(f);
			for (const j of neighbors) {
				this.hiArray[j] = 0.55;
				this.lit.push(j);
			}
			for (const i of this.lit) this.labelByNode.get(i)?.el.classList.add("is-lit");
			this.labelByNode.get(f)?.el.classList.add("is-focus");
		}
		this.hiAttr.needsUpdate = true;
		this.host.labelLayer.classList.toggle("has-focus", f >= 0);

		// Rebuild the highlighted link set (small: one node's neighborhood).
		const pos = new Float32Array(neighbors.length * 6);
		const col = new Float32Array(neighbors.length * 6);
		if (f >= 0) {
			const a = nodes[f];
			neighbors.forEach((j, k) => {
				const b = nodes[j];
				pos.set([a.x, a.y, a.z, b.x, b.y, b.z], k * 6);
				col.set([a.color[0] * 0.8, a.color[1] * 0.8, a.color[2] * 0.8, b.color[0] * 0.45, b.color[1] * 0.45, b.color[2] * 0.45], k * 6);
			});
		}
		const geo = new THREE.BufferGeometry();
		geo.setAttribute("position", new THREE.BufferAttribute(pos, 3));
		geo.setAttribute("color", new THREE.BufferAttribute(col, 3));
		this.hiLines.geometry.dispose();
		this.hiLines.geometry = geo;
		this.hiLines.visible = neighbors.length > 0;

		const fl = this.focusLabel;
		if (f >= 0 && !this.labelByNode.has(f)) {
			const n = nodes[f];
			fl.node = f;
			fl.x = n.x;
			fl.y = n.y;
			fl.z = n.z;
			fl.el.setText(n.label);
			fl.el.style.setProperty("--vg-c", n.css);
			fl.w = 0;
		} else {
			fl.node = -1;
			this.setLabelShown(fl, false);
		}
	}

	// ----- camera -----

	private startFlight(toPos: THREE.Vector3, toTarget: THREE.Vector3, duration: number, ease: (t: number) => number, arc: number): void {
		window.clearTimeout(this.resumeTimer);
		this.autoRotate = false;
		this.flight = {
			elapsed: 0,
			duration,
			fromPos: this.camera.position.clone(),
			toPos,
			fromTarget: this.controls.target.clone(),
			toTarget,
			arc,
			ease,
		};
	}

	private flyTo(i: number): void {
		const n = this.graph.nodes[i];
		const target = new THREE.Vector3(n.x, n.y, n.z);
		const dir = this.camera.position.clone().sub(this.controls.target);
		if (dir.lengthSq() < 1e-6) dir.set(0, 0.4, 1);
		dir.normalize();
		dir.y = Math.max(dir.y, 0.3);
		dir.normalize();
		const dist = n.core ? H * 11 : n.hub ? 150 : 95;
		const toPos = target.clone().addScaledVector(dir, dist);
		const travel = this.camera.position.distanceTo(toPos);
		this.startFlight(toPos, target, THREE.MathUtils.clamp(0.9 + travel / 1800, 1.1, 2.2), easeInOut, travel * 0.08);
	}

	// ----- frame loop -----

	private resize(): void {
		const w = Math.max(1, Math.floor(this.host.canvasHost.clientWidth));
		const h = Math.max(1, Math.floor(this.host.canvasHost.clientHeight));
		if (w === this.width && h === this.height) return;
		this.width = w;
		this.height = h;
		const pr = this.renderer.getPixelRatio();
		this.renderer.setSize(w, h, false);
		this.sceneRT.setSize(Math.floor(w * pr), Math.floor(h * pr));
		this.holeRT.setSize(Math.floor(w * pr), Math.floor(h * pr));
		this.bloomComposer.setSize(Math.ceil(w / 2), Math.ceil(h / 2));
		this.camera.aspect = w / h;
		this.camera.updateProjectionMatrix();
		this.uRes.value.set(Math.floor(w * pr), Math.floor(h * pr));
		this.scaleCss = h / (2 * Math.tan(THREE.MathUtils.degToRad(this.camera.fov) / 2));
		this.uScale.value = this.scaleCss * pr;
	}

	private frame = (now: number): void => {
		if (this.disposed) return;
		this.raf = requestAnimationFrame(this.frame);
		const dt = Math.min(0.05, Math.max(0, (now - this.last) / 1000));
		this.last = now;
		if (this.width < 2 || !this.host.canvasHost.isShown()) return;

		this.age += dt;
		this.uTime.value += dt;
		const k = Math.min(1, dt * 8);
		this.uFocus.value += ((this.focused >= 0 ? 1 : 0) - this.uFocus.value) * k;
		this.uDim.value = 1 - 0.3 * this.uFocus.value;
		this.uBoost.value += ((this.focused === this.graph.core ? 1 : 0) - this.uBoost.value) * k;
		this.linkMat.opacity = LINK_OPACITY * (1 - 0.75 * this.uFocus.value);
		this.postMat.uniforms.uExposure.value = EXPOSURE * smooth(0, 1.8, this.age);

		const f = this.flight;
		if (f) {
			f.elapsed += dt;
			const t = f.ease(Math.min(1, f.elapsed / f.duration));
			this.controls.target.lerpVectors(f.fromTarget, f.toTarget, t);
			if (f.sphFrom && f.sphTo) {
				const a = f.sphFrom;
				const b = f.sphTo;
				this.sph.set(a.radius * Math.pow(b.radius / a.radius, t), a.phi + (b.phi - a.phi) * t, a.theta + (b.theta - a.theta) * t);
				this.camera.position.setFromSpherical(this.sph).add(this.controls.target);
			} else {
				this.camera.position.lerpVectors(f.fromPos, f.toPos, t);
				this.camera.position.y += Math.sin(Math.PI * t) * f.arc;
			}
			if (f.elapsed >= f.duration) {
				this.flight = null;
				this.scheduleResume(4000);
				f.done?.();
				// Opening a note can replace this view and dispose the stage.
				if (this.disposed) return;
			}
		}
		this.controls.autoRotate = this.autoRotate && this.hovered < 0;
		this.controls.update();
		this.baseQuat.copy(this.camera.quaternion);
		this.camera.rotateZ(ROLL);
		this.camera.updateMatrixWorld();

		const cam = this.camera.position;
		this.sky.position.copy(cam);
		for (const b of this.billboards) b.quaternion.copy(this.baseQuat);
		// The hole's disk turns with the camera so it always reads at a cinematic, near edge-on angle.
		const elev = Math.atan2(cam.y, Math.hypot(cam.x, cam.z));
		this.hole.rotation.set(THREE.MathUtils.clamp(DISK_VIEW_TILT - elev, -1.0, 0.5), Math.atan2(cam.x, cam.z), 0);
		this.hole.updateMatrixWorld(true);
		this.uCamLocal.value.copy(cam);
		this.accretion.worldToLocal(this.uCamLocal.value);

		if (this.mouse.inside && !this.mouse.down) this.updateHover();
		this.updateLabels();
		this.renderFrame();
	};

	private renderFrame(): void {
		const r = this.renderer;
		const cam = this.camera;

		cam.layers.set(BLOOM_LAYER);
		this.bloomComposer.render();

		cam.layers.set(0);
		r.setRenderTarget(this.sceneRT);
		r.clear();
		r.render(this.scene, cam);

		cam.layers.set(HOLE_LAYER);
		r.setRenderTarget(this.holeRT);
		r.clear();
		r.render(this.scene, cam);
		cam.layers.set(0);

		// Screen-space shadow of the hole, in drawing-buffer pixels, for the lens and the bloom cut-out.
		const u = this.postMat.uniforms;
		const p = this.tmp.set(0, 0, 0).project(cam);
		const dist = cam.position.length();
		if (p.z > 1 || p.z < -1 || dist < H * 2.5) {
			u.uHoleR.value = 0;
		} else {
			(u.uHoleC.value as THREE.Vector2).set((p.x + 1) * 0.5 * this.uRes.value.x, (p.y + 1) * 0.5 * this.uRes.value.y);
			u.uHoleR.value = (H * this.uScale.value) / dist;
		}
		u.tBloom.value = this.bloomComposer.readBuffer.texture;

		r.setRenderTarget(null);
		r.render(this.post, this.postCam);
	}

	private setLabelShown(l: Label, show: boolean): void {
		if (show === l.shown) return;
		l.el.style.display = show ? "" : "none";
		l.shown = show;
	}

	private rectFree(x: number, y: number, w: number, h: number): boolean {
		if (x < 2 || y < 2 || x + w > this.width - 2 || y + h > this.height - 2) return false;
		const p = this.placed;
		for (let k = 0; k < p.length; k += 4) {
			if (x < p[k + 2] && x + w > p[k] && y < p[k + 3] && y + h > p[k + 1]) return false;
		}
		return true;
	}

	/** Places a label in the first free slot around its anchor; hides it if every slot overlaps. */
	private layoutLabel(l: Label, force: boolean): void {
		const p = this.tmp.set(l.x, l.y, l.z).project(this.camera);
		if (p.z > 1 || p.z < -1 || Math.abs(p.x) > 1.1 || Math.abs(p.y) > 1.1) {
			this.setLabelShown(l, false);
			return;
		}
		const dist = Math.max(1, this.camera.position.distanceTo(this.tmp2.set(l.x, l.y, l.z)));
		let opacity: number;
		if (l.title) {
			// Folder titles read from afar and step aside once the camera is inside the cluster.
			opacity = smooth(260, 900, dist);
			if (opacity < 0.05) {
				this.setLabelShown(l, false);
				return;
			}
		} else {
			opacity = Math.min(1, Math.max(0.4, 1.75 - dist / 2600));
		}
		if (l.w === 0) {
			l.el.style.display = "";
			l.w = l.el.offsetWidth;
			l.h = l.el.offsetHeight;
			l.el.style.display = l.shown ? "" : "none";
			if (l.w === 0) return;
		}
		const sx = (p.x + 1) * 0.5 * this.width;
		const sy = (1 - p.y) * 0.5 * this.height;
		const { w, h } = l;
		let slots: number[];
		if (l.title) {
			slots = [sx - w / 2, sy - h / 2, sx - w / 2, sy - h * 1.7, sx - w / 2, sy + h * 0.7];
		} else {
			const n = this.graph.nodes[l.node];
			const off = n.core ? (H * 2.1 * this.scaleCss) / dist + 4 : Math.max(5, ((n.size * this.scaleCss) / dist) * 0.25) + 4;
			// below, above, right, left
			slots = [sx - w / 2, sy + off, sx - w / 2, sy - off - h, sx + off, sy - h / 2, sx - off - w, sy - h / 2];
		}
		const count = slots.length / 2;
		let s = 0;
		while (s < count && !force && !this.rectFree(slots[s * 2], slots[s * 2 + 1], w, h)) s++;
		if (s === count) {
			this.setLabelShown(l, false);
			return;
		}
		const x = slots[s * 2];
		const y = slots[s * 2 + 1];
		this.placed.push(x - 4, y - 3, x + w + 4, y + h + 3);
		l.el.style.transform = `translate3d(${x.toFixed(1)}px, ${y.toFixed(1)}px, 0)`;
		l.el.style.opacity = opacity.toFixed(2);
		this.setLabelShown(l, true);
	}

	private updateLabels(): void {
		// Higher priority claims screen space first: the focused note, then core, folder titles, hubs by degree.
		this.placed.length = 0;
		const f = this.focused;
		let first: Label | undefined;
		if (f >= 0) first = this.labelByNode.get(f) ?? (this.focusLabel.node === f ? this.focusLabel : undefined);
		if (first) this.layoutLabel(first, true);
		for (const l of this.labels) if (l !== first) this.layoutLabel(l, false);
	}
}

// ---------- view ----------

class GalaxyView extends ItemView {
	navigation = false;
	private plugin: VaultGalaxyPlugin;
	private stage: GalaxyStage | null = null;
	private isOpen = false;
	private canvasHost!: HTMLElement;
	private labelLayer!: HTMLElement;
	private tooltip!: HTMLElement;
	private input!: HTMLInputElement;
	private results!: HTMLElement;
	private statsEl!: HTMLElement;
	private legendEl!: HTMLElement;
	private messageEl!: HTMLElement;
	private matches: number[] = [];
	private active = 0;

	constructor(leaf: WorkspaceLeaf, plugin: VaultGalaxyPlugin) {
		super(leaf);
		this.plugin = plugin;
	}

	getViewType(): string {
		return VIEW_TYPE;
	}

	getDisplayText(): string {
		return "Vault Galaxy";
	}

	getIcon(): string {
		return "sparkles";
	}

	async onOpen(): Promise<void> {
		this.isOpen = true;
		const root = this.contentEl;
		root.empty();
		root.addClass("vg-view");

		this.canvasHost = root.createDiv({ cls: "vg-canvas-host" });
		this.labelLayer = root.createDiv({ cls: "vg-labels" });
		this.tooltip = root.createDiv({ cls: "vg-tooltip" });

		const search = root.createDiv({ cls: "vg-search" });
		this.input = search.createEl("input", { cls: "vg-search-input", type: "text", placeholder: "Search notes…" });
		this.input.spellcheck = false;
		this.results = search.createDiv({ cls: "vg-results" });
		this.registerDomEvent(this.input, "input", () => this.onSearchInput());
		this.registerDomEvent(this.input, "keydown", (e) => this.onSearchKey(e));
		this.registerDomEvent(this.input, "blur", () => this.results.removeClass("is-open"));
		this.registerDomEvent(this.input, "focus", () => this.onSearchInput());

		const bar = root.createDiv({ cls: "vg-toolbar" });
		this.statsEl = bar.createSpan({ cls: "vg-stats" });
		const rebuild = bar.createEl("button", { cls: "vg-btn", text: "Rebuild" });
		this.registerDomEvent(rebuild, "click", () => this.rebuild());

		this.legendEl = root.createDiv({ cls: "vg-legend" });
		this.messageEl = root.createDiv({ cls: "vg-message" });

		this.app.workspace.onLayoutReady(() => {
			if (this.isOpen) this.rebuild();
		});
	}

	async onClose(): Promise<void> {
		this.isOpen = false;
		this.stage?.dispose();
		this.stage = null;
		this.contentEl.empty();
	}

	rebuild(): void {
		if (!this.isOpen) return;
		this.stage?.dispose();
		this.stage = null;
		this.legendEl.empty();
		this.statsEl.setText("");
		this.messageEl.removeClass("is-visible");
		this.results.removeClass("is-open");

		const graph = buildGraph(this.app, this.plugin.excludedFolders());
		if (graph.nodes.length === 0) {
			this.showMessage("No notes to show. Check the excluded folders in settings.");
			return;
		}
		try {
			this.stage = new GalaxyStage(graph, {
				canvasHost: this.canvasHost,
				labelLayer: this.labelLayer,
				tooltip: this.tooltip,
				openNote: (path) => void this.app.workspace.openLinkText(path, "", false),
			});
		} catch (err) {
			console.error("Vault Galaxy: failed to start WebGL", err);
			this.canvasHost.empty();
			this.labelLayer.empty();
			this.showMessage("Vault Galaxy could not start WebGL.");
			return;
		}

		this.statsEl.setText(`${graph.nodes.length} notes · ${graph.edges.length / 2} links`);
		this.renderLegend(graph);
	}

	private showMessage(text: string): void {
		this.messageEl.setText(text);
		this.messageEl.addClass("is-visible");
	}

	private renderLegend(graph: Graph): void {
		const rows: Array<[string, string, number]> = graph.clusters.map((c) => [c.name, c.css, c.members.length]);
		if (graph.rootMembers.length > 0) rows.push(["Root", ROOT_COLOR, graph.rootMembers.length]);
		for (const [name, css, count] of rows) {
			const row = this.legendEl.createDiv({ cls: "vg-legend-row" });
			row.style.setProperty("--vg-c", css);
			row.createSpan({ cls: "vg-dot" });
			row.createSpan({ cls: "vg-legend-name", text: name });
			row.createSpan({ cls: "vg-legend-count", text: String(count) });
		}
	}

	private onSearchInput(): void {
		const q = this.input.value.trim().toLowerCase();
		const stage = this.stage;
		if (!q || !stage) {
			this.matches = [];
			this.results.removeClass("is-open");
			return;
		}
		const scored: Array<[number, number]> = [];
		stage.graph.nodes.forEach((n, i) => {
			const p = n.name.toLowerCase().indexOf(q);
			if (p < 0 && !n.path.toLowerCase().includes(q)) return;
			const rank = p === 0 ? 0 : p > 0 ? 1 : 2;
			scored.push([i, rank * 1e6 - n.degree]);
		});
		scored.sort((a, b) => a[1] - b[1]);
		this.matches = scored.slice(0, 8).map(([i]) => i);
		this.active = 0;
		this.renderResults();
	}

	private renderResults(): void {
		const stage = this.stage;
		this.results.empty();
		if (!stage || this.matches.length === 0) {
			this.results.removeClass("is-open");
			return;
		}
		this.matches.forEach((i, k) => {
			const n = stage.graph.nodes[i];
			const row = this.results.createDiv({ cls: "vg-result" + (k === this.active ? " is-active" : "") });
			row.style.setProperty("--vg-c", n.css);
			row.createSpan({ cls: "vg-dot" });
			row.createSpan({ cls: "vg-result-name", text: n.label });
			row.createSpan({ cls: "vg-result-folder", text: n.top || "root" });
			row.addEventListener("mousedown", (e) => {
				e.preventDefault();
				this.choose(i);
			});
		});
		this.results.addClass("is-open");
	}

	private onSearchKey(e: KeyboardEvent): void {
		if (e.key === "ArrowDown" || e.key === "ArrowUp") {
			if (this.matches.length === 0) return;
			e.preventDefault();
			const step = e.key === "ArrowDown" ? 1 : -1;
			this.active = (this.active + step + this.matches.length) % this.matches.length;
			this.renderResults();
		} else if (e.key === "Enter") {
			e.preventDefault();
			const i = this.matches[this.active];
			if (i !== undefined) this.choose(i);
		} else if (e.key === "Escape") {
			e.preventDefault();
			this.input.value = "";
			this.matches = [];
			this.results.removeClass("is-open");
			this.stage?.clearSelection();
			this.input.blur();
		}
	}

	private choose(i: number): void {
		const stage = this.stage;
		if (!stage) return;
		this.input.value = stage.graph.nodes[i].label;
		this.results.removeClass("is-open");
		stage.focusNode(i);
	}
}

// ---------- settings ----------

class GalaxySettingTab extends PluginSettingTab {
	private owner: VaultGalaxyPlugin;

	constructor(app: App, plugin: VaultGalaxyPlugin) {
		super(app, plugin);
		this.owner = plugin;
	}

	display(): void {
		const { containerEl } = this;
		containerEl.empty();

		new Setting(containerEl)
			.setName("Excluded folders")
			.setDesc("One folder per line, matched from the vault root. Notes inside these folders are left out of the galaxy.")
			.addTextArea((text) => {
				text
					.setPlaceholder("attachments/")
					.setValue(this.owner.settings.excludedFolders)
					.onChange(async (value) => {
						this.owner.settings.excludedFolders = value;
						await this.owner.saveSettings();
						this.owner.scheduleRefresh();
					});
				text.inputEl.rows = 8;
				text.inputEl.addClass("vg-settings-textarea");
			});

		new Setting(containerEl)
			.setName("Restore defaults")
			.setDesc("Reset the excluded folders list.")
			.addButton((btn) =>
				btn.setButtonText("Restore").onClick(async () => {
					this.owner.settings.excludedFolders = DEFAULT_SETTINGS.excludedFolders;
					await this.owner.saveSettings();
					this.owner.scheduleRefresh();
					this.display();
				}),
			);
	}
}

// ---------- plugin ----------

export default class VaultGalaxyPlugin extends Plugin {
	settings: GalaxySettings = { ...DEFAULT_SETTINGS };
	private refreshTimer = 0;

	async onload(): Promise<void> {
		await this.loadSettings();
		this.registerView(VIEW_TYPE, (leaf) => new GalaxyView(leaf, this));
		this.addRibbonIcon("sparkles", "Open Vault Galaxy", () => {
			void this.activateView();
		});
		this.addCommand({
			id: "open-vault-galaxy",
			name: "Open Vault Galaxy",
			callback: () => {
				void this.activateView();
			},
		});
		this.addSettingTab(new GalaxySettingTab(this.app, this));
	}

	onunload(): void {
		window.clearTimeout(this.refreshTimer);
	}

	excludedFolders(): string[] {
		return normalizeFolders(this.settings.excludedFolders);
	}

	async loadSettings(): Promise<void> {
		this.settings = Object.assign({}, DEFAULT_SETTINGS, await this.loadData());
	}

	async saveSettings(): Promise<void> {
		await this.saveData(this.settings);
	}

	scheduleRefresh(): void {
		window.clearTimeout(this.refreshTimer);
		this.refreshTimer = window.setTimeout(() => {
			for (const leaf of this.app.workspace.getLeavesOfType(VIEW_TYPE)) {
				if (leaf.view instanceof GalaxyView) leaf.view.rebuild();
			}
		}, 600);
	}

	async activateView(): Promise<void> {
		const { workspace } = this.app;
		const existing = workspace.getLeavesOfType(VIEW_TYPE)[0];
		if (existing) {
			void workspace.revealLeaf(existing);
			return;
		}
		const leaf = workspace.getLeaf("tab");
		await leaf.setViewState({ type: VIEW_TYPE, active: true });
		void workspace.revealLeaf(leaf);
	}
}
