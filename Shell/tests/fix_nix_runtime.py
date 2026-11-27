"""Repair build-local Nix library RUNPATHs without weakening helper isolation."""
import argparse
from pathlib import Path
import subprocess

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('build', type=Path)
parser.add_argument('--patchelf', default='patchelf')
args = parser.parse_args()
build = args.build.resolve()
paths = (build / 'kyo-runtime-library-path').read_text().strip().split(':')
if not paths or any(not Path(path).is_absolute() or not Path(path).is_dir() for path in paths):
    parser.error('The build-local Nix runtime directories are missing')
library_directory = build / 'vcpkg_installed' / 'x64-linux-dynamic' / 'lib'
for pattern in ('libavutil-ladybird.so.*', 'libmimalloc-secure.so.*'):
    for library in sorted({path.resolve() for path in library_directory.glob(pattern)}):
        if not library.is_relative_to(build):
            parser.error('Refusing to modify a library outside the build directory')
        original = subprocess.check_output([args.patchelf, '--print-rpath', str(library)], text=True).strip().split(':')
        combined = list(dict.fromkeys(part for part in original + paths if part))
        if combined != original:
            subprocess.run([args.patchelf, '--set-rpath', ':'.join(combined), str(library)], check=True)
            print(f'Updated {library.name}')
