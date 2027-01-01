// node tools/musiques.js (il faut ffmpeg) : les musiques du début, et le moteur de la voiture noire.
// Un seul air, celui de Papa, joué de trois façons : la nuit de la disparition (mineur, boîte à musique), l'enfance
// (vif, marimba), et ses disquettes (doux, piano électrique). Chaque morceau est rendu en rond : ce qui résonne encore à
// la fin est ajouté au début, donc la boucle ne s'entend pas.
const { execFileSync } = require('child_process');
const path = require('path');
const ASSETS = path.join(__dirname, '..', 'assets');
const RATE = 44100;
const TAU = Math.PI * 2;

const STEPS = { C: 0, D: 2, E: 4, F: 5, G: 7, A: 9, B: 11 };
// « Eb4 » → Hz
const hz = n => 440 * 2 ** ((STEPS[n[0]] + (n[1] === '#' ? 1 : n[1] === 'b' ? -1 : 0) + 12 * (Number(n.at(-1)) - 4) - 9) / 12);

// Une ligne par mesure à trois temps ; « - » tient la note d'avant. Accord : la basse, puis les notes.
const MAJOR = {
	air: 'B4 - D5|A4 - D5|G4 - B4|E5 D5 C5|D5 - B4|C5 B4 A4|A4 - F#4|A4 - -|B4 - D5|F#5 - D#5|E5 - G5|F5 E5 D5|E5 - C5|Eb5 - C5|D5 B4 A4|G4 - -',
	accords: 'G2 G3 B3 D4|F#2 F#3 A3 D4|E2 G3 B3 E4|C3 G3 C4 E4|B2 G3 B3 D4|A2 G3 A3 C4|D3 F#3 A3 C4|D2 F#3 A3 D4|G2 G3 B3 D4|B2 F#3 A3 D#4|E2 G3 B3 E4|G2 F3 B3 D4|C3 G3 C4 E4|C3 G3 C4 Eb4|D3 F#3 B3 D4|G2 G3 B3 D4',
};
const MINOR = {
	air: 'Bb4 - D5|A4 - D5|G4 - Bb4|Eb5 D5 C5|D5 - Bb4|C5 Bb4 A4|A4 - F#4|A4 - -|Bb4 - D5|F5 - D5|G5 - Eb5|F5 Eb5 C5|Eb5 - C5|D5 - Bb4|A4 C5 F#4|G4 - -',
	accords: 'G2 G3 Bb3 D4|F#2 F#3 A3 D4|F2 G3 Bb3 D4|Eb2 G3 Bb3 Eb4|D2 G3 Bb3 D4|C3 G3 C4 Eb4|D3 F#3 A3 C4|D2 F#3 A3 D4|G2 G3 Bb3 D4|Bb2 F3 Bb3 D4|Eb2 G3 Bb3 Eb4|F2 F3 A3 C4|C3 G3 C4 Eb4|G2 G3 Bb3 D4|D2 F#3 A3 C4|G2 G3 Bb3 D4',
};
const read = copy => copy.split('|').map(bar => bar.trim().split(/\s+/));

// Les instruments : (temps depuis l'attaque, durée de la note, fréquence) → échantillon.
const soft = (t, up) => Math.min(1, t / up);
const VOICES = {
	boite: { tail: 2.6, play: (t, d, f) => soft(t, 0.002) * (Math.exp(-t * 2.3) * Math.sin(TAU * f * t) + 0.35 * Math.exp(-t * 5) * Math.sin(TAU * f * 3.01 * t) + 0.12 * Math.exp(-t * 14) * Math.sin(TAU * f * 6.2 * t)) },
	piano: { tail: 1.8, play: (t, d, f) => soft(t, 0.004) * Math.exp(-t * 1.5) * (t > d ? Math.exp(-(t - d) * 5) : 1) * Math.sin(TAU * f * t + 1.1 * Math.exp(-t * 4) * Math.sin(TAU * f * t) + 0.25 * Math.exp(-t * 18) * Math.sin(TAU * f * 14 * t)) * (1 + 0.10 * Math.sin(TAU * 4.6 * t)) },
	marimba: { tail: 0.7, play: (t, d, f) => soft(t, 0.002) * (Math.exp(-t * 7) * Math.sin(TAU * f * t) + 0.30 * Math.exp(-t * 22) * Math.sin(TAU * f * 3.93 * t) + 0.08 * Math.exp(-t * 60) * Math.sin(TAU * f * 9.2 * t)) },
	nappe: { tail: 1.6, play: (t, d, f) => { let s = 0; for (const [k, a] of [[1, 1], [2, 0.32], [3, 0.14], [4, 0.05]]) s += a * (Math.sin(TAU * f * k * 1.0025 * t) + Math.sin(TAU * f * k * 0.9975 * t + 1)); return 0.4 * s * Math.min(1, t / 0.7) * (t > d ? Math.max(0, 1 - (t - d) / 1.5) : 1); } },
	basse: { tail: 0.5, play: (t, d, f) => soft(t, 0.012) * Math.exp(-t * 1.1) * (t > d ? Math.exp(-(t - d) * 9) : 1) * (Math.sin(TAU * f * t) + 0.3 * Math.sin(TAU * f * 2 * t)) },
	corde: { tail: 0.4, play: (t, d, f) => soft(t, 0.004) * Math.exp(-t * 6.5) * (Math.sin(TAU * f * t) + 0.45 * Math.sin(TAU * f * 2 * t) + 0.2 * Math.sin(TAU * f * 3 * t)) },
	balai: { tail: 0.2, play: t => Math.exp(-t * 34) * (Math.random() * 2 - 1) },
};

class Tape {
	constructor(seconds) {
		this.n = Math.round(seconds * RATE);
		this.left = new Float64Array(this.n);
		this.right = new Float64Array(this.n);
	}

	// « pan » : de -1, à gauche, à 1. Ce qui dépasse la fin revient au début.
	note(voice, at, long, note, loud, pan = 0) {
		const { tail, play } = VOICES[voice];
		const from = Math.round(at * RATE);
		const count = Math.round((long + tail) * RATE);
		const f = note ? hz(note) : 0;
		const l = loud * Math.sqrt((1 - pan) / 2);
		const r = loud * Math.sqrt((1 + pan) / 2);
		for (let i = 0; i < count; i++) {
			// Les vingt dernières millisecondes s'éteignent : jamais de clic.
			const s = play(i / RATE, long, f) * Math.min(1, (count - i) / (0.02 * RATE));
			const k = (from + i) % this.n;
			this.left[k] += s * l;
			this.right[k] += s * r;
		}
	}

	// Une petite pièce autour ; deux tours, pour que la fin résonne aussi dans le début.
	room(wet) {
		for (const [side, skew] of [[this.left, 0], [this.right, 23]]) {
			const out = new Float64Array(this.n);
			for (const [late, back] of [[1557, 0.80], [1617, 0.79], [1491, 0.81], [1422, 0.82], [1277, 0.83], [1356, 0.82]]) {
				const line = new Float64Array(late + skew);
				let at = 0, low = 0;
				for (let turn = 0; turn < 2; turn++) {
					for (let i = 0; i < this.n; i++) {
						const heard = line[at];
						low = heard * 0.72 + low * 0.28;
						line[at] = side[i] + low * back;
						at = (at + 1) % line.length;
						if (turn) out[i] += heard / 6;
					}
				}
			}
			for (let i = 0; i < this.n; i++) side[i] += out[i] * wet;
		}
	}

	// « top » : passe-bas en Hz, pour ce qui sort d'un vieil appareil.
	save(file, peak, top = 0) {
		if (top) {
			const k = 1 - Math.exp(-TAU * top / RATE);
			for (const side of [this.left, this.right]) {
				let low = 0;
				for (let i = 0; i < this.n * 2; i++) {
					low += (side[i % this.n] - low) * k;
					if (i >= this.n) side[i - this.n] = low;
				}
			}
		}
		let high = 0;
		for (let i = 0; i < this.n; i++) high = Math.max(high, Math.abs(this.left[i]), Math.abs(this.right[i]));
		const bytes = Buffer.alloc(this.n * 4);
		for (let i = 0; i < this.n; i++) {
			bytes.writeInt16LE(Math.round(this.left[i] / high * peak * 32767), i * 4);
			bytes.writeInt16LE(Math.round(this.right[i] / high * peak * 32767), i * 4 + 2);
		}
		execFileSync('ffmpeg', ['-loglevel', 'error', '-y', '-f', 's16le', '-ar', RATE, '-ac', 2, '-i', '-', '-c:a', 'libvorbis', '-q:a', 4, path.join(ASSETS, file)], { input: bytes });
		console.log(file, (this.n / RATE).toFixed(2) + ' s');
	}
}

// L'air, mesure par mesure : chaque note dure jusqu'à la suivante.
function sing(tape, voice, bars, beat, from, loud, pan, octave = 0) {
	bars.forEach((bar, m) => bar.forEach((note, i) => {
		if (note === '-') return;
		let long = 1;
		while (bar[i + long] === '-') long++;
		const played = octave ? note.slice(0, -1) + (Number(note.at(-1)) + octave) : note;
		// Un rien en retard, jamais deux fois pareil : quelqu'un joue.
		tape.note(voice, from + (m * 3 + i) * beat + 0.012 * Math.abs(Math.sin(m * 7.3 + i * 2.1)), long * beat, played, loud * (i ? 0.82 : 1), pan);
	}));
}

function night() {
	const beat = 60 / 72, air = read(MINOR.air), chords = read(MINOR.accords), half = 48 * beat;
	const tape = new Tape(half * 2);
	for (let turn = 0; turn < 2; turn++) {
		chords.forEach(([low, ...notes], m) => {
			const at = turn * half + m * 3 * beat;
			tape.note('basse', at, 2.8 * beat, low, 0.42);
			notes.forEach((n, i) => tape.note('nappe', at, 2.9 * beat, n, 0.11, (i - 1) * 0.6));
			// Au second tour, la boîte à musique remplit les trous.
			if (turn) [1, 1.5, 2, 2.5].forEach((b, i) => tape.note('boite', at + b * beat, beat, notes[i % 3].slice(0, -1) + (Number(notes[i % 3].at(-1)) + 1), 0.10, 0.5));
		});
		sing(tape, 'boite', air, beat, turn * half, 0.42, -0.15, turn);
	}
	tape.room(0.55);
	tape.save('music/nuit_noire.ogg', 0.38);
}

function childhood() {
	const beat = 60 / 138, air = read(MAJOR.air), chords = read(MAJOR.accords), half = 48 * beat;
	const tape = new Tape(half * 3);
	for (let turn = 0; turn < 3; turn++) {
		chords.forEach(([low, ...notes], m) => {
			const at = turn * half + m * 3 * beat;
			tape.note('corde', at, beat, low.slice(0, -1) + (Number(low.at(-1)) + 1), 0.55);
			tape.note('basse', at, 0.8 * beat, low, 0.34);
			for (const b of [1, 2]) {
				notes.slice(1).forEach((n, i) => tape.note('corde', at + b * beat, beat, n, 0.16, 0.45 - 0.9 * i));
				tape.note('balai', at + b * beat, 0.1, null, 0.035, 0.3);
			}
			if (turn === 1) [0, 0.5, 1, 1.5, 2, 2.5].forEach((b, i) => tape.note('marimba', at + b * beat, beat, notes[[0, 1, 2, 1, 2, 1][i]].slice(0, -1) + (Number(notes[[0, 1, 2, 1, 2, 1][i]].at(-1)) + 1), 0.13, -0.6));
		});
		sing(tape, turn === 1 ? 'boite' : 'marimba', air, beat, turn * half, turn === 1 ? 0.30 : 0.52, 0.1, turn === 2 ? 1 : 0);
		if (turn === 2) sing(tape, 'corde', air, beat, turn * half, 0.24, -0.3);
	}
	tape.room(0.28);
	tape.save('music/petites_pattes.ogg', 0.46);
}

function father() {
	const beat = 60 / 84, air = read(MAJOR.air), chords = read(MAJOR.accords), half = 48 * beat;
	const tape = new Tape(half * 2);
	for (let turn = 0; turn < 2; turn++) {
		chords.forEach(([low, ...notes], m) => {
			const at = turn * half + m * 3 * beat;
			tape.note('basse', at, 2.6 * beat, low, 0.40);
			[0, 1, 2, 1].forEach((k, i) => tape.note('piano', at + (0.5 + i * 0.5 + (i > 1 ? 0.25 : 0)) * beat, beat, notes[k], 0.17, 0.35));
			if (turn) notes.forEach((n, i) => tape.note('nappe', at, 2.9 * beat, n, 0.075, (1 - i) * 0.7));
		});
		sing(tape, 'piano', air, beat, turn * half, 0.42, -0.1);
		if (turn) sing(tape, 'boite', air, beat, turn * half, 0.13, 0.3, 1);
	}
	tape.room(0.42);
	tape.save('music/air_de_papa.ogg', 0.36, 5200);
}

// --- La voiture noire : un vrai moteur au ralenti (voiture_ralenti.ogg), mis en boucle, puis emballé -------------------

function engine() {
	const raw = execFileSync('ffmpeg', ['-loglevel', 'error', '-i', path.join(ASSETS, 'sfx/voiture_ralenti.ogg'), '-f', 's16le', '-ar', RATE, '-ac', 1, '-'], { maxBuffer: 1 << 28 });
	const all = Float64Array.from({ length: raw.length / 2 }, (_, i) => raw.readInt16LE(i * 2) / 32768);
	// Quatre secondes régulières ; la fin se fond dans ce qui précède le début.
	const from = 5 * RATE, n = 4 * RATE, fade = Math.round(0.5 * RATE);
	const steady = new Float64Array(n);
	for (let i = 0; i < n; i++) {
		const k = i < n - fade ? 0 : (i - n + fade) / fade;
		steady[i] = all[from + i] * Math.cos(k * Math.PI / 2) + (k ? all[from + i - n] * Math.sin(k * Math.PI / 2) : 0);
	}
	const idle = new Tape(4);
	idle.left.set(steady);
	idle.right.set(steady);
	idle.save('sfx/moteur.ogg', 0.7);
	// Le départ : le moteur monte, la voiture s'éloigne, et tout est fini quand elle a disparu.
	const LONG = 3.9;
	const gone = new Tape(LONG);
	let at = 0, low = 0, grit = 0;
	for (let i = 0; i < gone.n; i++) {
		const t = i / RATE;
		// Trois rapports : il s'emballe, retombe, repart.
		const gear = t < 0.9 ? t / 0.9 : t < 2.0 ? 0.55 + 0.75 * (t - 0.9) / 1.1 : 0.85 + 0.5 * (t - 2.0) / 1.9;
		const speed = 1.05 + 0.85 * gear;
		at += speed;
		const k = at % (n - 1), j = Math.floor(k);
		const roar = steady[j] + (steady[j + 1] - steady[j]) * (k - j);
		const near = t < 1.6 ? 1 : ((LONG - t) / (LONG - 1.6)) ** 1.8;
		// Au loin, on n'entend plus que le grave.
		const dull = 1 - Math.exp(-TAU * (400 + 7000 * near * near) / RATE);
		low += (roar * (1 + 0.6 * gear) - low) * dull;
		grit += ((Math.random() * 2 - 1) - grit) * 0.25;
		const s = (low + grit * 0.10 * Math.min(1, t / 0.3) * near * near) * near * Math.min(1, t / 0.03);
		gone.left[i] = s * (1 - 0.35 * t / LONG);
		gone.right[i] = s;
	}
	gone.save('sfx/moteur_part.ogg', 0.85);
}

night();
childhood();
father();
engine();
