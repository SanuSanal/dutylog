import assert from "node:assert/strict";
import { test } from "node:test";
import { parseRows, parseTabName, toSql } from "./sheet-data.mjs";

test("recognises only month tabs", () => {
  assert.deepEqual(parseTabName("Dec_2026"), { year: 2026, month: 12 });
  assert.equal(parseTabName("Foo_2026"), null);
  assert.equal(parseTabName("Sheet1"), null);
});

test("keeps good rows after a bad one", () => {
  const { duties, warnings } = parseRows({ year: 2026, month: 2 }, [
    ["Date", "Duty Type (D/N)", "Comment"],
    ["1", "d"],
    ["2"],
    ["3", "Leave"],
    ["30", "N"],
    [],
    ["28", "N", "it's; late"],
  ]);
  assert.deepEqual(duties, [
    { date: "2026-02-01", type: "D", comment: "" },
    { date: "2026-02-02", type: "O", comment: "" },
    { date: "2026-02-28", type: "N", comment: "it's; late" },
  ]);
  assert.equal(warnings.length, 2);
});

test("escapes quotes in SQL", () => {
  const sql = toSql("r", [{ date: "2026-02-28", type: "N", comment: "it's" }]);
  assert.match(sql, /'it''s'/);
});
