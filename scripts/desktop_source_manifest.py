#!/usr/bin/env python3
"""Record local Git-visible working-tree inputs without copying file contents."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import stat
import subprocess
import sys

ROOT = Path(__file__).resolve().parent.parent


def git(*args):
    return subprocess.check_output(['git', '-C', str(ROOT), *args])


def sha256(data):
    return hashlib.sha256(data).hexdigest()


def entry(name):
    path = ROOT / name
    if any(part in ('.git', '.env') or part.startswith('.env.') for part in Path(name).parts):
        raise ValueError('Git-visible environment or Git metadata file; review exclusions')
    for parent in path.parents:
        if parent == ROOT:
            break
        if parent.is_symlink():
            raise ValueError('Git-visible path has a symlinked parent; review source tree')
    try:
        before = path.lstat()
    except FileNotFoundError:
        return {'path': name, 'kind': 'missing'}
    if stat.S_ISLNK(before.st_mode):
        result = {'path': name, 'kind': 'symlink',
                  'target_sha256': sha256(os.fsencode(os.readlink(path)))}
    elif stat.S_ISREG(before.st_mode):
        h = hashlib.sha256()
        with path.open('rb') as source:
            for chunk in iter(lambda: source.read(1024 * 1024), b''):
                h.update(chunk)
        result = {'path': name, 'kind': 'file', 'sha256': h.hexdigest(),
                  'executable': bool(before.st_mode & 0o111)}
    else:
        raise ValueError('unsupported Git-visible non-file (possibly a submodule)')
    after = path.lstat()
    if (before.st_ino, before.st_size, before.st_mtime_ns, before.st_mode) != (
            after.st_ino, after.st_size, after.st_mtime_ns, after.st_mode):
        raise ValueError('working-tree file changed during hashing; retry')
    return result


def manifest():
    names = git('ls-files', '-z', '--cached', '--others', '--exclude-standard').split(b'\0')
    names = sorted({os.fsdecode(name) for name in names if name})
    return {'format': 1, 'head': git('rev-parse', 'HEAD').decode('ascii').strip(),
            'scope': 'Git tracked and non-ignored untracked working-tree paths; ignored files excluded',
            'entries': [entry(name) for name in names]}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('output', type=Path, help='new manifest path outside the checkout')
    args = parser.parse_args()
    output = args.output.resolve()
    if output == ROOT or ROOT in output.parents:
        parser.error('output must be outside the checkout')
    try:
        data = manifest()
        with output.open('x', encoding='utf-8') as result:
            json.dump(data, result, ensure_ascii=True, indent=2)
            result.write('\n')
    except (OSError, ValueError, subprocess.CalledProcessError) as error:
        print(f'Manifest failed: {error}', file=sys.stderr)
        return 1
    print(f"Recorded {len(data['entries'])} paths; ignored inputs and dependency caches are excluded.")
    return 0


if __name__ == '__main__':
    sys.exit(main())
