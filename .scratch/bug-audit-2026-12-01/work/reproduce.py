"""Run only isolated audit regressions; assertions are red on the audited revision."""
import argparse
import shutil
import subprocess
from pathlib import Path

work = Path(__file__).resolve().parent
repo = work.parents[2]
fixtures = work / 'repros'
staged = repo / 'tmp/audit-2026-12-01'
parser = argparse.ArgumentParser()
parser.add_argument('mode', choices=('swift', 'hermetic'))
args = parser.parse_args()


def copy_checked(source, dest):
    if dest.exists():
        if dest.read_bytes() != source.read_bytes():
            raise RuntimeError(f'Refusing to overwrite existing fixture: {dest}')
        return
    dest.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(source, dest)


if args.mode == 'swift':
    suites = {
        'KokoCoreTests': ['AuditEngineLockedLaunchTests', 'AuditDisplayLateNameTests', 'AuditShownAtParkOnQuitTests'],
        'KokoPlatformTests': ['AuditVariantConfirmationTests', 'AuditRenumberDurabilityTests',
                              'AuditLateAXRecoveryTests', 'AuditUIReplaceConfirmationTests', 'AuditEngineScanStarvationTests'],
    }
    created = []
    try:
        for target, names in suites.items():
            for name in names:
                source = fixtures / (name + '.swift')
                dest = repo / 'Tests' / target / source.name
                if dest.exists():
                    raise RuntimeError(f'Test-target fixture already exists: {dest}')
                copy_checked(source, dest)
                created.append((source, dest))
        result = subprocess.run(['swift', 'test', '--filter', 'Audit'], cwd=repo)
    finally:
        for source, dest in created:
            if dest.exists() and dest.read_bytes() == source.read_bytes():
                dest.unlink()
else:
    for source in fixtures.rglob('*'):
        if source.is_file():
            copy_checked(source, staged / source.relative_to(fixtures))
    jobs = [
        ['bun', 'test', str(staged / 'recovery-manifest.test.ts')],
        ['bun', str(staged / 'drivers-inventory-repro.ts')],
        ['bun', str(staged / 'repro-oracle-inventory.ts')],
        ['bun', str(staged / 'e2e-owner-inventory.ts')],
        ['ruby', str(staged / 'ci-release-check.rb')],
        ['python3', str(staged / 'trust-probe/run.py')],
    ]
    failed = 0
    for job in jobs:
        result = subprocess.run(job, cwd=repo, timeout=60)
        failed += result.returncode != 0
    raise SystemExit(1 if failed else 0)
raise SystemExit(result.returncode)
