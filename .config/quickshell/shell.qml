//@ pragma UseQApplication
import Quickshell
import qs.bar
import qs.notifications
import qs.osd
import qs.polkit

ShellRoot {
  Bar {}
  Notifications {}
  Polkit {}
  Osd {}
}
