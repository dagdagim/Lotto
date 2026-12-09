const etbFormat = new Intl.NumberFormat("en-US", { maximumFractionDigits: 0 });
const dateTimeFormat = new Intl.DateTimeFormat("en-GB", {
  day: "numeric",
  month: "short",
  hour: "2-digit",
  minute: "2-digit",
  timeZone: "Africa/Addis_Ababa",
});
const dateFormat = new Intl.DateTimeFormat("en-GB", { day: "numeric", month: "short", year: "numeric", timeZone: "Africa/Addis_Ababa" });

export const etb = (value: number) => `${etbFormat.format(value)} ETB`;
export const num = (value: number) => etbFormat.format(value);
export const dateTime = (iso: string | null | undefined) => (iso ? dateTimeFormat.format(new Date(iso)) : "—");
export const date = (iso: string | null | undefined) => (iso ? dateFormat.format(new Date(iso)) : "—");

/** "in 3h 12m", "2d ago" */
export function relative(iso: string, now = Date.now()): string {
  const diff = new Date(iso).getTime() - now;
  const abs = Math.abs(diff);
  const m = Math.round(abs / 60000);
  const text = m < 60 ? `${m}m` : m < 48 * 60 ? `${Math.floor(m / 60)}h ${m % 60}m` : `${Math.floor(m / 1440)}d ${Math.floor((m % 1440) / 60)}h`;
  return diff >= 0 ? `in ${text}` : `${text} ago`;
}

/** Value for <input type="datetime-local"> in Addis Ababa time (UTC+3). */
export function toLocalInput(iso: string | Date): string {
  const d = new Date(new Date(iso).getTime() + 3 * 3600_000);
  return d.toISOString().slice(0, 16);
}

/** Parses a datetime-local value entered in Addis Ababa time. */
export function fromLocalInput(value: string): string {
  return new Date(`${value}:00+03:00`).toISOString();
}

export const titleCase = (value: string) =>
  value.replace(/_/g, " ").replace(/\b\w/g, (c) => c.toUpperCase()).replace(/\bEtb\b/, "ETB");
