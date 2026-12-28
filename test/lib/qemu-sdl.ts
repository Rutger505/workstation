import { existsSync, mkdirSync, mkdtempSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { $ } from "bun";

const configureOptions = [
  "--prefix=/usr", "--sysconfdir=/etc", "--libexecdir=/usr/lib/qemu", "--localstatedir=/var",
  "--enable-modules", "--enable-sdl", "--enable-slirp", "--enable-tpm", "--enable-rutabaga-gfx", "--smbd=/usr/bin/smbd",
  "--with-coroutine=ucontext", "--target-list=x86_64-softmmu", "--disable-docs",
];

const moduleStamp = async (path: string): Promise<string> =>
  (await $`nm -D ${path}`.text()).match(/qemu_stamp_[0-9a-f]*/)?.[0] ?? "";

/**
 * QEMU's SDL GL display destroys a secondary output's window when the guest switches that output off (11.1.3 then
 * aborts on the freed shader). The recreated window maps tiled before its fullscreen rule, the guest takes that size
 * as its mode and switches the output off again: an endless loop. Secondary windows also get a GL context outside
 * virgl's share group, so they stay grey. The patched ui-sdl.so keeps the window and shares the context. Built from
 * the installed release with Arch's configure options, so its module stamp matches and QEMU_MODULE_DIR loads it.
 */
export async function patchedSdlDir(vmDir: string): Promise<string> {
  const version = (await $`qemu-system-x86_64 --version`.text()).split(/\s+/)[3]!;
  const modules = `${vmDir}/qemu-modules`;
  const dir = `${modules}/${version}`;
  if (existsSync(`${dir}/ui-sdl.so`)) return dir;

  console.error(`building QEMU ${version}'s SDL display with test/qemu-sdl-keep-window.patch (once per QEMU version)`);
  rmSync(modules, { recursive: true, force: true });
  const build = mkdtempSync(`${tmpdir()}/workstation-qemu.`);
  const source = `${build}/qemu-${version}`;
  await $`curl -fsSL https://download.qemu.org/qemu-${version}.tar.xz | tar -xJ -C ${build}`;
  if ((await $`patch -s -d ${source} -p1 < ${Bun.file(`${import.meta.dir}/../qemu-sdl-keep-window.patch`)}`.nothrow()).exitCode !== 0) {
    throw new Error(`patch doesn't apply to QEMU ${version}`);
  }
  mkdirSync(`${build}/out`);
  for (const command of [[`${source}/configure`, ...configureOptions], ["ninja", "ui-sdl.so"]]) {
    const { exitCode, stdout, stderr } = await $`${command}`.cwd(`${build}/out`).quiet().nothrow();
    await Bun.write(`${build}/build.log`, `${stdout}${stderr}`);
    if (exitCode !== 0) throw new Error(`building ui-sdl.so failed, see ${build}/build.log`);
  }
  if (await moduleStamp(`${build}/out/ui-sdl.so`) !== await moduleStamp("/usr/lib/qemu/ui-sdl.so")) {
    throw new Error(`built ui-sdl.so doesn't match the installed QEMU, see ${build}`);
  }
  await Bun.write(`${dir}/ui-sdl.so`, Bun.file(`${build}/out/ui-sdl.so`));
  rmSync(build, { recursive: true });
  return dir;
}
