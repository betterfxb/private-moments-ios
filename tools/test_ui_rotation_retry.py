"""Exercise the CI rotation wrapper with an isolated Bash fixture."""
import os
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory
import unittest

from test_ui_verification_scope import BASH, ROOT


class RotationRetryTests(unittest.TestCase):
    def run_rotation(self, first, second, marker=''):
        with TemporaryDirectory() as directory:
            workspace = Path(directory)
            scripts = workspace / 'scripts'
            scripts.mkdir()
            paths = {name: (workspace / file).as_posix() for name, file in {
                'GITHUB_ENV': 'environment', 'GITHUB_OUTPUT': 'outputs',
                'PRIVATE_MOMENTS_RESULT_BUNDLE': 'PrivateMoments.xcresult',
            }.items()}
            (scripts / 'verify-mac.sh').write_text('''#!/usr/bin/env bash
set -eu
if [[ -e "$RUNNER_TEMP/count" ]]; then
  printf '2' > "$RUNNER_TEMP/count"
  [[ "$IOS_SIMULATOR_DESTINATION" == 'platform=iOS Simulator,id=new-device' ]] || exit 81
  mkdir -p "$PRIVATE_MOMENTS_RESULT_BUNDLE"
  printf 'second' > "$PRIVATE_MOMENTS_RESULT_BUNDLE/result"
  exit "$SECOND_STATUS"
fi
printf '1' > "$RUNNER_TEMP/count"
mkdir -p "$PRIVATE_MOMENTS_RESULT_BUNDLE"
printf 'first' > "$PRIVATE_MOMENTS_RESULT_BUNDLE/result"
printf '%s\\n' "$PREFLIGHT_MARKER"
exit "$FIRST_STATUS"
''', encoding='utf-8', newline='\n')
            launcher = workspace / 'run.sh'
            launcher.write_text('''#!/usr/bin/env bash
xcrun() {
  printf '%s\\n' "$*" >> "$RUNNER_TEMP/commands"
  if [[ "$2" == create ]]; then printf '%s\\n' new-device; fi
}
export -f xcrun
bash "$ROTATION_WRAPPER"
''', encoding='utf-8', newline='\n')
            result = subprocess.run([BASH, launcher.as_posix()], cwd=workspace, env=dict(
                os.environ, **paths, RUNNER_TEMP=workspace.as_posix(),
                ROTATION_WRAPPER=(ROOT / 'scripts/verify-ipad-rotation.sh').as_posix(),
                IOS_SIMULATOR_DESTINATION='platform=iOS Simulator,id=old-device',
                PM_IPAD_DEVICE_TYPE='selected-type', PM_IPAD_RUNTIME='pinned-runtime',
                SIMULATOR_APPEARANCE='dark', SIMULATOR_TEXT_SIZE='accessibility-extra-extra-extra-large',
                FIRST_STATUS=str(first), SECOND_STATUS=str(second), PREFLIGHT_MARKER=marker,
            ), text=True, capture_output=True, timeout=20)
            records = {}
            for name in ('count', 'commands', 'environment', 'outputs', 'PrivateMoments.xcresult/result',
                         'RotationPreflight/FirstAttempt.xcresult/result', 'RotationPreflight/first-attempt.log'):
                path = workspace / name
                records[name] = path.read_text(encoding='utf-8') if path.is_file() else ''
            return result, records

    def test_unapplied_system_preflight_uses_a_fresh_device_and_preserves_failure(self):
        result, records = self.run_rotation(65, 0, 'PM_SIMULATOR_ROTATION_PREFLIGHT_DID_NOT_ROTATE')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(records['count'], '2')
        self.assertIn('simctl create Private Moments iPad rotation retry selected-type pinned-runtime', records['commands'])
        self.assertIn('simctl ui new-device content_size accessibility-extra-extra-extra-large', records['commands'])
        self.assertIn('id=new-device', records['environment'])
        self.assertEqual(records['outputs'].strip(), 'rotation_preflight_retry=1')
        self.assertEqual(records['PrivateMoments.xcresult/result'], 'second')
        self.assertEqual(records['RotationPreflight/FirstAttempt.xcresult/result'], 'first')
        self.assertIn('PM_SIMULATOR_ROTATION_PREFLIGHT_DID_NOT_ROTATE', records['RotationPreflight/first-attempt.log'])

    def test_application_failure_and_success_exit_without_retrying(self):
        for code in (0, 65):
            with self.subTest(code=code):
                result, records = self.run_rotation(code, 0, 'Editing focus assertion')
                self.assertEqual(result.returncode, code, result.stderr)
                self.assertEqual(records['count'], '1')
                self.assertEqual(records['commands'], '')

    def test_second_failure_is_reported_without_running_a_third_attempt(self):
        result, records = self.run_rotation(65, 9, 'PM_SIMULATOR_ROTATION_PREFLIGHT_DID_NOT_ROTATE')
        self.assertEqual(result.returncode, 9, result.stderr)
        self.assertEqual(records['count'], '2')
