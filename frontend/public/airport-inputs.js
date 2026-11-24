import { $, api, el } from "./ui.js";
export function initInputs({ fields, selected, setPlace, preview, name }) {
  const dismissers = [];
  for (const side of fields) {
    const input = $(side);
    const list = $(side + "-list");
    const field = $(side + "-field");
    let candidates = [];
    let active = -1;
    let timer;
    let request;
    function close() {
      clearTimeout(timer);
      request?.abort();
      candidates = [];
      active = -1;
      list.hidden = true;
      input.setAttribute("aria-expanded", "false");
      input.removeAttribute("aria-activedescendant");
    }
    dismissers.push(close);
    function choose(p) {
      close();
      setPlace(side, p);
      preview();
    }
    function render(items, message) {
      active = -1;
      candidates = items;
      list.replaceChildren();
      for (const [i, p] of items.entries()) {
        const item = el("li");
        item.id = side + "-option-" + i;
        item.setAttribute("role", "option");
        item.setAttribute("aria-selected", "false");
        item.append(
          el("b", p.iata_code + " · " + (p.name || name(p))),
          el("small", [p.type, p.city_name, p.iata_country_code].filter(Boolean).join(" · ")),
        );
        item.addEventListener("pointerdown", (e) => e.preventDefault());
        item.addEventListener("click", () => choose(p));
        list.append(item);
      }
      if (!items.length) {
        const info = el("li", message);
        info.setAttribute("role", "presentation");
        list.append(info);
      }
      list.hidden = false;
      input.setAttribute("aria-expanded", "true");
    }
    input.addEventListener("input", () => {
      close();
      selected[side] = null;
      const query = input.value.trim();
      const code = query.toUpperCase();
      $(side + "-code").textContent = /^[A-Z]{3}$/.test(code) ? code : "";
      preview();
      if (query.length < 2) return;
      timer = setTimeout(async () => {
        const controller = new AbortController();
        request = controller;
        try {
          const data = await api(
            ($("source").value === "planner" ? "/api/v1/planner/places?" : "/api/v1/places/suggestions?") +
              new URLSearchParams({ query }),
            { signal: controller.signal },
          );
          if (controller.signal.aborted) return;
          const items = data.places.slice(0, 12);
          render(items, "No matching places. You can enter a three-letter IATA code.");
        } catch (e) {
          if (!controller.signal.aborted) render([], e.message + " You can enter an IATA code.");
        }
      }, 240);
    });
    input.addEventListener("keydown", (e) => {
      if (e.key === "Escape") {
        close();
        return;
      }
      if (list.hidden || !candidates.length) return;
      if (e.key === "ArrowDown" || e.key === "ArrowUp") {
        e.preventDefault();
        active = (active + (e.key === "ArrowDown" ? 1 : -1) + candidates.length) % candidates.length;
        [...list.children].forEach((v, i) => v.setAttribute("aria-selected", String(i === active)));
        const item = list.children[active];
        input.setAttribute("aria-activedescendant", item.id);
        item.scrollIntoView({ block: "nearest" });
      } else if (e.key === "Enter" && active >= 0) {
        e.preventDefault();
        choose(candidates[active]);
      }
    });
    field.addEventListener("focusout", (e) => {
      if (!field.contains(e.relatedTarget)) close();
    });
  }
  return () => dismissers.forEach((close) => close());
}
