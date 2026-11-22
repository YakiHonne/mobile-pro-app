"""Focused local checks for SDK provenance; no Flutter commands or network."""
import contextlib
import importlib.util
import io
import os
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

SCRIPT = Path(__file__).resolve().parents[1] / 'scripts/desktop_build_preflight.py'
spec = importlib.util.spec_from_file_location('desktop_build_preflight', SCRIPT)
preflight = importlib.util.module_from_spec(spec)
spec.loader.exec_module(preflight)


class SdkPreflightTest(unittest.TestCase):
    def test_checkout_identity_and_engine(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            sdk = root / 'sdk'
            sdk.mkdir()
            subprocess.run(['git', 'init', '-q', str(sdk)], check=True)
            engine = sdk / 'bin/internal/engine.version'
            engine.parent.mkdir(parents=True)
            engine.write_text('synthetic-engine\n')
            subprocess.run(['git', '-C', str(sdk), 'add', '.'], check=True)
            subprocess.run(['git', '-C', str(sdk), '-c', 'user.name=Fixture',
                            '-c', 'user.email=fixture@example.invalid', 'commit', '-qm', 'fixture'], check=True)
            revision = subprocess.check_output(['git', '-C', str(sdk), 'rev-parse', 'HEAD'], text=True).strip()
            project = root / 'project'
            for name in ('.fvmrc', '.puro.json', 'pubspec.yaml', 'pubspec.lock', 'macos/Podfile.lock',
                         'vendor/file_picker/pubspec.yaml', 'vendor/file_picker/LICENSE'):
                path = project / name
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_text('fixture')

            def run(path):
                with patch.dict(os.environ, {'FLUTTER_ROOT': str(path)}), contextlib.redirect_stdout(io.StringIO()):
                    return preflight.main()

            with patch.object(preflight, 'ROOT', project), patch.object(preflight, 'EXPECTED_FLUTTER', revision), \
                    patch.object(preflight, 'EXPECTED_ENGINE', 'synthetic-engine'):
                self.assertEqual(run(sdk), 0)
                self.assertEqual(run(sdk / 'bin'), 1)
                engine.write_text('wrong-engine\n')
                self.assertEqual(run(sdk), 1)


if __name__ == '__main__':
    unittest.main()
