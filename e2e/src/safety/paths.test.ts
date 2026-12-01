import { describe, expect, test } from "bun:test";
import { pathsOf } from "./paths";

describe("pathsOf", () => {
  test("koko is the copy scripts/install.sh and the .dmg put in /Applications, not one under the home folder", () => {
    const paths = pathsOf("/Users/o");
    expect(paths.kokoApp).toBe("/Applications/koko.spaces.app");
    expect(paths.kokoBinary).toBe("/Applications/koko.spaces.app/Contents/MacOS/KokoSpaces");
    expect(paths.kokoCli).toBe("/Users/o/.local/bin/koko");
  });

  test("the self-tests can move the Applications folder into their temp home", () => {
    expect(pathsOf("/tmp/h", "/tmp/h/Applications").kokoApp).toBe("/tmp/h/Applications/koko.spaces.app");
  });
});
