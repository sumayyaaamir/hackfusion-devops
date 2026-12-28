import { api } from "./api.js";

function set(id, text, state = "") {
  const element = document.getElementById(id);
  element.textContent = text;
  element.className = `number ${state}`;
}

function upOrDown(id, up) {
  set(id, up ? "Up" : "Down", up ? "up" : "down");
}

function duration(seconds) {
  const minutes = Math.floor(seconds / 60);
  if (minutes < 1) return `${seconds} s`;
  if (minutes < 60) return `${minutes} min`;
  return `${Math.floor(minutes / 60)} h ${minutes % 60} min`;
}

async function refresh() {
  const frontend = await fetch("/healthz").then((r) => r.ok, () => false);
  upOrDown("frontend", frontend);
  try {
    const status = await api("/status");
    upOrDown("backend", true);
    upOrDown("database", status.database === "up");
    set("served-by", status.served_by);
    set("version", status.version.slice(0, 7));
    set("uptime", duration(status.uptime_seconds));
  } catch {
    upOrDown("backend", false);
    set("database", "Unknown");
  }
}

await refresh();
setInterval(refresh, 5000);
