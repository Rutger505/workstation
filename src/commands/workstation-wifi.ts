#!/usr/bin/env -S bun --no-env-file --config=/dev/null
// Backend of the shell's WiFi panel (.config/quickshell/wifi), running while the panel is open.
//
// stdout, one JSON object per line, only the keys that changed:
//   wifi   {available, powered, scanning, networks: [{path, ssid, type, known, state, signal}]}
//   stats  NetworkStats (src/lib/network-stats.ts), every second
//   form   {title, note, fields: [{key, label, value, secret, required, choices}]}, null closes it
//   error  text, "" clears it
// stdin, one JSON object per line: see Command
import { DBusError, Variant } from "../lib/dbus.ts";
import { type Values, configFile, enterpriseConfig, methodNames } from "../lib/enterprise-wifi.ts";
import { type AgentRequest, IWD, Iwd } from "../lib/iwd.ts";
import { NetworkMeter } from "../lib/network-stats.ts";

type Command =
  | { do: "connect" | "disconnect" | "forget"; path: string }
  | { do: "scan" | "power" | "hidden" | "cancel" }
  | { do: "answer"; values: Values };

interface Field {
  key: string;
  label: string;
  value?: string;
  secret?: boolean;
  required?: boolean;
  choices?: string[];
}

const emit = (state: Record<string, unknown>): void => console.log(JSON.stringify(state));
const passwordField: Field = { key: "password", label: "Password", secret: true };

class Wifi {
  private iwd!: Iwd; // set by start(), which reads the first state itself
  private refreshQueued = false;
  private last = "";
  private answer: ((values: Values | null) => void) | null = null;
  private connecting: string | null = null;
  private enterprise = new Map<string, Values>();

  async start(): Promise<void> {
    this.iwd = await Iwd.connect({
      changed: () => this.iwd && this.changed(),
      ask: (request) => this.answerAgent(request),
      cancelled: () => this.reply(null),
    });
    void this.scan();
    await this.refresh();
  }

  async handle(command: Command): Promise<void> {
    switch (command.do) {
      case "connect": return this.connect(command.path);
      case "disconnect": return this.station("Disconnect");
      case "forget": return this.forget(command.path);
      case "scan": return this.scan();
      case "power": return this.togglePower();
      case "hidden": return this.connectHidden();
      case "answer": return this.reply(command.values);
      case "cancel": return this.reply(null);
    }
  }

  // State

  private changed(): void {
    if (this.refreshQueued) return;
    this.refreshQueued = true;
    setTimeout(() => void this.refresh(), 50);
  }

  private async refresh(): Promise<void> {
    this.refreshQueued = false;
    const station = this.iwd.first("Station");
    const ordered = station
      ? await this.iwd.call(station.path, "Station", "GetOrderedNetworks").then(([networks]) => networks as [string, number][], () => [])
      : [];
    this.publish(ordered);
  }

  private publish(ordered: [string, number][]): void {
    const adapter = this.iwd.first("Adapter")?.properties;
    const station = this.iwd.first("Station")?.properties;
    const networks = ordered.flatMap(([path, signal]) => {
      const network = this.iwd.network(path);
      if (!network) return [];
      return [{
        path,
        ssid: network.Name,
        type: network.Type,
        known: network.KnownNetwork !== undefined,
        state: path === this.connecting ? "connecting" : path === station?.ConnectedNetwork ? station.State : "",
        // Same scale as workstation-network; iwd counts in 0.01 dBm
        signal: Math.round(Math.max(0, Math.min(100, (signal / 100 + 90) * 100 / 60))),
      }];
    });
    const wifi = {
      available: adapter !== undefined,
      powered: Boolean(adapter?.Powered),
      scanning: Boolean(station?.Scanning),
      networks,
    };
    if (JSON.stringify(wifi) === this.last) return;
    this.last = JSON.stringify(wifi);
    emit({ wifi });
  }

  // Form: one at a time, answered with the values or null (cancelled)

  private ask(title: string, fields: Field[], note = ""): Promise<Values | null> {
    this.reply(null);
    emit({
      form: { title, note, fields: fields.map((field) => ({ value: "", secret: false, required: true, choices: [], ...field })) },
    });
    return new Promise((resolve) => {
      this.answer = resolve;
    });
  }

  private reply(values: Values | null): void {
    const answer = this.answer;
    this.answer = null;
    if (!answer) return;
    emit({ form: null });
    answer(values);
  }

  private async answerAgent({ method, network }: AgentRequest): Promise<string[] | null> {
    const fields = method === "RequestUserNameAndPassword" ? [{ key: "identity", label: "Username" }, passwordField] : [passwordField];
    const values = await this.ask(String(this.iwd.network(network)?.Name ?? ""), fields);
    return values && fields.map(({ key }) => values[key] ?? "");
  }

  // Commands

  private async station(method: "Scan" | "Disconnect"): Promise<void> {
    const station = this.iwd.first("Station");
    // Scanning while a scan runs or disconnecting without a connection fails, the list shows it
    if (station) await this.iwd.call(station.path, "Station", method).catch(() => {});
  }

  private scan(): Promise<void> {
    return this.station("Scan");
  }

  private async togglePower(): Promise<void> {
    const adapter = this.iwd.first("Adapter");
    if (!adapter) return;
    try {
      await this.iwd.set(adapter.path, "Adapter", "Powered", new Variant("b", !adapter.properties.Powered));
    } catch (error) {
      emit({ error: `Switching WiFi failed: ${(error as Error).message}` });
    }
  }

  private async connect(path: string): Promise<void> {
    const network = this.iwd.network(path);
    if (!network || this.connecting) return;
    if (network.Type === "8021x" && network.KnownNetwork === undefined) await this.setUpEnterprise(path, String(network.Name));
    else await this.connectKnown(path);
  }

  private async connectKnown(path: string, forgetOnFailure = false): Promise<void> {
    const ssid = String(this.iwd.network(path)?.Name);
    this.connecting = path;
    this.changed();
    try {
      await this.iwd.call(path, "Network", "Connect");
    } catch (error) {
      const hint = forgetOnFailure ? "wrong login, server domain or CA certificate" : "wrong password";
      if (this.report(error as DBusError, ssid, hint) && forgetOnFailure) await this.forget(path);
    } finally {
      this.connecting = null;
      this.changed();
    }
  }

  /** Whether it was a failure worth showing */
  private report(error: DBusError, ssid: string, hint = "wrong password"): boolean {
    // InProgress: iwd already started on a just saved network by itself. The others: cancelled by the user.
    if ([`${IWD}.InProgress`, `${IWD}.Aborted`, `${IWD}.Agent.Error.Canceled`].includes(error.name)) return false;
    emit({ error: `Connecting to ${ssid} failed${error.name === `${IWD}.Failed` ? `, ${hint}?` : `: ${error.message}`}` });
    return true;
  }

  private async forget(path: string): Promise<void> {
    const known = this.iwd.network(path)?.KnownNetwork;
    if (known) await this.iwd.call(String(known), "KnownNetwork", "Forget").catch(() => {});
  }

  private async connectHidden(): Promise<void> {
    const station = this.iwd.first("Station");
    if (!station) return;
    const ssid = (await this.ask("Hidden network", [{ key: "ssid", label: "Name" }]))?.ssid;
    if (!ssid) return;
    await this.iwd.call(station.path, "Station", "ConnectHiddenNetwork", "s", [ssid])
      .catch((error: DBusError) => this.report(error, ssid));
  }

  // iwd's agent can't ask for an enterprise network's settings, they only come from a root-owned file

  private async setUpEnterprise(path: string, ssid: string): Promise<void> {
    for (;;) {
      const previous: Values = { method: methodNames[0]!, ...this.enterprise.get(ssid), password: "" };
      const fields: Field[] = [
        { key: "identity", label: "Username" },
        passwordField,
        { key: "domain", label: "Server domain", required: false },
        { key: "ca", label: "CA certificate file", required: false },
        { key: "anonymous", label: "Anonymous identity", required: false },
        { key: "method", label: "Method", choices: methodNames },
      ];
      const values = await this.ask(ssid, fields.map((field) => ({ ...field, value: previous[field.key] ?? "" })),
        "Without server domain or CA certificate, any access point with this name can ask for your password. " +
        "Only a server domain: checked against the system's CAs.");
      if (!values) return;
      this.enterprise.set(ssid, values);
      try {
        return await this.provision(path, ssid, enterpriseConfig(values));
      } catch (error) {
        emit({ error: `CA certificate: ${(error as Error).message}` });
      }
    }
  }

  private async provision(path: string, ssid: string, config: string): Promise<void> {
    const install = Bun.spawn(["pkexec", "install", "-m600", "/dev/stdin", configFile(ssid)], {
      stdin: Buffer.from(config),
      stdout: "ignore",
      stderr: "inherit",
    });
    if (await install.exited !== 0) {
      emit({ error: `${ssid} not saved, that needs your own password` });
      return;
    }
    for (let attempt = 0; attempt < 50; attempt++) {
      await Bun.sleep(100);
      if (this.iwd.network(path)?.KnownNetwork !== undefined) return this.connectKnown(path, true);
    }
    emit({ error: "iwd didn't pick up the saved network" });
  }
}

const meter = new NetworkMeter();
const reportStats = async (): Promise<void> => emit({ stats: await meter.read() });
void reportStats();
setInterval(() => void reportStats(), 1000);

const wifi = new Wifi();
await wifi.start();

for await (const line of console) {
  // Bun ends with an empty line when stdin closes
  if (line === "") continue;
  emit({ error: "" });
  // Not awaited: connecting takes as long as the user needs for the password, which comes in here too
  void wifi.handle(JSON.parse(line) as Command);
}
process.exit(0);
