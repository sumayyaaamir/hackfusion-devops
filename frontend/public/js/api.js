// Shared helper: call the API and turn failures into readable errors.
export async function api(path, options = {}) {
  let response;
  try {
    response = await fetch(`/api${path}`, {
      ...options,
      headers: options.body ? { "Content-Type": "application/json" } : {},
    });
  } catch {
    throw new Error("The server could not be reached.");
  }
  const body = await response.json().catch(() => ({}));
  if (!response.ok) {
    const failure = new Error(body.error ?? `The server answered ${response.status}.`);
    failure.status = response.status;
    throw failure;
  }
  return body;
}

export function show(text, kind) {
  const message = document.getElementById("message");
  message.textContent = text;
  message.className = `message ${kind}`;
}

// Submit a form as JSON, blocking double clicks while it is running.
export function onSubmit(form, handler) {
  form.addEventListener("submit", async (event) => {
    event.preventDefault();
    const button = form.querySelector("button[type=submit]");
    button.disabled = true;
    try {
      await handler(Object.fromEntries(new FormData(form)));
    } catch (failure) {
      show(failure.message, "bad");
    } finally {
      button.disabled = false;
    }
  });
}
