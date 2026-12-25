import { readShareLink, sceneAt } from "./links.js";

const el = (id) => document.getElementById(id);

const root = document.documentElement;
root.dataset.scene = sceneAt(new Date().getHours());
document.querySelector('meta[name="theme-color"]').content =
  getComputedStyle(root).getPropertyValue("--sky").trim();

const shared = readShareLink(location);
if (shared) {
  el("title").textContent = `${shared.name}’s duty roster is shared with you`;
  if (/android/i.test(navigator.userAgent)) {
    el("text").textContent =
      "View it in the DutyLog app. No account needed. If you’re new here, download the app first, then come back to this page and open the roster.";
    el("open").href = shared.openUrl;
    el("open").hidden = false;
    el("download").classList.add("outline");
  } else {
    el("text").textContent =
      "View it in the DutyLog app, with no account needed. Open this link on an Android phone that has DutyLog.";
  }
}

// Until the newest release is known, the download links lead to its page.
fetch("https://api.github.com/repos/SanuSanal/dutylog/releases/latest")
  .then((response) => (response.ok ? response.json() : null))
  .then((release) => {
    if (!release) return;
    el("version").textContent = `Version ${release.tag_name}, other phones`;
    for (const link of document.querySelectorAll("a[data-abi]")) {
      const asset = release.assets.find(({ name }) => name.includes(link.dataset.abi));
      if (asset) link.href = asset.browser_download_url;
    }
  })
  .catch(() => {});
