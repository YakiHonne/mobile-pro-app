"""Focused checks for the synthetic fixture validator."""
import importlib.util
from pathlib import Path
import unittest

SCRIPT = Path(__file__).resolve().parents[1] / 'scripts/validate_desktop_synthetic_config.py'
spec = importlib.util.spec_from_file_location('synthetic_config', SCRIPT)
validator = importlib.util.module_from_spec(spec)
spec.loader.exec_module(validator)


class SyntheticConfigTest(unittest.TestCase):
    def test_fixture_and_rejections(self):
        content = validator.FIXTURE.read_text(encoding='utf-8')
        self.assertTrue(validator.valid_fixture(content))
        self.assertFalse(validator.valid_fixture(content + '\nGLITCH_TIP_DSN=extra\n'))
        self.assertFalse(validator.valid_fixture(content + '\nUNKNOWN=extra\n'))
        self.assertFalse(validator.valid_fixture(content.replace('GLITCH_TIP_DSN=', 'GLITCH_TIP_DSN=extra')))
        self.assertFalse(validator.valid_fixture(content.replace('YAKIPRO_API_URL=', 'OTHER_URL=')))
        self.assertFalse(validator.valid_fixture(content + '\ninvalid-line\n'))


if __name__ == '__main__':
    unittest.main()
