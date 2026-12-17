"""No live endpoints: workflow invariants, CI selection and candidate retry regressions."""
import json
import subprocess
import sys
import tempfile
import textwrap
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / 'tools'))
import ci_verify
import release
import test_release_tools as fixtures
FakeCurseForge = fixtures.FakeCurseForge


class RetryIdentityTests(unittest.TestCase):
    setUp = fixtures.PublishTests.setUp
    publish = fixtures.PublishTests.publish
    state = fixtures.PublishTests.state
    # Reuse publisher fixtures without repeating inherited tests.
    def test_mismatched_rebuild_rejected_after_partial_upload(self):
        self.gh.fail_publish = True
        cf = FakeCurseForge([('uploaded', 1)])
        with self.assertRaises(release.ReleaseError):
            self.publish(cf)
        self.zip.write_bytes(b'different zip')
        self.gh.fail_publish = False
        with self.assertRaisesRegex(release.ReleaseError, 'identity mismatch'):
            self.publish(cf)
        # Even resealing local metadata cannot override an accepted remote candidate.
        self.meta['candidate'] = release.candidate_identity(self.meta, self.zip, 'notes\n')
        with self.assertRaisesRegex(release.ReleaseError, 'identity mismatch'):
            self.publish(cf)
        self.assertEqual(len(cf.uploads), 1)

    def test_corrupt_remote_asset_rejected_before_cf(self):
        cf = FakeCurseForge([('failed', 'HTTP 400')])
        with self.assertRaises(release.ReleaseError):
            self.publish(cf)
        self.gh.releases_[0]['assets'][0]['bytes'] = b'corrupted'
        retry = FakeCurseForge([('uploaded', 2)])
        with self.assertRaisesRegex(release.ReleaseError, 'differs'):
            self.publish(retry)
        self.assertEqual(retry.uploads, [])

    def test_notes_version_source_and_channel_bound(self):
        for key in ('commit', 'version', 'channel'):
            meta = dict(self.meta, **{key: 'changed'})
            with self.assertRaises(release.ReleaseError):
                release.verify_candidate(meta, self.zip, 'notes\n')
        with self.assertRaises(release.ReleaseError):
            release.verify_candidate(self.meta, self.zip, 'different notes')


class IsolationTests(unittest.TestCase):
    def test_one_click_guard_checks_the_exact_dispatch_sha_before_checkout(self):
        workflow = (ROOT / '.github/workflows/one-click-release.yml').read_text()
        build, publish = workflow.split('\n  publish:\n', 1)
        _, verify = build.split('      - name: Verify approved source before checkout\n', 1)
        guard, checkout = verify.split('      - uses: actions/checkout@', 1)
        self.assertIn('EXPECTED_SHA: ${{ inputs.expected_sha }}', guard)
        self.assertIn('ref: ${{ github.sha }}', checkout)
        self.assertIn('ref: ${{ github.sha }}', publish)
        self.assertIn('needs: build', publish)
        script = textwrap.dedent(guard.split('        run: |\n', 1)[1])
        head = 'a' * 40
        for expected, passes in (('', True), (head, True), (head.upper(), True),
                                 ('b' * 40, False), (head[:7], False), (' ' + head, False)):
            with self.subTest(expected=expected):
                result = subprocess.run(
                    ['bash', '--noprofile', '--norc', '-e', '-c', script],
                    env={'GITHUB_SHA': head, 'EXPECTED_SHA': expected, 'EXPECTED_TAG': ''},
                    capture_output=True, text=True, check=False,
                )
                self.assertEqual(result.returncode == 0, passes, result.stdout)
        missing_sha = subprocess.run(
            ['bash', '--noprofile', '--norc', '-e', '-c', script],
            env={'GITHUB_SHA': head, 'EXPECTED_SHA': '', 'EXPECTED_TAG': 'v2.2.7'},
            capture_output=True, text=True, check=False,
        )
        self.assertNotEqual(missing_sha.returncode, 0)

    def test_one_click_checks_the_resolved_tag_before_packaging(self):
        workflow = (ROOT / '.github/workflows/one-click-release.yml').read_text()
        _, version = workflow.split('      - name: Resolve exact release version\n', 1)
        version, package = version.split('      - name: Plan and stamp release candidate\n', 1)
        self.assertIn('EXPECTED_TAG: ${{ inputs.expected_tag }}', version)
        self.assertIn('Package the seven production addons', package)
        script = textwrap.dedent(version.split('        run: |\n', 1)[1])
        with tempfile.TemporaryDirectory() as directory:
            temp = Path(directory)
            tool = temp / 'tools/one_click_release.py'
            tool.parent.mkdir()
            tool.write_text("print('2.2.7-beta.3.gaaaaaaa')\n")
            for expected in ('', 'v2.2.7-beta.3.gaaaaaaa', 'v2.2.7-beta.4.gaaaaaaa'):
                with self.subTest(expected=expected):
                    output = temp / 'output'
                    output.write_text('')
                    result = subprocess.run(
                        ['bash', '--noprofile', '--norc', '-e', '-c', script], cwd=temp,
                        env={'BASE_VERSION': '2.2.7', 'CHANNEL': 'beta', 'SOURCE': 'a' * 40,
                             'EXPECTED_TAG': expected, 'GITHUB_OUTPUT': str(output),
                             'GITHUB_STEP_SUMMARY': str(temp / 'summary')},
                        capture_output=True, text=True, check=False,
                    )
                    self.assertEqual(result.returncode == 0, expected != 'v2.2.7-beta.4.gaaaaaaa')
                    if result.returncode:
                        self.assertEqual(output.read_text(), '')

    def test_workflow_has_only_read_only_verification_and_internal_builds(self):
        workflow = (ROOT / '.github/workflows/release.yml').read_text()
        for required in ('pull_request:', 'branches: [main]', 'push:', 'workflow_dispatch:',
                         'contents: read', "github.event_name == 'workflow_dispatch'", 'overwrite: false',
                         'name=pull-test-$HEAD-$TESTED', 'name=internal-$TESTED', 'pull-test-binding.json',
                         'test "$(git rev-parse HEAD^1)" = "$BASE"', 'test "$(git rev-parse HEAD^2)" = "$HEAD"'):
            self.assertIn(required, workflow)
        for forbidden in ('secrets.', 'github.token', 'contents: write', 'release.py publish',
                          'pull_request_target:', 'update_training_data.sh', 'tags:', 'overwrite: true'):
            self.assertNotIn(forbidden, workflow)
        # The one-click publisher is explicitly dispatched and never runs on a PR,
        # a main push, or a tag push. Publication itself is no longer globally held.
        policy = json.loads((ROOT / '.github/release-policy.json').read_text())
        self.assertIs(type(policy.get('publication_enabled')), bool)  # emergency hold remains valid
        release_workflow = (ROOT / '.github/workflows/one-click-release.yml').read_text()
        self.assertIn('workflow_dispatch:', release_workflow)
        self.assertIn("github.ref == 'refs/heads/main'", release_workflow)
        self.assertIn('environment: release', release_workflow)
        for forbidden in ('\\n  push:', '\\n  pull_request:', 'pull_request_target:', 'tags:'):
            self.assertNotIn(forbidden.replace('\\n', '\n'), release_workflow)

    def test_conservative_scope(self):
        self.assertEqual(ci_verify.selection(['tools/release.py']), ['development', 'release-tools'])
        for paths in ([], ['!!!TwichUI/Core.lua'], ['unknown'], ['tools/release.py', 'TwichUI_Workshop/Main.lua']):
            self.assertEqual(ci_verify.selection(paths), [])

    def test_internal_plan_works_during_hold(self):
        with tempfile.TemporaryDirectory() as directory:
            subprocess.run([sys.executable, '-I', str(ROOT / 'tools/release.py'), 'internal', '--out', directory],
                           check=True, cwd=ROOT)
            meta = json.loads(Path(directory, 'meta.json').read_text())
            self.assertFalse(meta['publish'])
            self.assertFalse(meta['certified'])
            self.assertEqual(len(meta['commit']), 40)
            self.assertIn(meta['commit'][:12], meta['version'])
