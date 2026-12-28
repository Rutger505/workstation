import { setZdotdir } from "../lib/zsh.ts";

export default (): Promise<void> => setZdotdir("/etc/zsh/zshenv");
