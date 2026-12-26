from pathlib import Path
import json
import re
import unicodedata

root = Path(__file__).resolve().parents[1]
configs = {
    'rootless': ('iphoneos-arm64', 'firmware (>= 15.0)'),
    'rootful': ('iphoneos-arm', 'firmware (>= 14.0)'),
    'rootful-legacy': ('iphoneos-arm', 'firmware (>= 12.0), firmware (<< 14.0)'),
}
for variant, (arch, dependency) in configs.items():
    text = (root / 'packaging' / (variant + '.control')).read_text(encoding='utf-8')
    props = dict(line.split(': ', 1) for line in text.splitlines() if ': ' in line)
    assert props['Architecture'] == arch, variant
    assert dependency in props['Depends'], variant
    assert props['Package'] == 'local.selectpacman', variant
    assert props['Name'] == 'SelectPacman', variant
    assert props['Version'] == '1.1.0', variant
    assert 'mobilesubstrate' in props['Depends'], variant
assert (root / 'control').read_text(encoding='utf-8') == (root / 'packaging' / 'rootless.control').read_text(encoding='utf-8')

source = (root / 'Tweak.xm').read_text(encoding='utf-8')
assert 'majorVersion!=16' not in source
assert 'majorVersion<12' in source
assert '[UIAction actionWithHandler:' not in source
assert 'if(@available(iOS 13.0,*))' in source
assert 'initWithFrame:origin.screen.bounds' in source
assert 'SelectPacman.state.v1' in source and 'SelectPacman.best.v1' in source and 'SelectPacman.sound.enabled.v1' in source
assert 'SelectBlocks' not in source and 'SBGameController' not in source
assert 'gameValid(&temp)' in source
assert 'SPFX_OVER' in source and 'SPFX_DOT' in source and 'SPFX_POWER' in source
assert 'minimumPressDuration=.5' in source

makefile = (root / 'Makefile').read_text(encoding='utf-8')
assert 'TARGET = iphone:clang:latest:12.0' in makefile
assert 'TARGET = iphone:clang:latest:14.0' in makefile
assert 'TARGET = iphone:clang:latest:15.0' in makefile
assert 'TWEAK_NAME = SelectPacman' in makefile
assert 'SelectPacman_FILES = Tweak.xm' in makefile
assert 'SelectPacman_FRAMEWORKS = UIKit Foundation WebKit AudioToolbox QuartzCore' in makefile

workflow = (root / '.github' / 'workflows' / 'build.yml').read_text(encoding='utf-8')
for needle in ['SelectPacman_${VERSION}_${VARIANT}.deb', 'SelectPacman-', 'RELEASE-NOTES-RU.md', 'tests/validate_package.py', 'tests/test_glyphs.js', 'scripts/build.sh']:
    assert needle in workflow, needle
assert 'SelectBlocks' not in workflow
plist = (root / 'SelectPacman.plist').read_text(encoding='utf-8')
assert 'com.apple.UIKit' in plist

def normalize(word):
    text = unicodedata.normalize('NFKC', word).lower()
    text = unicodedata.normalize('NFD', text)
    return ''.join(ch for ch in text if not ('\u0300' <= ch <= '\u036f' or '\u064b' <= ch <= '\u065f' or ch in '\u0640\u0670\u061c\u200e\u200f\u200b' or '\u2066' <= ch <= '\u2069')).strip()

aliases = json.loads((root / 'TriggerWords.json').read_text(encoding='utf-8'))
assert len(aliases) >= 24 and len(set(aliases)) == len(aliases)
assert all(isinstance(a, str) and normalize(a) for a in aliases)
assert 'пакман' in aliases and 'pacman' in aliases
header = (root / 'TriggerWords.h').read_text(encoding='utf-8')
match = re.search(r'NSArray \*words=@\[(.*?)\];', header, re.S)
assert match, 'alias array not found in TriggerWords.h'
native = re.findall(r'@"([^"]*)"', match.group(1))
assert native == aliases, (native, aliases)
assert header.count('SPSelectionScriptTemplate') == 1
assert 'const names=new Set(%@)' in header
assert 'function' not in header
print('PASS: three package variants, firmware ranges, workflow, persistence keys, alias sync and fallbacks.')
