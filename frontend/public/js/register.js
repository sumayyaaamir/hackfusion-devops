import { api, onSubmit, show } from "./api.js";

const form = document.getElementById("register-form");
onSubmit(form, async (values) => {
  const body = JSON.stringify({ ...values, members: Number(values.members) });
  const { team } = await api("/teams", { method: "POST", body });
  form.reset();
  show(`${team.name} is registered for ${team.track}.`, "good");
});
