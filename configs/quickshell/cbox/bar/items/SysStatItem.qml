pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Io
import qs
import qs.bar

// "mem 3.1G cpu 7%": the two numbers Waybar's memory and cpu modules showed, in
// the same order, refreshed every 5 s.
//
//   mem   MemTotal - MemAvailable from /proc/meminfo, in GiB
//   cpu   share of non-idle time (iowait counts as idle) of the first line of
//         /proc/stat since the previous sample
BarItem {
    id: root

    // GiB used and in total; 0 until the first sample.
    property real memUsed: 0
    property real memTotal: 0
    // Percent, or -1 until there are two samples.
    property int cpuPercent: -1

    property var _prevCpu: null

    text: "mem " + (memTotal > 0 ? memUsed.toFixed(1) + "G" : "--") + " cpu " + (cpuPercent >= 0 ? cpuPercent + "%" : "--")
    tooltip: (memTotal > 0 ? "memory " + memUsed.toFixed(1) + "G of " + memTotal.toFixed(1) + "G used" : "memory unknown")
        + "\ncpu " + (cpuPercent >= 0 ? cpuPercent + "%" : "unknown")

    // Works out both numbers from the texts of /proc/stat and /proc/meminfo.
    function sample(statText: string, memText: string): void {
        const cpu = statText.split("\n")[0].trim().split(/\s+/).slice(1, 9).map(Number);
        if (cpu.length === 8 && cpu.every(n => isFinite(n))) {
            const total = cpu.reduce((a, b) => a + b, 0);
            const idle = cpu[3] + cpu[4];
            if (_prevCpu !== null && total > _prevCpu.total)
                cpuPercent = Math.round(100 * ((total - _prevCpu.total) - (idle - _prevCpu.idle)) / (total - _prevCpu.total));
            _prevCpu = { total: total, idle: idle };
        }

        const totalKb = /^MemTotal:\s+(\d+)/m.exec(memText);
        const availableKb = /^MemAvailable:\s+(\d+)/m.exec(memText);
        if (totalKb !== null && availableKb !== null) {
            memTotal = Number(totalKb[1]) / 1048576;
            memUsed = (Number(totalKb[1]) - Number(availableKb[1])) / 1048576;
        }
    }

    function refresh(): void {
        stat.reload();
        meminfo.reload();
        sample(stat.text(), meminfo.text());
    }

    FileView {
        id: stat
        path: "/proc/stat"
        blockLoading: true
        printErrors: false
    }

    FileView {
        id: meminfo
        path: "/proc/meminfo"
        blockLoading: true
        printErrors: false
    }

    Timer {
        interval: 5000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }

    // The first percentage needs a second sample; do not wait the full interval for it.
    Timer {
        interval: 1000
        running: true
        onTriggered: root.refresh()
    }
}
