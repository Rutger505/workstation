import { existsSync, readFileSync } from "node:fs";
import { $ } from "bun";

const pingHost = "1.1.1.1";
const pingSamples = 30;

export interface NetworkStats {
  interface: string;
  ethernet: boolean;
  address: string;
  /** ms, null after a lost ping */
  ping: number | null;
  /** % of the last pings */
  loss: number | null;
  /** bit/s */
  down: number;
  up: number;
}

async function ip<T>(...args: string[]): Promise<T[]> {
  const text = (await $`ip -j -4 ${args}`.quiet().nothrow()).stdout.toString();
  return JSON.parse(text || "[]") as T[];
}

function readCounters(name: string): { time: number; received: number; sent: number } {
  const read = (counter: string) => Number(readFileSync(`/sys/class/net/${name}/statistics/${counter}`, "utf8"));
  return { time: performance.now() / 1000, received: read("rx_bytes"), sent: read("tx_bytes") };
}

/** The interface with the default route: measured on every read(), meant to be called once a second */
export class NetworkMeter {
  private link = "";
  private samples: (number | null)[] = [];
  private counters: ReturnType<typeof readCounters> | null = null;

  async read(): Promise<NetworkStats> {
    const name = (await ip<{ dev: string }>("route", "show", "default"))[0]?.dev ?? "";
    const links = name ? await ip<{ addr_info?: { local: string }[] }>("addr", "show", "dev", name) : [];
    const address = links.flatMap((link) => link.addr_info ?? [])[0]?.local ?? "";
    if (`${name} ${address}` !== this.link) {
      this.link = `${name} ${address}`;
      this.samples = [];
      this.counters = null;
    }
    let [down, up] = [0, 0];
    if (name) {
      void this.ping(this.samples);
      const before = this.counters;
      const now = readCounters(name);
      this.counters = now;
      if (before) {
        const rate = (bytes: number) => Math.round(bytes * 8 / (now.time - before.time));
        [down, up] = [rate(now.received - before.received), rate(now.sent - before.sent)];
      }
    }
    const lost = this.samples.filter((sample) => sample === null).length;
    return {
      interface: name,
      ethernet: name !== "" && !existsSync(`/sys/class/net/${name}/wireless`),
      address,
      ping: this.samples.at(-1) ?? null,
      loss: this.samples.length > 0 ? Math.round(100 * lost / this.samples.length) : null,
      down,
      up,
    };
  }

  private async ping(samples: (number | null)[]): Promise<void> {
    const answer = (await $`ping -n -c1 -W2 ${pingHost}`.quiet().nothrow()).stdout.toString();
    const time = answer.match(/time=([\d.]+)/)?.[1];
    samples.push(time ? Number(time) : null);
    if (samples.length > pingSamples) samples.shift();
  }
}
