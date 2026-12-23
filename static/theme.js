// Loaded in <head>, so a saved theme applies before the first paint.
// Without a saved choice, the site follows the system theme.
(() => {
  const key = "bloguz-theme";
  const root = document.documentElement;
  const system = matchMedia("(prefers-color-scheme: dark)");
  const systemTheme = () => (system.matches ? "dark" : "light");

  let saved = null;
  try {
    saved = localStorage.getItem(key);
  } catch {
    // Storage is unavailable, so the choice lasts for this page only.
  }
  if (saved !== "light" && saved !== "dark") saved = null;

  const apply = () => {
    const theme = saved ?? systemTheme();
    if (saved) root.dataset.theme = saved;
    else delete root.dataset.theme;
    for (const link of document.querySelectorAll("link[data-code-theme]")) {
      link.media = link.dataset.codeTheme === theme ? "all" : "not all";
    }
    document.querySelector(".theme-toggle")?.setAttribute("aria-pressed", theme === "dark");
  };

  apply();
  document.addEventListener("DOMContentLoaded", apply);
  system.addEventListener("change", apply);

  document.addEventListener("click", (event) => {
    if (!event.target.closest(".theme-toggle")) return;
    const next = (saved ?? systemTheme()) === "dark" ? "light" : "dark";
    // Choosing the system theme again goes back to following the system.
    saved = next === systemTheme() ? null : next;
    try {
      if (saved) localStorage.setItem(key, saved);
      else localStorage.removeItem(key);
    } catch {
      // See above.
    }
    apply();
  });
})();
