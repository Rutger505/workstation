import { type Dict, DBusError, type Message, SystemBus, busDriver } from "./dbus.ts";

export const IWD = "net.connman.iwd";
const managerPath = "/net/connman/iwd";
const agentPath = "/org/workstation/wifi";
const objectManager = "org.freedesktop.DBus.ObjectManager";
const properties = "org.freedesktop.DBus.Properties";

type Interface = "Adapter" | "Station" | "Network" | "KnownNetwork" | "AgentManager";

export interface AgentRequest {
  method: string;
  /** The network iwd asks about */
  network: string;
}

interface Handlers {
  changed(): void;
  /** Answers iwd's question with its texts, null cancels */
  ask(request: AgentRequest): Promise<string[] | null>;
  /** iwd doesn't need the answer any more */
  cancelled(): void;
}

/** iwd's objects as a live copy, and its password questions */
export class Iwd {
  private objects = new Map<string, Record<string, Dict>>();

  private constructor(private readonly bus: SystemBus, private readonly handlers: Handlers) {
    bus.onSignal = (message) => this.handleSignal(message);
    bus.onCall = (message) => this.handleAgentCall(message);
  }

  static async connect(handlers: Handlers): Promise<Iwd> {
    const bus = await SystemBus.connect();
    const iwd = new Iwd(bus, handlers);
    await bus.subscribe(`type='signal',sender='${IWD}'`);
    await bus.subscribe(`type='signal',sender='${busDriver.destination}',member='NameOwnerChanged',arg0='${IWD}'`);
    await iwd.attach();
    return iwd;
  }

  /** Path and properties of the first object with this interface */
  first(name: Interface): { path: string; properties: Dict } | null {
    for (const [path, interfaces] of this.objects) {
      const found = interfaces[`${IWD}.${name}`];
      if (found) return { path, properties: found };
    }
    return null;
  }

  network(path: string): Dict | null {
    return this.objects.get(path)?.[`${IWD}.Network`] ?? null;
  }

  call(path: string, name: Interface, member: string, signature = "", body: unknown[] = []): Promise<unknown[]> {
    return this.bus.call({ destination: IWD, path, interface: `${IWD}.${name}`, member, signature, body });
  }

  async set(path: string, name: Interface, property: string, value: unknown): Promise<void> {
    await this.bus.call({ destination: IWD, path, interface: properties, member: "Set", signature: "ssv", body: [`${IWD}.${name}`, property, value] });
  }

  private async attach(): Promise<void> {
    try {
      const [objects] = await this.bus.call({ destination: IWD, path: "/", interface: objectManager, member: "GetManagedObjects" });
      this.objects = new Map(Object.entries(objects as Record<string, Record<string, Dict>>));
      await this.call(managerPath, "AgentManager", "RegisterAgent", "o", [agentPath]);
    } catch (error) {
      // iwd isn't running
      if (!(error instanceof DBusError)) throw error;
    }
    this.handlers.changed();
  }

  private handleSignal({ interface: name, member, path, body }: Message): void {
    if (member === "NameOwnerChanged") {
      this.objects.clear();
      if (body[2]) void this.attach();
    } else if (name === objectManager && member === "InterfacesAdded") {
      const [object, interfaces] = body as [string, Record<string, Dict>];
      this.objects.set(object, { ...this.objects.get(object), ...interfaces });
    } else if (name === objectManager && member === "InterfacesRemoved") {
      const [object, interfaces] = body as [string, string[]];
      const known = this.objects.get(object);
      for (const removed of interfaces) delete known?.[removed];
      if (known && Object.keys(known).length === 0) this.objects.delete(object);
    } else if (name === properties && member === "PropertiesChanged") {
      const [changedInterface, changed, invalidated] = body as [string, Dict, string[]];
      const known = this.objects.get(path!)?.[changedInterface];
      if (known) {
        Object.assign(known, changed);
        for (const property of invalidated) delete known[property];
      }
    }
    this.handlers.changed();
  }

  private async handleAgentCall({ path, member = "", body }: Message): Promise<[string, unknown[]]> {
    if (path !== agentPath) throw new DBusError("org.freedesktop.DBus.Error.UnknownObject", `No object ${path}`);
    if (member === "Release" || member === "Cancel") {
      this.handlers.cancelled();
      return ["", []];
    }
    if (!member.startsWith("Request")) throw new DBusError("org.freedesktop.DBus.Error.UnknownMethod", `No method ${member}`);
    const texts = await this.handlers.ask({ method: member, network: String(body[0]) });
    if (!texts) throw new DBusError(`${IWD}.Agent.Error.Canceled`, "Canceled");
    return ["s".repeat(texts.length), texts];
  }
}
