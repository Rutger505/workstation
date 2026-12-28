import { $ } from "bun";

export async function hyprctl<T>(...request: string[]): Promise<T> {
  return await $`hyprctl -j ${request}`.json() as T;
}
