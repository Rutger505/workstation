export interface Limit {
  utilization?: number;
  resets_at?: string;
}

export interface Usage {
  five_hour: Limit | null;
  seven_day: Limit | null;
}

const moment = (date: Date): string =>
  date.toLocaleString("en-GB", { weekday: "short", hour: "2-digit", minute: "2-digit" }).replace(",", "");

function describe(name: string, limit: Limit | null): { percent: number; line: string } {
  const percent = Math.round(limit?.utilization ?? 0);
  return { percent, line: `${name} ${percent}%${limit?.resets_at ? `, resets ${moment(new Date(limit.resets_at))}` : ""}` };
}

/** Bar JSON; usage: the last known numbers, null when there never were any */
export function usageStatus(loggedOut: boolean, usage: Usage | null): { text: string; tooltip: string; class: string } | null {
  if (!usage && !loggedOut) return null;

  const text = ["󰚩"];
  const tooltip = ["Claude usage"];
  let high = false;
  if (usage) {
    const session = describe("Session", usage.five_hour);
    const week = describe("Week", usage.seven_day);
    text.push(`${week.percent}%`);
    tooltip.push(session.line, week.line);
    high = Math.max(session.percent, week.percent) >= 90;
  }
  if (loggedOut) {
    text.push("󰀦");
    tooltip.push("Logged out of Claude, click to log in");
  }
  return { text: text.join(" "), tooltip: tooltip.join("\n"), class: loggedOut ? "loggedout" : high ? "high" : "" };
}
