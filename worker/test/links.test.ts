import { describe, expect, it } from "vitest";
// @ts-expect-error The website is plain JavaScript.
import { readShareLink, sceneAt } from "../../site/links.js";

describe("website", () => {
  it("opens a share link in the app, token included", () => {
    expect(readShareLink(new URL("https://x.app/save?name=Maya%20K#token=abc"))).toEqual({
      name: "Maya K",
      openUrl:
        "intent://x.app/save?name=Maya%20K#token=abc#Intent;scheme=https;package=com.unidexis.dutylog;end",
    });
  });

  it("ignores other pages and incomplete links", () => {
    for (const path of ["/?name=A#token=b", "/save", "/save?name=A", "/save#token=b"]) {
      expect(readShareLink(new URL(path, "https://x.app"))).toBeNull();
    }
  });

  it("follows the time of day", () => {
    expect([4, 5, 11, 17, 21].map(sceneAt)).toEqual([
      "night", "morning", "day", "evening", "night",
    ]);
  });
});
