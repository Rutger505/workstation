interface Command {
  execute: string;
  arguments?: Record<string, unknown>;
}

interface Reply {
  return?: unknown;
  error?: { desc: string };
}

/** One connection to QEMU's control socket */
export class Qmp {
  private buffer = "";
  private waiting: PromiseWithResolvers<Reply> | null = null;
  private socket!: Bun.Socket;

  static async connect(path: string): Promise<Qmp> {
    const qmp = new Qmp();
    qmp.socket = await Bun.connect({
      unix: path,
      socket: {
        data: (_, data) => qmp.receive(data.toString()),
        // QEMU hangs up on quit
        close: () => qmp.waiting?.resolve({}),
      },
    });
    await qmp.run({ execute: "qmp_capabilities" });
    return qmp;
  }

  async run(command: Command): Promise<void> {
    this.waiting = Promise.withResolvers();
    this.socket.write(`${JSON.stringify(command)}\n`);
    const { error } = await this.waiting.promise;
    if (error) throw new Error(`QEMU: ${command.execute}: ${error.desc}`);
  }

  close(): void {
    this.socket.end();
  }

  private receive(text: string): void {
    this.buffer += text;
    const lines = this.buffer.split("\n");
    this.buffer = lines.pop()!;
    for (const line of lines) {
      const message = JSON.parse(line) as Reply;
      // The rest are the greeting and events
      if ("return" in message || "error" in message) this.waiting?.resolve(message);
    }
  }
}
