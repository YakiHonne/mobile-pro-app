#!/usr/bin/env python3
"""Validate the checked-in synthetic build fixture without displaying values.

This is not a production configuration validator or a release approval.
"""
from pathlib import Path
import sys


FIXTURE = Path(__file__).resolve().parent.parent / 'test/fixtures/desktop_synthetic_config.txt'
EXPECTED = {
    'YAKIPRO_API_URL': 'https://example.invalid',
    'YAKIPRO_API_KEY': 'synthetic-placeholder',
    'YAKIPRO_CHECKER_PUBKEY': 'synthetic-placeholder',
    'YAKIPRO_BLOSSOM_SERVER': 'https://example.invalid',
    'YAKIPRO_GATEWAY_PUBKEY': 'synthetic-placeholder',
    'YAKIPRO_GATEWAY_URL': 'https://example.invalid',
    'YAKIPRO_LIGHTNING_ADDR': 'synthetic@example.invalid',
    'GIPHY_API_KEY': 'synthetic-placeholder',
    'FN_KEY': 'synthetic-placeholder',
    'NEXT_PUBLIC_ENC_SECRET': 'synthetic-placeholder',
    'GLITCH_TIP_DSN': '',
}


def valid_fixture(content):
    entries = {}
    for line in content.splitlines():
        if not line.strip() or line.lstrip().startswith('#'):
            continue
        if '=' not in line:
            return False
        key, value = line.split('=', 1)
        if key in entries:
            return False
        entries[key] = value
    return entries == EXPECTED


def main():
    try:
        valid = valid_fixture(FIXTURE.read_text(encoding='utf-8'))
    except (OSError, UnicodeError):
        valid = False
    if not valid:
        print('Synthetic configuration fixture failed validation.', file=sys.stderr)
        return 1
    print('Synthetic configuration fixture passed; this is not release approval.')
    return 0


if __name__ == '__main__':
    sys.exit(main())
