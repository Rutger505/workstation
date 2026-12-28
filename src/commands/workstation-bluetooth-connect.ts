#!/usr/bin/env -S bun --no-env-file --config=/dev/null
// workstation-bluetooth-connect MAC: pairs first when needed. The phone drops the device first: most speakers refuse a
// second host. Retries for ~15 s. busctl, not bluetoothctl: `bluetoothctl connect` never exits when the device is not
// on its default adapter.
import { dirname } from "node:path";
import { $ } from "bun";
import { die, output, succeeds } from "../lib/shell.ts";

const mac = process.argv[2] ?? "";
const path = (await output($`busctl --list tree org.bluez`)).split("\n").find((line) => line.endsWith(`/dev_${mac.replaceAll(":", "_")}`));
if (mac === "" || !path) die(`Unknown device ${mac}`);
const adapter = dirname(path);

const deviceProperty = (name: string): Promise<string> => output($`busctl get-property org.bluez ${path} org.bluez.Device1 ${name}`);
const setPairable = (value: string): Promise<boolean> =>
  succeeds($`busctl set-property org.bluez ${adapter} org.bluez.Adapter1 Pairable b ${value}`);

/** Null on success, else the error text */
async function callDevice(method: string, timeout: number): Promise<string | null> {
  const { exitCode, stderr } = await $`busctl --timeout=${timeout} call org.bluez ${path} org.bluez.Device1 ${method}`.quiet().nothrow();
  return exitCode === 0 ? null : stderr.toString().trim().replace(/^Call failed: /, "");
}

/**
 * Without Pairable BlueZ pairs but doesn't bond (no stored link key), and it keeps Pairable off while no
 * pairing agent is registered. set-property returns once the kernel applied it, so Pair sees the new value.
 */
async function pair(): Promise<void> {
  const wasPairable = (await output($`busctl get-property org.bluez ${adapter} org.bluez.Adapter1 Pairable`)).replace(/^b /, "");
  if (wasPairable === "" || !(await setPairable("true"))) die("Pairing failed: the Bluetooth adapter doesn't respond");
  const restore = async () => {
    await setPairable(wasPairable);
    process.exit(1);
  };
  for (const signal of ["SIGINT", "SIGTERM", "SIGHUP"] as const) process.on(signal, restore);
  const error = await callDevice("Pair", 60);
  await setPairable(wasPairable);
  for (const signal of ["SIGINT", "SIGTERM", "SIGHUP"] as const) process.off(signal, restore);
  if (error !== null) die(`Pairing failed (${error}): put the device in pairing mode`);
  await $`busctl set-property org.bluez ${path} org.bluez.Device1 Trusted b true`;
}

/** Fails only while the phone link is down, which comes back a few seconds after the phone's Bluetooth turns on */
async function releaseFromPhone(): Promise<boolean> {
  if (!Bun.which("workstation-connect")) return true;
  const { exitCode, stderr } = await $`workstation-connect bluetooth-release ${mac}`.quiet().nothrow();
  return exitCode === 0 || !stderr.includes("phone not connected over Bluetooth");
}

/**
 * Right after the phone drops it, the device is briefly unreachable or busy. Refused on a device without a
 * bond means it has to be paired again, so no retry there.
 */
async function retryable(error: string): Promise<boolean> {
  if (/br-connection-(page-timeout|busy|timeout)|In Progress|Host is down|resource busy/.test(error)) return true;
  return error.includes("br-connection-refused") && await deviceProperty("Bonded") === "b true";
}

/**
 * A phone offers only audio roles we don't take (A2DP source, HFP gateway), so Connect fails with
 * br-connection-unknown even though the link is up. Counts as connected: workstation-connect uses that link.
 */
async function phoneLinkUp(): Promise<boolean> {
  return await deviceProperty("Icon") === 's "phone"' && await deviceProperty("Connected") === "b true";
}

let released = await releaseFromPhone();
if (await deviceProperty("Paired") !== "b true") await pair();

const deadline = Date.now() + 15_000;
for (;;) {
  const error = await callDevice("Connect", 30);
  if (error === null || await phoneLinkUp()) break;
  if (!(await retryable(error)) || Date.now() >= deadline) {
    die(await deviceProperty("Bonded") === "b false"
      ? `Connecting failed (${error}): paired without a bond, forget the device and pair it again in pairing mode`
      : error);
  }
  await Bun.sleep(1000);
  released ||= await releaseFromPhone();
}
