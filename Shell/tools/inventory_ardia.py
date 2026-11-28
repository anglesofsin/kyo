"""Index declared Ardia commands/settings/menu choices for a traceable port audit.

This is a static declaration index, not proof of feature completeness or parity.
It reads a separate reference checkout without modifying it.
"""
import argparse
import json
from pathlib import Path
import re
import subprocess

parser = argparse.ArgumentParser()
parser.add_argument('reference', type=Path)
parser.add_argument('output', type=Path)
args = parser.parse_args()
root = args.reference.resolve()
base = root / 'apps/browser/src'
revision = subprocess.check_output(['git', '-C', str(root), 'rev-parse', 'HEAD'], text=True).strip()
records = []
ai = re.compile(r'\bAI\b|ChatGPT|OpenAI|Claude|Gemini|Copilot|artificial intelligence', re.I)

def entry(kind, identifier, file, line, text=''):
    records.append({'kind': kind, 'id': identifier, 'source': str(file.relative_to(root)), 'line': line,
                    'scope': 'excluded-ai' if ai.search(identifier + ' ' + text) else 'audit-required',
                    'parity': 'not-verified'})

file = base / 'state/commands/commandCatalog.ts'
lines = file.read_text().splitlines()
inside = False
for number, line in enumerate(lines, 1):
    if line.startswith('export const COMMANDS = {'):
        inside = True
        continue
    if inside and line.startswith('} as const'):
        break
    match = re.match(r'^  (\w+):', line) if inside else None
    if match:
        entry('command', match[1], file, number, line)

for file in sorted((base / 'components/settings/rows').glob('*Rows.ts')):
    pane = file.stem.removesuffix('Rows')
    for number, line in enumerate(file.read_text().splitlines(), 1):
        match = re.match(r'^        (\w+):\s*{', line)
        if match:
            entry('setting', pane + '.' + match[1], file, number, line)

menu_files = sorted(set(base.glob('state/**/*Menu.ts')) | set(base.glob('state/**/*Menus.ts')) | set(base.glob('state/**/menus.ts')))
for file in menu_files:
    for number, line in enumerate(file.read_text().splitlines(), 1):
        for match in re.finditer(r'\bid:\s*["\']([^"\']+)["\']', line):
            entry('menu-choice', match[1], file, number, line)

screens = sorted(str(file.relative_to(root)) for file in (base / 'components').rglob('*.tsx')
                 if re.search(r'(Panel|Pane|Page|Sheet|Dialog|Picker|Popover|Window|Onboarding)', file.stem))
report = {'reference': 'https://github.com/ardia-browser/ardia', 'revision': revision,
          'scope': 'Static named declarations; dynamic variants, plugins and runtime choices also require manual audit. No entry is automatically marked implemented.',
          'user_direction': 'Preserve Kyo sidebar/tab identity. Use Ardia for other screens, menus and flows. Exclude AI; retain Ladybird.',
          'counts': {kind: sum(row['kind'] == kind for row in records) for kind in ['command', 'setting', 'menu-choice']},
          'declarations': records, 'screen_sources': screens}
args.output.parent.mkdir(parents=True, exist_ok=True)
args.output.write_text(json.dumps(report, ensure_ascii=False, indent=2) + '\n')
print(json.dumps({'revision': revision, **report['counts'], 'screen_sources': len(screens)}))
