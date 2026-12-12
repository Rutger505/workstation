pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
  id: root
  property int cpu
  property int memory
  property real memoryUsed
  property real memoryTotal
  property var lastCpu: [0, 0]

  Timer {
    interval: 5000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: {
      stat.reload();
      meminfo.reload();
    }
  }

  FileView {
    id: stat
    path: "/proc/stat"
    onLoaded: {
      const fields = text().split("\n")[0].trim().split(/\s+/).slice(1).map(Number);
      const idle = fields[3] + fields[4];
      const total = fields.reduce((a, b) => a + b, 0);
      const [lastIdle, lastTotal] = root.lastCpu;
      if (total > lastTotal)
        root.cpu = Math.round(100 * (1 - (idle - lastIdle) / (total - lastTotal)));
      root.lastCpu = [idle, total];
    }
  }

  FileView {
    id: meminfo
    path: "/proc/meminfo"
    onLoaded: {
      const kib = name => Number(text().match(new RegExp("^" + name + ":\\s+(\\d+)", "m"))[1]);
      const total = kib("MemTotal");
      const used = total - kib("MemAvailable");
      root.memory = Math.round(100 * used / total);
      root.memoryUsed = used / 1048576;
      root.memoryTotal = total / 1048576;
    }
  }
}
