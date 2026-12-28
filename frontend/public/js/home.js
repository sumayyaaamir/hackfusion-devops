import { api } from "./api.js";

const { tracks } = await api("/stats").catch(() => ({ tracks: [] }));
for (const { track, teams } of tracks) {
  const card = document.querySelector(`[data-track="${CSS.escape(track)}"] [data-count]`);
  if (card) {
    card.textContent = teams === 1 ? "1 team registered" : `${teams} teams registered`;
  }
}
