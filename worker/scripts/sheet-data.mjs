// Pure helpers for import-sheets.mjs, kept separate so they can be tested.

const MONTHS = [
  "Jan", "Feb", "Mar", "Apr", "May", "Jun",
  "Jul", "Aug", "Sep", "Oct", "Nov", "Dec",
];
const MAX_COMMENT = 500; // Same limit as the Worker.

/** "Dec_2026" -> { year: 2026, month: 12 }, or null for any other tab. */
export function parseTabName(title) {
  const match = /^([A-Z][a-z]{2})_(\d{4})$/.exec(title);
  const month = match ? MONTHS.indexOf(match[1]) + 1 : 0;
  return month ? { year: Number(match[2]), month } : null;
}

/** Converts one tab's rows (header included) to duties, noting what it skips. */
export function parseRows({ year, month }, rows) {
  const duties = [];
  const warnings = [];
  const daysInMonth = new Date(Date.UTC(year, month, 0)).getUTCDate();
  rows.slice(1).forEach((row, index) => {
    const [rawDay = "", rawType = "", rawComment = ""] = row.map(String);
    const where = `${MONTHS[month - 1]}_${year} row ${index + 2}`;
    if (!rawDay.trim() && !rawType.trim() && !rawComment.trim()) return;

    const day = /^\d{1,2}$/.test(rawDay.trim()) ? Number(rawDay) : 0;
    if (day < 1 || day > daysInMonth) {
      warnings.push(`${where}: skipped, invalid day "${rawDay}"`);
      return;
    }
    const type = rawType.trim().toUpperCase() || "O";
    if (!["M", "E", "D", "N", "O"].includes(type)) {
      warnings.push(`${where}: skipped, unknown duty type "${rawType}"`);
      return;
    }
    if (rawComment.length > MAX_COMMENT) {
      warnings.push(`${where}: comment cut to ${MAX_COMMENT} characters`);
    }
    const pad = (n) => String(n).padStart(2, "0");
    duties.push({
      date: `${year}-${pad(month)}-${pad(day)}`,
      type,
      comment: rawComment.slice(0, MAX_COMMENT),
    });
  });
  return { duties, warnings };
}

const quote = (value) => `'${String(value).replaceAll("'", "''")}'`;

/** Existing days are kept, so a re-run never undoes edits made in the app. */
export function toSql(rosterId, duties) {
  return duties
    .map(
      ({ date, type, comment }) =>
        "INSERT INTO duties (roster_id, date, type, comment) VALUES (" +
        [rosterId, date, type, comment].map(quote).join(", ") +
        ") ON CONFLICT (roster_id, date) DO NOTHING;",
    )
    .join("\n");
}
