pragma Singleton
import Quickshell
import Quickshell.Hyprland

Singleton {
  readonly property ShellScreen screen: Quickshell.screens.find(screen => screen.name === Hyprland.focusedMonitor?.name) ?? null
}
