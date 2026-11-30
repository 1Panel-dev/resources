"""Offline checks: never invoke a real package manager or service controller."""
from pathlib import Path
import shlex
import subprocess
import unittest

SCRIPTS = Path(__file__).resolve().parents[1] / 'scripts'
NAMES = ['supervisor', 'fail2ban', 'pure_ftpd', 'clamav', 'ffmpeg', 'rsync', 'kvm', 'firewall']


def run(name, code):
    return subprocess.run(['bash', '-c',
                           f'source {shlex.quote(str(SCRIPTS / ("install_" + name + ".sh")))}\n'
                           'OS=ctyunos; VERSION=23.01\n' + code],
                          text=True, capture_output=True)


class MissingPackageTests(unittest.TestCase):
    def test_missing_package_message_and_failure_status(self):
        for name in NAMES:
            for message in ['No match for argument: missing-tool',
                            'No package missing-tool available.',
                            'Error: Unable to find a match: missing-tool']:
                with self.subTest(script=name, message=message):
                    result = run(name, f'''manager() {{ echo {shlex.quote(message)} >&2; return 1; }}
install_rpm_packages manager missing-tool
echo SHOULD_NOT_CONTINUE''')
                    self.assertEqual(result.returncode, 1)
                    self.assertIn('manually from source', result.stderr)
                    self.assertIn('ctyunos 23.01: missing-tool', result.stderr)
                    self.assertNotIn('SHOULD_NOT_CONTINUE', result.stdout)

    def test_network_and_dependency_errors_are_not_missing_packages(self):
        for name in NAMES:
            for message in ['Cannot download repomd.xml: Curl error (6)',
                            'nothing provides libexample.so needed by tool']:
                with self.subTest(script=name, message=message):
                    result = run(name, f'''manager() {{ echo {shlex.quote(message)} >&2; return 7; }}
install_rpm_packages manager tool''')
                    self.assertEqual(result.returncode, 7)
                    self.assertIn(message, result.stdout)
                    self.assertNotIn('manually from source', result.stderr)
                    self.assertIn('Package installation failed', result.stderr)

    def test_success_preserves_arguments(self):
        for name in NAMES:
            result = run(name, '''manager() { printf '<%s>\n' "$@"; }
install_rpm_packages manager first second
echo COMPLETED''')
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertIn('<install>\n<-y>\n<first>\n<second>', result.stdout)
            self.assertIn('COMPLETED', result.stdout)
            self.assertEqual(result.stderr, '')

    def test_known_missing_application_paths(self):
        for os_id, version in [('tencentos', '4.4'), ('almalinux', '9'),
                               ('opencloudos', '9.6'), ('ctyunos', '23.01')]:
            for name, function in [('supervisor', 'install_supervisor'),
                                   ('fail2ban', 'install_fail2ban'),
                                   ('pure_ftpd', 'install_pureftpd')]:
                with self.subTest(os=os_id, script=name):
                    result = run(name, f'''OS={os_id}; VERSION={version}
prepare_rpm() {{ PKG=manager; }}
prepare_extra_repo() {{ :; }}
manager() {{ echo "No match for argument: $3" >&2; return 1; }}
{function}
echo SHOULD_NOT_CONTINUE''')
                    self.assertNotEqual(result.returncode, 0)
                    self.assertIn(f'{os_id} {version}', result.stderr)
                    self.assertIn('manually from source', result.stderr)
                    self.assertNotIn('SHOULD_NOT_CONTINUE', result.stdout)

    def test_queries_distinguish_repository_failure(self):
        for name, function in [('clamav', 'rpm_package clamd clamav-server'),
                               ('ffmpeg', 'install_rpm_ffmpeg')]:
            result = run(name, f'''PKG=manager
manager() {{ echo 'Cannot download repomd.xml' >&2; return 1; }}
{function}''')
            self.assertEqual(result.returncode, 2)
            self.assertIn('Cannot download repomd.xml', result.stderr)
            self.assertNotIn('manually from source', result.stderr)

    def test_missing_query_candidates(self):
        for name, function in [('clamav', 'rpm_package clamd clamav-server'),
                               ('ffmpeg', 'install_rpm_ffmpeg')]:
            result = run(name, f'''PKG=manager
manager() {{ echo 'Error: No matching Packages to list' >&2; return 1; }}
{function}''')
            self.assertEqual(result.returncode, 1)
            self.assertIn('manually from source', result.stderr)

    def test_clamav_package_alias_still_works(self):
        result = run('clamav', '''PKG=manager
manager() {
    if [[ "$3" == clamd ]]; then echo 'Error: No matching Packages to list' >&2; return 1; fi
}
rpm_package clamd clamav-server''')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout.strip(), 'clamav-server')

    def test_rpmfusion_fallback_still_checks_final_install(self):
        result = run('ffmpeg', '''PKG=manager; OS=almalinux; VERSION=9
manager() {
    case "$*" in
        '-q list ffmpeg') echo 'Error: No matching Packages to list' >&2; return 1 ;;
        *https://*) echo REPO_INSTALLED ;;
        *) echo 'No match for argument: ffmpeg' >&2; return 1 ;;
    esac
}
install_rpm_ffmpeg''')
        self.assertEqual(result.returncode, 1)
        self.assertIn('REPO_INSTALLED', result.stdout)
        self.assertIn('manually from source', result.stderr)


if __name__ == '__main__':
    unittest.main()
