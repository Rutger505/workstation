import { addToGroup } from "../lib/groups.ts";

// Serial devices (microcontrollers)
export default (): Promise<void> => addToGroup("dialout");
