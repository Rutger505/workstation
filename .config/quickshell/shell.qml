//@ pragma UseQApplication
import Quickshell
import qs.bar
import qs.displays
import qs.keybinds
import qs.launcher
import qs.menu
import qs.notifications
import qs.osd
import qs.polkit

ShellRoot {
  Bar {}
  Notifications {}
  Polkit {}
  Osd {}
  Menu {}
  Keybinds {}
  Launcher {}
  DisplayPanel {}
}
