import { enableUser } from "../lib/units.ts";

// Super+V types the clipboard; uinput access: system/etc/udev/rules.d/60-uinput-uaccess.rules
export default (): void => enableUser("ydotool.service");
