//@ pragma UseQApplication
import Quickshell
import qs.audio
import qs.bar
import qs.bluetooth
import qs.displays
import qs.keybinds
import qs.launcher
import qs.menu
import qs.notifications
import qs.osd
import qs.polkit
import qs.wifi

ShellRoot {
  Bar {}
  Notifications {}
  Polkit {}
  Osd {}
  Menu {}
  Keybinds {}
  Launcher {}
  WifiPanel {}
  DisplayPanel {}
  BluetoothPanel {}
  AudioPanel {}
}
