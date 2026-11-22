#!/usr/bin/env python3
"""Read-only local provenance checks; never reads or prints .env values."""
import hashlib
import os
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parent.parent
EXPECTED_FLUTTER = '6b182d2c7585eba26d4edce0f97630effd256c33'
EXPECTED_ENGINE = '5a2a6a42cce67f965cf540fcecf616faca624aa1'


def command(*args):
    try:
        result = subprocess.run(args, text=True, stdout=subprocess.PIPE,
                                stderr=subprocess.DEVNULL, check=False)
    except OSError:
        return None
    return result.stdout.strip() if result.returncode == 0 else None


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    problems = []
    for name in ('.fvmrc', '.puro.json', 'pubspec.yaml', 'pubspec.lock', 'macos/Podfile.lock',
                 'vendor/file_picker/pubspec.yaml', 'vendor/file_picker/LICENSE'):
        path = ROOT / name
        if path.is_file():
            print(f'{name}: sha256 {digest(path)}')
        else:
            print(f'{name}: MISSING')
            problems.append(name)
    print('Configuration: .env values are not inspected; owner approval is required.')
    sdk = os.environ.get('FLUTTER_ROOT')
    if not sdk:
        problems.append('FLUTTER_ROOT')
        print('FLUTTER_ROOT: set it to the selected Flutter SDK checkout')
    else:
        sdk_root = Path(sdk).resolve()
        git_root = command('git', '-C', sdk, 'rev-parse', '--show-toplevel')
        revision = command('git', '-C', sdk, 'rev-parse', 'HEAD')
        dirty = command('git', '-C', sdk, 'status', '--porcelain', '--untracked-files=no')
        is_checkout = bool(git_root) and Path(git_root).resolve() == sdk_root
        try:
            engine = (sdk_root / 'bin/internal/engine.version').read_text().strip()
        except OSError:
            engine = None
        print('Flutter SDK checkout root: ' + ('verified' if is_checkout else 'invalid or unavailable'))
        print(f'Flutter SDK Git revision: {revision or "unavailable"}')
        print('Flutter SDK tracked files: ' + ('clean' if dirty == '' else 'modified or unknown'))
        print(f'Flutter engine revision: {engine or "unavailable"}')
        if not is_checkout or revision != EXPECTED_FLUTTER or dirty != '' or engine != EXPECTED_ENGINE:
            problems.append('Flutter SDK checkout, revision, engine or tracked modifications')
    print(f'Host architecture: {command("uname", "-m") or "unavailable"}')
    print(f'Xcode: {(command("xcodebuild", "-version") or "unavailable").replace(chr(10), "; ")}')
    print(f'CocoaPods: {command("pod", "--version") or "unavailable"}')
    print('This preflight does not resolve dependencies, build, check every vendored file, or approve configuration.')
    if problems:
        print('Preflight blockers: ' + ', '.join(problems))
        return 1
    print('Preflight checks passed; native build and release gates remain independent.')
    return 0


if __name__ == '__main__':
    sys.exit(main())
