import { expect, test } from "bun:test";
import { run } from "../src/lib/shell.ts";
import { repo } from "../src/lib/paths.ts";

test("run splits words like a shell but keeps values whole", async () => {
  const script = `import { run } from "${repo}/src/lib/shell.ts";
    await run\`printf [%s] a\${"x y"}b --z=\${"$HOME *"} \${["1 2", "3"]} \${[]} end\`;`;
  const output = Bun.spawnSync(["bun", "-e", script]).stdout.toString();
  expect(output).toBe("[ax yb][--z=$HOME *][1 2][3][end]");
});

test("run throws when the command fails", () => {
  expect(run`false`).rejects.toThrow("false failed (exit 1)");
});

test("run passes on changes to process.env", () => {
  const script = `import { run } from "${repo}/src/lib/shell.ts";
    process.env.ADDED_LATER = "yes";
    await run\`printenv ADDED_LATER\`;`;
  expect(Bun.spawnSync(["bun", "-e", script]).stdout.toString()).toBe("yes\n");
});
