const items: string[] = [];

/** A step Rutger has to do by hand, listed at the end of the run */
export function todo(item: string): void {
  items.push(item);
}

export function printTodo(): void {
  if (items.length > 0) console.log(`Left to do:\n${items.map((item) => `- ${item}`).join("\n")}`);
}
