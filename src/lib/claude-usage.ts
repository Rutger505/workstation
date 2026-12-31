export interface Limit {
  utilization?: number;
  resets_at?: string;
}

export interface Usage {
  five_hour: Limit | null;
  seven_day: Limit | null;
}

/** expired: Claude Code can still refresh it. loggedout: Claude Code dropped a refused refresh token, only a login helps */
export type Login = "valid" | "expired" | "loggedout";

const problems = {
  expired: "Claude token expired and not refreshed yet, retries by itself\nClick: retry now",
  loggedout: "Logged out of Claude\nClick: log in",
};

const moment = (date: Date): string =>
  date.toLocaleString("en-GB", { weekday: "short", hour: "2-digit", minute: "2-digit" }).replace(",", "");

function describe(name: string, limit: Limit | null): { percent: number; line: string } {
  const percent = Math.round(limit?.utilization ?? 0);
  return { percent, line: `${name} ${percent}%${limit?.resets_at ? `, resets ${moment(new Date(limit.resets_at))}` : ""}` };
}

/** Bar JSON; usage: the last known numbers and their age in ms, null when there never were any */
export function usageStatus(login: Login, usage: Usage | null, age: number): { text: string; tooltip: string; class: string[] } | null {
  const problem = login === "valid" ? null : problems[login];
  if (!usage && !problem) return null;

  const text = ["󰚩"];
  const tooltip = ["Claude usage"];
  const classes: string[] = problem ? [login] : [];
  if (usage) {
    const session = describe("Session", usage.five_hour);
    const week = describe("Week", usage.seven_day);
    text.push(`${week.percent}%`);
    tooltip.push(session.line, week.line);
    if (age >= 10 * 60_000) {
      tooltip.push(`Not current, last updated ${moment(new Date(Date.now() - age))}`);
      classes.push("stale");
    }
    if (Math.max(session.percent, week.percent) >= 90) classes.push("high");
  }
  if (problem) {
    text.push("󰀦");
    tooltip.push(problem);
  }
  return { text: text.join(" "), tooltip: tooltip.join("\n"), class: classes };
}
