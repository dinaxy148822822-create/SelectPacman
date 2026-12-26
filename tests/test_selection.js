const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const path = require('node:path');
const aliases = JSON.parse(fs.readFileSync(path.join(__dirname, '../TriggerWords.json'), 'utf8'));
assert.ok(Array.isArray(aliases) && aliases.length >= 24);
const normalize = s => s.normalize('NFKC').toLowerCase().normalize('NFD').replace(/[\u0300-\u036f\u064b-\u065f\u0640\u0670\u061c\u200e\u200f\u200b\u2066-\u2069]/g, '').trim();
const names = [...new Set(aliases.map(normalize))];
const source = fs.readFileSync(path.join(__dirname, 'selection-template.js'), 'utf8').replace('%@', JSON.stringify(names));
function evaluate(text, ranges = 1) {
  const node = { nodeType: 1 };
  return vm.runInNewContext(source, {
    window: { getSelection: () => ({ rangeCount: ranges, toString: () => text,
      getRangeAt: () => ({ startContainer: node, getBoundingClientRect: () => ({ x: 32, y: 280, width: 75, height: 22 }) }) }),
      visualViewport: { offsetLeft: 0, offsetTop: 0, width: 375 } },
    getComputedStyle: () => ({ fontSize: '17px' }), innerWidth: 375
  });
}
let count = 0;
const positives = [...aliases, ' ПАКМАН\n', 'Pac-Man', 'PAC MAN', 'PackMan', 'пакма\u0306н', 'بَاك مَان', '\u200fпакман\u200e', '\u2066pacman\u2069', 'ｐａｃｍａｎ', 'ПАК-МАН'];
for (const text of positives) {
  const result = evaluate(text); assert.ok(result, text); assert.equal(result.text, text);
  assert.equal(result.geometry.length, 8); assert.equal(result.geometry[0], 32); assert.equal(result.geometry[7], 17); count++;
}
const negatives = ['', 'not pacman', 'pacman!', 'pacmans', 'pac', 'password', 'P A C M A N', 'пакман и игра', 'Pac Man Game', 'a'.repeat(100)];
for (const text of negatives) { assert.equal(evaluate(text), null, text); count++; }
assert.equal(evaluate('pacman', 0), null); count++;
console.log(`PASS: ${count} web-selection cases, ${aliases.length} spellings, exact matches and local geometry.`);
