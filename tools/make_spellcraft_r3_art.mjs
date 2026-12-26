// Rebuild the shipped Spellcraft R3 sockets and their masters with Node.
// Adapted from the R3 implementation kit's deterministic art generator. Only
// the tones used by the action bars are built. Shared iron/brass tones use
// the iron file, as registered in design/Tokens.lua.
import fs from 'node:fs';
import path from 'node:path';
import zlib from 'node:zlib';
import { fileURLToPath } from 'node:url';

const repository = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const mediaPath = '!!!TwichUI/media/design-v1/Light/Spellcraft/R3';
const runtime = path.join(repository, mediaPath);
const originals = path.join(repository, 'assets/originals', mediaPath);

const colors = {
    iron: {
        neutral: ['151719', '222527', '2c2f32', '484b4e'], warm: ['241e18', '827052', 'c7aa7c'],
        bright: ['35291d', 'a28a60', 'e1c695'],
    },
    brass: {
        neutral: ['241d17', '71604a', 'baa17b'], warm: ['30251b', '8d7353', 'c9ad80'],
        bright: ['3a2c20', 'a48b60', 'dfc79a'],
    },
    minimal: {
        neutral: ['141619', '404246', '92918b'], warm: ['221f1b', '6e6049', 'b59c76'],
        bright: ['30271f', '917953', 'd5bd91'],
    },
};
const shared = { cold: ['12181d', '37434a', '78848a'], forged: ['19282e', '45616e', '97b2ba'] };
// Absolute neutral Dark Iron colors, ordered by the existing relief's light value.
const ironStops = [.055, .25, .56, .96];
const weights = { slim: 1, medium: 1.35 * .90, broad: 1.7 * .85 };
const pngHeader = Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]);
const crcTable = Array.from({ length: 256 }, (_, value) => {
    for (let i = 0; i < 8; i++) value = (value & 1) ? 0xedb88320 ^ (value >>> 1) : value >>> 1;
    return value >>> 0;
});

function clamp(value, low = 0, high = 1) {
    return Math.max(low, Math.min(high, value));
}

function lerp(a, b, progress) {
    return a + (b - a) * progress;
}

function ironNeutral(palette, light) {
    for (let i = 1; i < ironStops.length; i++) {
        if (light <= ironStops[i]) {
            const part = clamp((light - ironStops[i - 1]) / (ironStops[i] - ironStops[i - 1]));
            return palette[i - 1].map((channel, c) => lerp(channel, palette[i][c], part));
        }
    }
    return palette[palette.length - 1];
}

function hash(x, y) {
    const value = Math.sin(x * 127.1 + y * 311.7 + 19.3) * 43758.5453;
    return value - Math.floor(value);
}

function chunk(name, bytes) {
    const type = Buffer.from(name);
    const head = Buffer.alloc(8);
    const tail = Buffer.alloc(4);
    head.writeUInt32BE(bytes.length, 0);
    type.copy(head, 4);
    let crc = 0xffffffff;
    for (const byte of Buffer.concat([type, bytes])) crc = crcTable[(crc ^ byte) & 255] ^ (crc >>> 8);
    tail.writeUInt32BE((crc ^ 0xffffffff) >>> 0);
    return Buffer.concat([head, bytes, tail]);
}

function png(size, pixels) {
    const header = Buffer.alloc(13);
    header.writeUInt32BE(size, 0);
    header.writeUInt32BE(size, 4);
    header[8] = 8;
    header[9] = 6;
    const width = size * 4;
    const raw = Buffer.alloc(size * (width + 1));
    for (let y = 0; y < size; y++) pixels.copy(raw, y * (width + 1) + 1, y * width, (y + 1) * width);
    return Buffer.concat([pngHeader, chunk('IHDR', header),
        chunk('IDAT', zlib.deflateSync(raw, { level: 9 })), chunk('IEND', Buffer.alloc(0))]);
}

function tga(size, pixels) {
    const header = Buffer.alloc(18);
    header[2] = 2;
    header.writeUInt16LE(size, 12);
    header.writeUInt16LE(size, 14);
    header[16] = 32;
    header[17] = 40;
    const bgra = Buffer.from(pixels);
    for (let i = 0; i < bgra.length; i += 4) {
        bgra[i] = pixels[i + 2];
        bgra[i + 2] = pixels[i];
    }
    return Buffer.concat([header, bgra]);
}

function render(size, sample) {
    const samples = 4;
    const pixels = Buffer.alloc(size * size * 4);
    for (let y = 0; y < size; y++) {
        for (let x = 0; x < size; x++) {
            let red = 0, green = 0, blue = 0, alpha = 0;
            for (let row = 0; row < samples; row++) {
                for (let col = 0; col < samples; col++) {
                    const [r, g, b, coverage] = sample((x + (col + .5) / samples) / size, (y + (row + .5) / samples) / size);
                    const a = clamp(coverage);
                    red += r * a;
                    green += g * a;
                    blue += b * a;
                    alpha += a;
                }
            }
            if (alpha === 0) continue;
            const offset = (y * size + x) * 4;
            pixels[offset] = Math.round(clamp(red / alpha, 0, 255));
            pixels[offset + 1] = Math.round(clamp(green / alpha, 0, 255));
            pixels[offset + 2] = Math.round(clamp(blue / alpha, 0, 255));
            pixels[offset + 3] = Math.round(alpha * 255 / (samples * samples));
        }
    }
    return pixels;
}

// The outer profile and nominal margin match the previous socket on the 64px canvas.
function geometry(x, y) {
    const X = (x - .5) * 64;
    const Y = (y - .5) * 64;
    const ax = Math.abs(X), ay = Math.abs(Y);
    const distances = [30 - ax, 30 - ay, (54.8 - ax - ay) / Math.SQRT2];
    const face = distances.indexOf(Math.min(...distances));
    const nx = face === 0 ? Math.sign(X) : face === 1 ? 0 : Math.sign(X) / Math.SQRT2;
    const ny = face === 1 ? Math.sign(Y) : face === 0 ? 0 : Math.sign(Y) / Math.SQRT2;
    return { d: distances[face], nx, ny, face, X, Y };
}

function rim(kind, weight, tone) {
    const palette = (colors[kind][tone] || shared[tone]).map(hex => hex.match(/../g).map(channel => parseInt(channel, 16)));
    const neutralIron = kind === 'iron' && tone === 'neutral';
    const width = (kind === 'minimal' ? 2.55 : 4) * weights[weight];
    return (x, y) => {
        const { d, nx, ny, face, X, Y } = geometry(x, y);
        if (d < 0 || d > width) return [0, 0, 0, 0];
        const at = d / width;
        const directional = clamp(.49 - .24 * nx - .33 * ny, .08, .98);
        // The cross-section steps from the outer wall to the shoulder,
        // through the metal face, then down through the inward lip.
        let t;
        if (at < .10) t = lerp(.12, .38, at / .10);
        else if (at < .25) t = lerp(.38, .48 + .47 * directional, (at - .10) / .15);
        else if (at < .62) t = (.25 + .63 * directional) + .045 * (.62 - at) / .37;
        else if (at < .76) t = lerp(.25 + .63 * directional, .17, (at - .62) / .14);
        else if (at < .92) t = lerp(.17, .055, (at - .76) / .16);
        else t = lerp(.055, .105, (at - .92) / .08);

        const tangent = -ny * X + nx * Y;
        const normal = nx * X + ny * Y;
        const broad = hash(Math.floor(tangent * .31), Math.floor(normal * .55)) - .5;
        const brush = hash(Math.floor(tangent * .58), Math.floor(normal * 4.7)) - .5;
        const fine = hash(Math.floor(X * 3.4), Math.floor(Y * 3.4)) - .5;
        const nick = hash(Math.floor(tangent * 1.35), Math.floor(normal * 2.2));
        const wear = broad * .13 + brush * .11 + fine * .045 + (nick > .965 ? .12 : 0);
        const materialMask = at > .19 && at < .69 ? 1 : .22;
        const corner = face === 2 ? .17 * directional : 0;
        t = clamp(t + materialMask * (wear + corner));
        if (kind === 'minimal') t = clamp(t * .84);
        if (neutralIron) return [...ironNeutral(palette, t), 1];
        const rgb = t < .5 ? palette[0].map((v, i) => lerp(v, palette[1][i], t * 2))
            : palette[1].map((v, i) => lerp(v, palette[2][i], (t - .5) * 2));
        return [...rgb, 1];
    };
}

fs.mkdirSync(runtime, { recursive: true });
fs.mkdirSync(originals, { recursive: true });
for (const kind of Object.keys(colors)) {
    for (const weight of Object.keys(weights)) {
        const tones = Object.keys(colors[kind]);
        if (kind !== 'brass') tones.push(...Object.keys(shared));
        for (const tone of tones) {
            const name = `${kind}_${weight}_${tone}`;
            const sample = rim(kind, weight, tone);
            fs.writeFileSync(path.join(runtime, `${name}.tga`), tga(64, render(64, sample)));
            fs.writeFileSync(path.join(originals, `${name}.png`), png(128, render(128, sample)));
        }
    }
}
