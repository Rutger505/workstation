import { enableUser } from "../lib/units.ts";

export default (): void =>
  enableUser("workstation-update-self.timer", "workstation-update-self.path", "workstation-update-listen.service");
