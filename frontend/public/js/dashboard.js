import { api, show } from "./api.js";

const table = document.getElementById("teams");

function cell(text, className = "") {
  const td = document.createElement("td");
  td.textContent = text;
  td.className = className;
  return td;
}

function row(team) {
  const tr = document.createElement("tr");
  const button = document.createElement("button");
  button.className = "btn danger";
  button.type = "button";
  button.textContent = "Remove";
  button.setAttribute("aria-label", `Remove ${team.name}`);
  button.addEventListener("click", () => remove(team));
  const action = document.createElement("td");
  action.append(button);
  tr.append(
    cell(team.name, "name"),
    cell(team.lead_email),
    cell(team.track),
    cell(team.members),
    cell(new Date(team.created_at).toLocaleDateString("en-GB", { dateStyle: "medium" })),
    action,
  );
  return tr;
}

function emptyRow() {
  const tr = document.createElement("tr");
  const td = cell("No teams yet. Add the first one.");
  td.colSpan = 6;
  tr.append(td);
  return tr;
}

async function load() {
  try {
    const [{ teams }, { tracks }] = await Promise.all([api("/teams"), api("/stats")]);
    table.replaceChildren(...(teams.length ? teams.map(row) : [emptyRow()]));
    document.getElementById("team-total").textContent = teams.length;
    document.getElementById("participant-total").textContent =
      tracks.reduce((sum, item) => sum + item.participants, 0);
    const top = tracks.toSorted((a, b) => b.teams - a.teams)[0];
    document.getElementById("top-track").textContent = top?.track ?? "-";
  } catch (failure) {
    if (failure.status === 401) {
      location.replace("/login");
      return;
    }
    show(failure.message, "bad");
  }
}

async function remove(team) {
  try {
    await api(`/teams/${team.id}`, { method: "DELETE" });
    show(`${team.name} was removed.`, "good");
  } catch (failure) {
    show(failure.message, "bad");
  }
  await load();
}

document.getElementById("logout").addEventListener("click", async () => {
  await api("/logout", { method: "POST" });
  location.assign("/login");
});

await load();
