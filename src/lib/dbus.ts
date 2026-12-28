// Minimal D-Bus client: method calls, signals and serving calls, no file descriptors. Protocol:
// https://dbus.freedesktop.org/doc/dbus-specification.html

export type Dict = Record<string, unknown>;

/** A value to send as v; received variants are unwrapped */
export class Variant {
  constructor(readonly signature: string, readonly value: unknown) {}
}

export class DBusError extends Error {
  constructor(override readonly name: string, message: string) {
    super(message);
  }
}

export interface Message {
  type: number;
  flags: number;
  serial: number;
  replySerial?: number;
  path?: string;
  interface?: string;
  member?: string;
  errorName?: string;
  sender?: string;
  body: unknown[];
}

interface Call {
  destination: string;
  path: string;
  interface: string;
  member: string;
  signature?: string;
  body?: unknown[];
}

const METHOD_CALL = 1;
const METHOD_RETURN = 2;
const ERROR = 3;
const SIGNAL = 4;
const NO_REPLY_EXPECTED = 1;
const NO_AUTO_START = 2;
const headerFields = { path: [1, "o"], interface: [2, "s"], member: [3, "s"], errorName: [4, "s"],
  replySerial: [5, "u"], destination: [6, "s"], sender: [7, "s"], signature: [8, "g"] } as const;
const alignments: Record<string, number> = { y: 1, g: 1, v: 1, n: 2, q: 2, b: 4, i: 4, u: 4, s: 4, o: 4, a: 4, h: 4,
  x: 8, t: 8, d: 8, "(": 8, "{": 8 };

const alignUp = (offset: number, alignment: number): number => Math.ceil(offset / alignment) * alignment;

/** The first complete type of a signature: "a{sv}u" → "a{sv}" */
function firstType(signature: string): string {
  if (signature[0] === "a") return `a${firstType(signature.slice(1))}`;
  if (signature[0] !== "(" && signature[0] !== "{") return signature[0]!;
  let depth = 0;
  for (let index = 0; index < signature.length; index++) {
    if ("({".includes(signature[index]!)) depth++;
    if (")}".includes(signature[index]!) && --depth === 0) return signature.slice(0, index + 1);
  }
  throw new Error(`Invalid D-Bus signature ${signature}`);
}

function splitTypes(signature: string): string[] {
  const types: string[] = [];
  for (let rest = signature; rest !== ""; rest = rest.slice(types.at(-1)!.length)) types.push(firstType(rest));
  return types;
}

class Writer {
  private bytes: number[] = [];

  align(alignment: number): void {
    while (this.bytes.length % alignment !== 0) this.bytes.push(0);
  }

  uint32(value: number): void {
    this.align(4);
    this.bytes.push(value & 0xff, (value >>> 8) & 0xff, (value >>> 16) & 0xff, value >>> 24);
  }

  write(type: string, value: unknown): void {
    this.align(alignments[type[0]!]!);
    switch (type[0]) {
      case "y":
        this.bytes.push(value as number);
        break;
      case "b":
        this.uint32(value ? 1 : 0);
        break;
      case "u":
        this.uint32(value as number);
        break;
      case "s":
      case "o": {
        const text = Buffer.from(value as string);
        this.uint32(text.length);
        this.bytes.push(...text, 0);
        break;
      }
      case "g":
        this.bytes.push((value as string).length, ...Buffer.from(value as string), 0);
        break;
      case "v": {
        const variant = value as Variant;
        this.write("g", variant.signature);
        this.write(variant.signature, variant.value);
        break;
      }
      case "(":
        splitTypes(type.slice(1, -1)).forEach((field, index) => this.write(field, (value as unknown[])[index]));
        break;
      default:
        throw new Error(`Writing D-Bus type ${type} isn't supported`);
    }
  }

  get length(): number {
    return this.bytes.length;
  }

  toBytes(): Uint8Array {
    return Uint8Array.from(this.bytes);
  }
}

class Reader {
  constructor(private readonly view: DataView, private readonly little: boolean, private offset: number) {}

  align(alignment: number): void {
    this.offset = alignUp(this.offset, alignment);
  }

  private take(size: number): number {
    const start = this.offset;
    this.offset += size;
    return start;
  }

  private text(length: number): string {
    const start = this.take(length + 1);
    return Buffer.from(this.view.buffer, this.view.byteOffset + start, length).toString();
  }

  read(type: string): unknown {
    this.align(alignments[type[0]!]!);
    switch (type[0]) {
      case "y": return this.view.getUint8(this.take(1));
      case "n": return this.view.getInt16(this.take(2), this.little);
      case "q": return this.view.getUint16(this.take(2), this.little);
      case "b": return this.view.getUint32(this.take(4), this.little) !== 0;
      case "i": return this.view.getInt32(this.take(4), this.little);
      case "u":
      case "h": return this.view.getUint32(this.take(4), this.little);
      case "x": return Number(this.view.getBigInt64(this.take(8), this.little));
      case "t": return Number(this.view.getBigUint64(this.take(8), this.little));
      case "d": return this.view.getFloat64(this.take(8), this.little);
      case "s":
      case "o": return this.text(this.view.getUint32(this.take(4), this.little));
      case "g": return this.text(this.view.getUint8(this.take(1)));
      case "v": return this.read(this.read("g") as string);
      case "(": return splitTypes(type.slice(1, -1)).map((field) => this.read(field));
      case "a": return this.readArray(type.slice(1));
      default: throw new Error(`Reading D-Bus type ${type} isn't supported`);
    }
  }

  private readArray(element: string): unknown {
    const length = this.view.getUint32(this.take(4), this.little);
    this.align(alignments[element[0]!]!);
    const end = this.offset + length;
    const items: unknown[] = [];
    const [key, value] = element[0] === "{" ? splitTypes(element.slice(1, -1)) : [];
    while (this.offset < end) {
      if (key && value) {
        this.align(8);
        items.push([String(this.read(key)), this.read(value)]);
      } else {
        items.push(this.read(element));
      }
    }
    return key ? Object.fromEntries(items as [string, unknown][]) : items;
  }
}

export function encode(type: number, flags: number, serial: number, header: Dict, signature = "", body: unknown[] = []): Uint8Array {
  const content = new Writer();
  splitTypes(signature).forEach((bodyType, index) => content.write(bodyType, body[index]));

  const fields = new Writer();
  for (const [name, [code, fieldType]] of Object.entries(headerFields)) {
    const value = name === "signature" ? signature || undefined : header[name];
    if (value !== undefined) fields.write("(yv)", [code, new Variant(fieldType, value)]);
  }
  const start = new Writer();
  for (const byte of ["l".charCodeAt(0), type, flags, 1]) start.write("y", byte);
  start.uint32(content.length);
  start.uint32(serial);
  const fieldsLength = fields.length;
  // Before the body; the fields start at byte 16, so aligning them on their own is right
  fields.align(8);
  start.uint32(fieldsLength);
  return Buffer.concat([start.toBytes(), fields.toBytes(), content.toBytes()]);
}

/** Null while the buffer doesn't hold a complete message */
export function decode(buffer: Buffer): { message: Message; size: number } | null {
  if (buffer.length < 16) return null;
  const view = new DataView(buffer.buffer, buffer.byteOffset, buffer.length);
  const little = buffer[0] === "l".charCodeAt(0);
  const bodyStart = alignUp(16 + view.getUint32(12, little), 8);
  const size = bodyStart + view.getUint32(4, little);
  if (buffer.length < size) return null;

  const fields = new Map(new Reader(view, little, 12).read("a(yv)") as [number, unknown][]);
  const field = <T>(name: keyof typeof headerFields) => fields.get(headerFields[name][0]) as T | undefined;
  // Alignment counts from the start of the body, which is itself a multiple of 8
  const reader = new Reader(view, little, bodyStart);
  const message: Message = {
    type: buffer[1]!,
    flags: buffer[2]!,
    serial: view.getUint32(8, little),
    replySerial: field("replySerial"),
    path: field("path"),
    interface: field("interface"),
    member: field("member"),
    errorName: field("errorName"),
    sender: field("sender"),
    body: splitTypes(field<string>("signature") ?? "").map((type) => reader.read(type)),
  };
  return { message, size };
}

export class SystemBus {
  onSignal: (message: Message) => void = () => {};
  /** Answers a method call with [signature, values]; a thrown DBusError goes to the caller */
  onCall: (message: Message) => Promise<[string, unknown[]]> = async () => {
    throw new DBusError("org.freedesktop.DBus.Error.UnknownMethod", "Unknown method");
  };

  private serial = 0;
  private buffer = Buffer.alloc(0);
  private outgoing: Uint8Array[] = [];
  private pending = new Map<number, { resolve: (body: unknown[]) => void; reject: (error: Error) => void }>();
  private socket!: Bun.Socket;

  static async connect(): Promise<SystemBus> {
    const address = process.env.DBUS_SYSTEM_BUS_ADDRESS || "unix:path=/run/dbus/system_bus_socket";
    const path = address.match(/^unix:path=([^,;]+)/)?.[1];
    if (!path) throw new Error(`Unsupported D-Bus address ${address}`);

    const bus = new SystemBus();
    const authenticated = Promise.withResolvers<void>();
    let onData = (data: Buffer): void => {
      if (!data.toString().startsWith("OK ")) return authenticated.reject(new Error(`D-Bus refused the login: ${data}`));
      onData = (messages) => bus.receive(messages);
      authenticated.resolve();
    };
    bus.socket = await Bun.connect({
      unix: path,
      socket: {
        data: (_, data) => onData(data),
        drain: () => bus.flush(),
        close: () => bus.close(),
      },
    });
    bus.send(Buffer.from(`\0AUTH EXTERNAL ${Buffer.from(String(process.getuid!())).toString("hex")}\r\n`));
    await authenticated.promise;
    bus.send(Buffer.from("BEGIN\r\n"));
    await bus.call({ ...busDriver, member: "Hello" });
    return bus;
  }

  async call({ signature, body, ...header }: Call): Promise<unknown[]> {
    const serial = ++this.serial;
    const { promise, resolve, reject } = Promise.withResolvers<unknown[]>();
    this.pending.set(serial, { resolve, reject });
    this.send(encode(METHOD_CALL, NO_AUTO_START, serial, header, signature, body));
    return promise;
  }

  async subscribe(rule: string): Promise<void> {
    await this.call({ ...busDriver, member: "AddMatch", signature: "s", body: [rule] });
  }

  private send(data: Uint8Array): void {
    this.outgoing.push(data);
    this.flush();
  }

  private flush(): void {
    while (this.outgoing.length > 0) {
      const next = this.outgoing[0]!;
      const written = this.socket.write(next);
      if (written < next.length) {
        this.outgoing[0] = next.subarray(Math.max(0, written));
        return;
      }
      this.outgoing.shift();
    }
  }

  private receive(data: Buffer): void {
    this.buffer = Buffer.concat([this.buffer, data]);
    for (let decoded = decode(this.buffer); decoded; decoded = decode(this.buffer)) {
      this.buffer = this.buffer.subarray(decoded.size);
      this.dispatch(decoded.message);
    }
  }

  private dispatch(message: Message): void {
    if (message.type === SIGNAL) {
      this.onSignal(message);
    } else if (message.type === METHOD_CALL) {
      void this.answer(message);
    } else {
      const reply = this.pending.get(message.replySerial!);
      this.pending.delete(message.replySerial!);
      if (message.type === METHOD_RETURN) reply?.resolve(message.body);
      else reply?.reject(new DBusError(message.errorName ?? "", String(message.body[0] ?? message.errorName)));
    }
  }

  private async answer(message: Message): Promise<void> {
    const header = { replySerial: message.serial, destination: message.sender };
    const reply = (type: number, extra: Dict, signature: string, body: unknown[]) => {
      if (message.flags & NO_REPLY_EXPECTED) return;
      this.send(encode(type, NO_REPLY_EXPECTED, ++this.serial, { ...header, ...extra }, signature, body));
    };
    try {
      reply(METHOD_RETURN, {}, ...await this.onCall(message));
    } catch (error) {
      if (!(error instanceof DBusError)) throw error;
      reply(ERROR, { errorName: error.name }, "s", [error.message]);
    }
  }

  private close(): void {
    console.error("Lost the connection to D-Bus");
    process.exit(1);
  }
}

export const busDriver = {
  destination: "org.freedesktop.DBus",
  path: "/org/freedesktop/DBus",
  interface: "org.freedesktop.DBus",
};
