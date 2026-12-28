import { api, onSubmit } from "./api.js";

onSubmit(document.getElementById("login-form"), async (values) => {
  await api("/login", { method: "POST", body: JSON.stringify(values) });
  location.assign("/dashboard");
});
