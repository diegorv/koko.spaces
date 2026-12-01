import pathlib
import subprocess
import tempfile
import uuid

root = pathlib.Path.cwd()
probe = pathlib.Path(__file__).resolve().parent
sources = root / "Sources/KokoPlatform/Launch"
with tempfile.TemporaryDirectory() as temp:
    binary = pathlib.Path(temp) / "package-audit-probe"
    subprocess.run(["swiftc", "-swift-version", "6", "-package-name", "AuditFixtures", str(probe / "main.swift"), *map(str, sources.glob("*.swift")), "-o", binary], check=True)
    identifier = "dev.example.audit-" + uuid.uuid4().hex
    with subprocess.Popen([binary, identifier, "hold"], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True) as first:
        try:
            first_result = first.stdout.readline().strip()
            assert "admitted=1" in first_result, first_result
            print("first:", first_result, flush=True)
            second = subprocess.check_output([binary, identifier, "exit"], text=True, timeout=15).strip()
            print("second:", second, flush=True)
            assert "admitted=0" in second, "two independent instances both entered the start closure"
        finally:
            first.stdin.close()
            first.wait(timeout=10)
