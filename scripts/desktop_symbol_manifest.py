#!/usr/bin/env python3
"""Inventory local macOS Mach-O UUIDs and matching debug symbols.

The manifest contains local paths and hashes; handle it as sensitive. This tool
neither uploads nor copies symbols and does not establish durable retention.
"""
import argparse
import hashlib
import json
import subprocess
import sys
from pathlib import Path

MAGIC = {bytes.fromhex(x) for x in (
    'cafebabe', 'bebafeca', 'cafebabf', 'bfbafeca',
    'feedface', 'cefaedfe', 'feedfacf', 'cffaedfe',
)}

def files(root):
    return sorted(p for p in root.rglob('*') if p.is_file() and not p.is_symlink())

def macho(path):
    with path.open('rb') as stream:
        return stream.read(4) in MAGIC

def digest(path):
    h = hashlib.sha256()
    with path.open('rb') as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b''):
            h.update(block)
    return h.hexdigest()

def uuids(path):
    result = subprocess.run(['xcrun', 'dwarfdump', '--uuid', str(path)],
                            text=True, capture_output=True, check=True)
    found = {}
    for line in result.stdout.splitlines():
        words = line.split()
        if len(words) >= 3 and words[0] == 'UUID:':
            found[words[2].strip('()')] = words[1]
    if not found:
        raise ValueError(f'No UUIDs in {path}')
    return found

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--app', required=True, type=Path)
    parser.add_argument('--products', required=True, type=Path)
    parser.add_argument('--dart-symbols', required=True, type=Path)
    parser.add_argument('--output', required=True, type=Path)
    args = parser.parse_args()
    for path in (args.app, args.products, args.dart_symbols):
        if not path.is_dir():
            parser.error(f'not a directory: {path}')
    images = [p for p in files(args.app) if macho(p)]
    dsym_files = sorted(p for p in files(args.products)
                        if '.dSYM' in str(p) and p.parent.name == 'DWARF' and macho(p))
    dart_files = [p for p in files(args.dart_symbols) if macho(p)]
    if not images or not dsym_files or not dart_files:
        parser.error('expected Mach-O images, dSYMs and Dart split symbols')
    symbols = []
    for kind, paths in (('dsym', dsym_files), ('dart', dart_files)):
        for path in paths:
            symbols.append({'kind': kind, 'path': str(path.resolve()),
                            'sha256': digest(path), 'uuids': uuids(path)})
    result = {'images': [], 'symbols': symbols}
    for path in images:
        ids = uuids(path)
        matches = {arch: [s['path'] for s in symbols if s['uuids'].get(arch) == uuid]
                   for arch, uuid in ids.items()}
        result['images'].append({'path': str(path.relative_to(args.app)),
                                 'sha256': digest(path), 'uuids': ids, 'matches': matches})
    with args.output.open('x', encoding='utf-8') as stream:
        json.dump(result, stream, indent=2, sort_keys=True)
        stream.write('\n')
    missing = sum(not matches for image in result['images']
                  for matches in image['matches'].values())
    print(f"Recorded {len(images)} images, {len(symbols)} symbol files; {missing} unmatched architecture(s).")
    return 0

if __name__ == '__main__':
    try:
        sys.exit(main())
    except (OSError, ValueError, subprocess.CalledProcessError) as error:
        print(f'Error: {error}', file=sys.stderr)
        sys.exit(1)
