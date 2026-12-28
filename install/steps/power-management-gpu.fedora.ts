import { isLaptop } from "../../src/lib/machine.ts";
import { installPackages } from "../lib/distro.ts";

export default async function envycontrol(): Promise<void> {
  if (isLaptop()) await installPackages(["python3-envycontrol"]);
}
