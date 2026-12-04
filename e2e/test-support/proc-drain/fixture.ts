// Inert integration fixture. Each worker has a fixed lifetime and writes an exit receipt.
import { writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join, resolve } from "node:path";

const [, , role, pipe, given, parent] = process.argv;
if (!given || (pipe !== "stdout" && pipe !== "stderr" && pipe !== "closed")) throw new Error("invalid fixture arguments");
const directory = resolve(given);
if (!directory.startsWith(join(resolve(tmpdir()), "koko-e2e-proc-"))) throw new Error(`fixture directory must be a koko-e2e-proc-* folder in ${tmpdir()}`);

if (role === "worker") {
  writeFileSync(join(directory, "started"), String(process.pid));
  await Bun.sleep(pipe === "closed" ? 20 : 1_700);
  writeFileSync(join(directory, "finished"), String(process.pid));
} else {
  const worker = Bun.spawn([process.execPath, import.meta.path, "worker", pipe, directory], {
    stdin: "ignore", stdout: pipe === "stdout" ? "inherit" : "ignore", stderr: pipe === "stderr" ? "inherit" : "ignore",
  });
  worker.unref();
  process.stdout.write("output\n");
  process.stderr.write("diagnostic\n");
  if (parent === "wait") await Bun.sleep(900);
}
