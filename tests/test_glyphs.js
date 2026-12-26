const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const source = fs.readFileSync(path.join(__dirname, '../Tweak.xm'), 'utf8');
const start = source.indexOf('glyphs=@{');
const end = source.indexOf('};', start);
assert.ok(start > 0 && end > start, 'glyph dictionary not found');
const glyphs = new Map();
for (const m of source.slice(start, end).matchAll(/@"([^"]+)":@"([01]+)"/g)) glyphs.set(m[1], m[2]);
assert.equal(glyphs.size, 41, 'expected 26 letters, 10 digits and 5 punctuation glyphs');
for (const [ch, bits] of glyphs) { assert.equal(bits.length, 35, `${ch} must be 5x7`); assert.equal(ch.length, 1, `glyph key ${ch}`); }
const required = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-!.:?';
for (const ch of required) assert.ok(glyphs.has(ch), `missing glyph ${ch}`);
for (const word of ['PAC-MAN', 'READY!', 'GAME OVER', 'RESET', 'SCORE', 'BEST', 'LEVEL', 'LIVES', 'PAUSE', 'PLAY', 'EXIT', 'SND', 'OFF', 'UP', 'DOWN', 'LEFT', 'RIGHT']) {
  for (const ch of word) if (ch !== ' ') assert.ok(glyphs.has(ch), `missing glyph for ${word}: ${ch}`);
}
// Every other lit/decimal glyph must be 1 bit per pixel; glyphs used by UI must differ from each other.
assert.equal(new Set(['A', 'B', 'C', 'M', '8', '0'].map(c => glyphs.get(c))).size, 6);
console.log(`PASS: ${glyphs.size} original 5x7 pixel glyphs, all 35 bits, complete captions and messages.`);
