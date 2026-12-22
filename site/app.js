(() => {
  const TRACKING = new Set([
    "fbclid", "gclid", "dclid", "gbraid", "wbraid", "msclkid", "si", "igsh", "igshid",
    "mc_cid", "mc_eid", "yclid", "_hsenc", "_hsmi", "ref_src", "spm", "twclid", "ttclid", "mkt_tok", "s_cid"
  ]);

  const TOOLS = [
    { id: "clipboard", tab: "Clipboard", name: "Clipboard", summary: "Live clipboard history with instant copy and pin." },
    { id: "morph", tab: "Morph", name: "Morph", summary: "Smart text and data transformer for the current clip." },
    { id: "shelf", tab: "Shelf", name: "Shelf", summary: "Temporary drag-and-drop dock for files and snippets." },
    { id: "focusPulse", tab: "Focus", name: "Focus Pulse", summary: "Focus sprints with a park-a-distraction capture box." },
    { id: "quickCalc", tab: "Calc", name: "Quick Calc", summary: "Math, percentages, time math, and unit conversions." },
    { id: "linkCleaner", tab: "Links", name: "Link Cleaner", summary: "Strip tracking junk from URLs and copy a clean link." },
    { id: "colorDropper", tab: "Color", name: "Color Dropper", summary: "Sample any pixel and check WCAG contrast." },
    { id: "meetingClock", tab: "Clock", name: "Meeting Clock", summary: "Scrub one slider to compare city meeting times." },
    { id: "scratchpad", tab: "Notes", name: "Scratchpad", summary: "Quick notes with optional auto-clear and counts." },
    { id: "passwordForge", tab: "Keys", name: "Password Forge", summary: "Offline passphrases, passwords, and API tokens." },
    { id: "textDiff", tab: "Diff", name: "Text Diff", summary: "Word-level comparison of original and changed text." },
    { id: "awakePulse", tab: "Awake", name: "Awake & Pulse", summary: "Keep the Mac awake and glance at system pulse." }
  ];

  const state = {
    tab: "clipboard",
    slot: 0,
    slots: ["clipboard", "morph", "shelf"],
    settings: false,
    signedIn: false,
    email: "",
    awaitingCode: false,
    editingSlot: 0,
    query: "",
    copiedClip: null,
    copiedShelf: null,
    autoClean: false,
    showAutoCleaned: false,
    currentText: "https://example.com/article?utm_source=newsletter&utm_medium=email&id=42",
    morphResult: null,
    morphPrevious: null,
    morphCopied: false,
    clips: [
      { id: "c1", text: "https://example.com/article?utm_source=newsletter&utm_medium=email&id=42", pinned: true },
      { id: "c2", text: "Meeting notes: ship MyPocketBar 2.0.0 after Email Sign-In, Settings, and the 12 tools are signed off.", pinned: false },
      { id: "c3", text: '{"app":"MyPocketBar","version":"2.0.0","tabs":["Clipboard","Morph","Shelf"]}', pinned: false },
      { id: "c4", text: "Contact hello@example.com or visit https://mypocketbar.app/docs", pinned: false }
    ],
    shelf: [
      { id: "s1", kind: "file", title: "MyPocketBar-notes.pdf", subtitle: "~/Documents", pinned: true },
      { id: "s2", kind: "url", title: "github.com", subtitle: "https://github.com/mypocketbar/mypocketbar", pinned: false },
      { id: "s3", kind: "text", title: "Release checklist", subtitle: "86 chars", value: "Release checklist: tag v2.0.0, notarize later, publish the download page.", pinned: false }
    ]
  };

  const $ = (id) => document.getElementById(id);
  const popover = $("popover");
  const menubar = $("menubar-extra");

  function uid() {
    return Math.random().toString(36).slice(2, 10);
  }

  function sortedClips() {
    return [...state.clips.filter((c) => c.pinned), ...state.clips.filter((c) => !c.pinned)];
  }

  function sortedShelf() {
    return [...state.shelf.filter((c) => c.pinned), ...state.shelf.filter((c) => !c.pinned)];
  }

  function filteredClips() {
    const q = state.query.trim().toLowerCase();
    const items = sortedClips();
    return q ? items.filter((c) => c.text.toLowerCase().includes(q)) : items;
  }

  function isTracking(name) {
    const n = name.toLowerCase();
    return n.startsWith("utm_") || TRACKING.has(n);
  }

  function cleanURLString(s) {
    try {
      const url = new URL(s);
      const kept = [];
      let removed = 0;
      url.searchParams.forEach((value, key) => {
        if (isTracking(key)) removed += 1;
        else kept.push([key, value]);
      });
      if (!removed) return null;
      url.search = "";
      kept.forEach(([k, v]) => url.searchParams.append(k, v));
      return [url.toString(), removed];
    } catch {
      return null;
    }
  }

  function plural(n, word) {
    return `${n} ${word}${n === 1 ? "" : "s"}`;
  }

  function cleanLinks(text) {
    let total = 0;
    const out = text.replace(/https?:\/\/[^\s)]+/gi, (original) => {
      const cleaned = cleanURLString(original);
      if (!cleaned) return original;
      total += cleaned[1];
      return cleaned[0];
    });
    return { output: out, summary: total === 0 ? "No tracking params found" : `Removed ${plural(total, "tracking param")}`, error: false };
  }

  function redact(text) {
    let t = text;
    let total = 0;
    const steps = [
      [/Bearer\s+[A-Za-z0-9\-._~+/]{20,}=*/gi, "[REDACTED]"],
      [/\b(?:sk-[A-Za-z0-9_\-]{16,}|gh[pousr]_[A-Za-z0-9]{20,}|xox[abprs]-[A-Za-z0-9\-]{10,}|AKIA[0-9A-Z]{16})\b/g, "[REDACTED]"],
      [/[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}/g, "[EMAIL]"],
      [/\b(?:\d[ \-]?){12,18}\d\b/g, "[CARD]"],
      [/(?<![\w])\+?\(?\d[\d\s().\-]{5,}\d(?![\w])/g, "[PHONE]"]
    ];
    steps.forEach(([re, token]) => {
      t = t.replace(re, (match) => {
        if (token === "[CARD]") {
          const n = match.replace(/\D/g, "").length;
          if (n < 13 || n > 19) return match;
        }
        if (token === "[PHONE]") {
          const n = match.replace(/\D/g, "").length;
          if (n < 7 || n > 15) return match;
        }
        total += 1;
        return token;
      });
    });
    return { output: t, summary: total === 0 ? "Nothing sensitive found" : `Redacted ${plural(total, "item")}`, error: false };
  }

  function isListLine(line) {
    const t = line.trim();
    if (t.startsWith("- ") || t.startsWith("* ") || t.startsWith("• ") || t.startsWith("– ")) return true;
    return /^\d{1,3}[.)]\s/.test(t);
  }

  function fixPDFBreaks(text) {
    const paragraphs = text.replace(/\r\n/g, "\n").split("\n\n");
    let joins = 0;
    const fixed = paragraphs.map((para) => {
      const lines = para.split("\n");
      let out = "";
      lines.forEach((raw, i) => {
        const line = raw.trim();
        if (i === 0) { out = line; return; }
        if (!line || isListLine(line) || !out) out += `\n${line}`;
        else if (out.endsWith("-") && /[A-Za-z]/.test(out[out.length - 2] || "")) {
          out = out.slice(0, -1) + line;
          joins += 1;
        } else {
          out += ` ${line}`;
          joins += 1;
        }
      });
      return out;
    });
    return { output: fixed.join("\n\n"), summary: joins === 0 ? "No broken lines found" : `Joined ${plural(joins, "line")}`, error: false };
  }

  function extract(text) {
    const found = [];
    const seen = new Set();
    const push = (s) => {
      const key = s.toLowerCase();
      if (!seen.has(key)) { seen.add(key); found.push(s); }
    };
    (text.match(/https?:\/\/[^\s)]+/gi) || []).forEach(push);
    (text.match(/[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}/g) || []).forEach(push);
    if (!found.length) return { output: null, summary: "No links or emails found", error: true };
    return { output: found.join("\n"), summary: `Found ${plural(found.length, "item")}`, error: false };
  }

  function prettyJSON(text) {
    try {
      const obj = JSON.parse(text.trim());
      return { output: JSON.stringify(obj, Object.keys(obj).sort(), 2), summary: "Formatted JSON", error: false };
    } catch {
      return { output: null, summary: "Clipboard isn't valid JSON", error: true };
    }
  }

  function plainTrim(text) {
    const map = { "\u201C": "\"", "\u201D": "\"", "\u201E": "\"", "\u2018": "'", "\u2019": "'", "\u00A0": " ", "\u202F": " ", "\u2013": "-", "\u2014": "-", "\u2026": "...", "\r\n": "\n", "\t": " " };
    let t = text;
    Object.entries(map).forEach(([k, v]) => { t = t.split(k).join(v); });
    t = t.replace(/ {2,}/g, " ");
    t = t.split("\n").map((line) => line.trim()).join("\n");
    t = t.replace(/\n{3,}/g, "\n\n").trim();
    const diff = text.length - t.length;
    return { output: t, summary: t === text ? "Already clean" : `Cleaned (${diff >= 0 ? "-" : "+"}${Math.abs(diff)} chars)`, error: false };
  }

  const ACTIONS = [
    { id: "clean", label: "Clean Links", run: cleanLinks },
    { id: "redact", label: "Redact Secrets", run: redact },
    { id: "breaks", label: "Fix PDF Breaks", run: fixPDFBreaks },
    { id: "extract", label: "Extract Links & Emails", run: extract },
    { id: "json", label: "Pretty JSON", run: prettyJSON },
    { id: "trim", label: "Plain & Trim", run: plainTrim }
  ];

  function setClipboard(text) {
    state.currentText = text;
    if (!text.trim()) return null;
    const existing = state.clips.find((c) => c.text === text);
    const item = existing || { id: uid(), text, pinned: false };
    state.clips = [item, ...state.clips.filter((c) => c.id !== item.id)];
    return item;
  }

  function renderBadge() {
    const badge = $("shelf-badge");
    if (state.signedIn && state.shelf.length) {
      badge.hidden = false;
      badge.textContent = String(state.shelf.length);
    } else {
      badge.hidden = true;
    }
  }

  function renderClipboard() {
    const list = $("clip-list");
    const empty = $("clip-empty");
    const items = filteredClips();
    $("clip-count").textContent = `${state.clips.length} items`;
    $("auto-clean-banner").hidden = !state.showAutoCleaned;
    list.innerHTML = "";
    if (!items.length) {
      empty.hidden = false;
      empty.textContent = state.clips.length ? "No matches" : "Copy some text to see it here";
      return;
    }
    empty.hidden = true;
    items.forEach((item) => {
      const row = document.createElement("div");
      row.className = `clip-row${item.pinned ? " pinned" : ""}`;
      row.dataset.id = item.id;
      const text = document.createElement("div");
      text.className = "clip-text";
      text.textContent = item.text.trim();
      row.appendChild(text);
      if (state.copiedClip === item.id) {
        const pill = document.createElement("span");
        pill.className = "copied-pill";
        pill.textContent = "Copied!";
        row.appendChild(pill);
      }
      const pin = document.createElement("button");
      pin.type = "button";
      pin.className = `icon-btn${item.pinned ? " pinned" : ""}`;
      pin.title = item.pinned ? "Unpin" : "Pin";
      pin.setAttribute("aria-label", item.pinned ? "Unpin" : "Pin");
      pin.innerHTML = pinIcon(item.pinned);
      pin.addEventListener("click", (e) => {
        e.stopPropagation();
        item.pinned = !item.pinned;
        renderClipboard();
      });
      row.appendChild(pin);
      row.addEventListener("click", () => {
        const copied = setClipboard(item.text) || item;
        state.copiedClip = copied.id;
        renderClipboard();
        renderMorph();
        setTimeout(() => {
          if (state.copiedClip === copied.id) {
            state.copiedClip = null;
            renderClipboard();
          }
        }, 1200);
      });
      list.appendChild(row);
    });
  }

  function renderMorph() {
    const current = $("morph-current");
    const text = state.currentText;
    if (!text.trim()) {
      current.innerHTML = `<div class="morph-meta">Empty clipboard</div>`;
    } else {
      const lines = text.split("\n").length;
      current.innerHTML = `<div class="morph-current-text"></div><div class="morph-meta">${text.length} chars · ${lines} lines</div>`;
      current.querySelector(".morph-current-text").textContent = text;
    }
    const grid = $("morph-grid");
    grid.innerHTML = "";
    ACTIONS.forEach((action) => {
      const btn = document.createElement("button");
      btn.type = "button";
      btn.className = "morph-btn";
      btn.textContent = action.label;
      btn.disabled = !text;
      btn.addEventListener("click", () => applyMorph(action));
      grid.appendChild(btn);
    });
    const resultBox = $("morph-result");
    if (!state.morphResult) {
      resultBox.hidden = true;
    } else {
      resultBox.hidden = false;
      const summary = $("morph-summary");
      summary.textContent = state.morphResult.summary;
      summary.className = `pill${state.morphResult.error ? " error" : ""}`;
      $("morph-copied").hidden = !state.morphCopied;
      $("morph-undo").hidden = !state.morphPrevious;
      const out = $("morph-output");
      if (state.morphResult.output) {
        out.hidden = false;
        out.textContent = state.morphResult.output;
      } else {
        out.hidden = true;
      }
    }
    $("auto-clean-toggle").checked = state.autoClean;
  }

  function applyMorph(action) {
    const input = state.currentText;
    const result = action.run(input);
    state.morphResult = result;
    if (result.output && result.output !== input) {
      state.morphPrevious = input;
      setClipboard(result.output);
      state.morphCopied = true;
      setTimeout(() => { state.morphCopied = false; renderMorph(); }, 1500);
    }
    renderMorph();
    renderClipboard();
  }

  function pinIcon(filled) {
    return filled
      ? `<svg viewBox="0 0 16 16" width="12" height="12" aria-hidden="true"><path fill="currentColor" d="M9.2 1.5h3.1c.4 0 .7.4.6.8l-.6 2.2 1.5 1.5c.3.3.1.8-.3.8H9.7L8.4 14.2c-.1.4-.7.4-.8 0L6.3 6.8H2.5c-.4 0-.6-.5-.3-.8L3.7 4.5 3.1 2.3c-.1-.4.2-.8.6-.8h3.1l.6-1.1c.2-.4.8-.4 1 0l.8 1.1z"/></svg>`
      : `<svg viewBox="0 0 16 16" width="12" height="12" aria-hidden="true"><path fill="none" stroke="currentColor" stroke-width="1.15" stroke-linejoin="round" d="M6.2 1.8h3.6l.5 2.4 1.6 1.6H4.1l1.6-1.6.5-2.4zM8 5.8v8.2"/></svg>`;
  }

  function shelfIcon(kind) {
    if (kind === "url") {
      return `<svg viewBox="0 0 16 16" width="16" height="16" aria-hidden="true"><circle cx="8" cy="8" r="6.2" fill="none" stroke="currentColor" stroke-width="1.2"/><path fill="none" stroke="currentColor" stroke-width="1.2" d="M2 8h12M8 1.8c1.8 1.8 2.7 3.8 2.7 6.2S9.8 12.4 8 14.2C6.2 12.4 5.3 10.4 5.3 8S6.2 3.6 8 1.8z"/></svg>`;
    }
    if (kind === "file") {
      return `<svg viewBox="0 0 16 16" width="16" height="16" aria-hidden="true"><path fill="currentColor" d="M4 1.5h5.2L13 5.3V14a.5.5 0 0 1-.5.5h-8A.5.5 0 0 1 4 14V2a.5.5 0 0 1 .5-.5zm5 1.1V5h2.4L9 2.6z"/></svg>`;
    }
    return `<svg viewBox="0 0 16 16" width="16" height="16" aria-hidden="true"><path fill="currentColor" d="M3.5 1.5h6.2L13 4.8V14a.5.5 0 0 1-.5.5h-9A.5.5 0 0 1 3 14V2a.5.5 0 0 1 .5-.5zM5 7h6v1H5V7zm0 2.5h6v1H5v-1zm0 2.5h4v1H5v-1z"/></svg>`;
  }

  function renderShelf() {
    const list = $("shelf-list");
    const empty = $("shelf-empty");
    const items = sortedShelf();
    $("shelf-count").textContent = `${state.shelf.length} items`;
    list.innerHTML = "";
    renderBadge();
    if (!items.length) {
      empty.hidden = false;
      return;
    }
    empty.hidden = true;
    items.forEach((item) => {
      const row = document.createElement("div");
      row.className = `shelf-row${item.pinned ? " pinned" : ""}`;
      const icon = document.createElement("div");
      icon.className = `shelf-icon ${item.kind}`;
      icon.innerHTML = shelfIcon(item.kind);
      const meta = document.createElement("div");
      meta.className = "shelf-meta";
      const title = document.createElement("div");
      title.className = "shelf-title";
      title.textContent = item.title;
      const sub = document.createElement("div");
      sub.className = `shelf-sub${state.copiedShelf === item.id ? " copied" : ""}`;
      sub.textContent = state.copiedShelf === item.id ? "Copied!" : item.subtitle;
      meta.append(title, sub);
      const copy = document.createElement("button");
      copy.type = "button";
      copy.className = "icon-btn";
      copy.title = "Copy";
      copy.innerHTML = `<svg viewBox="0 0 16 16" width="12" height="12" aria-hidden="true"><rect x="5.5" y="5.5" width="8" height="8" rx="1.2" fill="none" stroke="currentColor" stroke-width="1.2"/><path fill="none" stroke="currentColor" stroke-width="1.2" d="M10.5 5.5V3.7A1.2 1.2 0 0 0 9.3 2.5H3.7A1.2 1.2 0 0 0 2.5 3.7v5.6A1.2 1.2 0 0 0 3.7 10.5H5.5"/></svg>`;
      copy.addEventListener("click", () => {
        state.copiedShelf = item.id;
        if (item.kind !== "file") setClipboard(item.value || item.subtitle);
        renderShelf();
        renderClipboard();
        renderMorph();
        setTimeout(() => {
          if (state.copiedShelf === item.id) {
            state.copiedShelf = null;
            renderShelf();
          }
        }, 1200);
      });
      const pin = document.createElement("button");
      pin.type = "button";
      pin.className = `icon-btn${item.pinned ? " pinned" : ""}`;
      pin.title = item.pinned ? "Unpin" : "Pin";
      pin.innerHTML = pinIcon(item.pinned);
      pin.addEventListener("click", () => {
        item.pinned = !item.pinned;
        renderShelf();
      });
      const remove = document.createElement("button");
      remove.type = "button";
      remove.className = "icon-btn";
      remove.title = "Remove";
      remove.innerHTML = `<svg viewBox="0 0 16 16" width="12" height="12" aria-hidden="true"><circle cx="8" cy="8" r="6.2" fill="none" stroke="currentColor" stroke-width="1.2"/><path d="M5.6 5.6 10.4 10.4M10.4 5.6 5.6 10.4" stroke="currentColor" stroke-width="1.2" stroke-linecap="round"/></svg>`;
      remove.addEventListener("click", () => {
        state.shelf = state.shelf.filter((s) => s.id !== item.id);
        renderShelf();
      });
      row.append(icon, meta, copy);
      if (item.kind === "file") {
        const reveal = document.createElement("button");
        reveal.type = "button";
        reveal.className = "icon-btn";
        reveal.title = "Reveal in Finder";
        reveal.innerHTML = `<svg viewBox="0 0 16 16" width="12" height="12" aria-hidden="true"><path fill="currentColor" d="M1.8 4.2A1.2 1.2 0 0 1 3 3h3.1l1.2 1.3H13a1.2 1.2 0 0 1 1.2 1.2V12A1.2 1.2 0 0 1 13 13.2H3A1.2 1.2 0 0 1 1.8 12V4.2z"/></svg>`;
        row.appendChild(reveal);
      }
      row.append(pin, remove);
      list.appendChild(row);
    });
  }

  function toolById(id) {
    return TOOLS.find((tool) => tool.id === id) || TOOLS[0];
  }

  function renderTabs() {
    state.slots.forEach((id, index) => {
      const btn = $(`tab-${index}`);
      btn.textContent = toolById(id).tab;
      const active = !state.settings && state.slot === index;
      btn.classList.toggle("active", active);
      btn.setAttribute("aria-selected", active ? "true" : "false");
    });
  }

  function hideAllPanels() {
    ["clipboard", "morph", "shelf", "generic", "settings"].forEach((name) => {
      $(`panel-${name}`).hidden = true;
    });
  }

  function renderGeneric(tool) {
    $("generic-tool").innerHTML = `<h3>${tool.name}</h3><p>${tool.summary}</p><div class="card">This tool is available in the macOS app. Use Settings to place it on Tab 1, Tab 2, or Tab 3.</div>`;
  }

  function renderSettings() {
    const row = $("slot-row");
    row.innerHTML = "";
    state.slots.forEach((id, index) => {
      const btn = document.createElement("button");
      btn.type = "button";
      btn.className = `slot-btn${state.editingSlot === index ? " active" : ""}`;
      btn.innerHTML = `<div>Tab ${index + 1}</div><strong>${toolById(id).tab}</strong>`;
      btn.addEventListener("click", () => {
        state.editingSlot = index;
        renderSettings();
      });
      row.appendChild(btn);
    });
    const list = $("tool-pick-list");
    list.innerHTML = "";
    TOOLS.forEach((tool) => {
      const assigned = state.slots.indexOf(tool.id);
      const btn = document.createElement("button");
      btn.type = "button";
      btn.className = `tool-pick${state.slots[state.editingSlot] === tool.id ? " current" : ""}`;
      btn.innerHTML = `<strong>${tool.name}${assigned >= 0 ? ` · Tab ${assigned + 1}` : ""}</strong><span>${tool.summary}</span>`;
      btn.addEventListener("click", () => assignTool(tool.id, state.editingSlot));
      list.appendChild(btn);
    });
  }

  function assignTool(id, slot) {
    if (state.slots[slot] === id) return;
    const other = state.slots.indexOf(id);
    if (other >= 0) {
      const current = state.slots[slot];
      state.slots[slot] = id;
      state.slots[other] = current;
    } else {
      state.slots[slot] = id;
    }
    renderTabs();
    renderSettings();
  }

  function showLoginError(message) {
    const error = $("login-error");
    error.hidden = !message;
    error.textContent = message || "";
  }

  function renderLogin() {
    $("login-email-step").hidden = state.awaitingCode;
    $("login-code-step").hidden = !state.awaitingCode;
    if (state.awaitingCode) {
      $("login-title").textContent = "Check your email";
      $("login-subtitle").textContent = `Enter the 6-digit code we sent to ${state.email}`;
      $("login-code").focus();
    } else {
      $("login-title").textContent = "Sign in to MyPocketBar";
      $("login-subtitle").textContent = "Enter your email to get a verification code";
    }
  }

  function setSignedIn(signedIn, email) {
    state.signedIn = signedIn;
    state.email = email || "";
    $("login-panel").hidden = signedIn;
    $("settings-btn").hidden = !signedIn;
    $("account-email").textContent = state.email || "Signed in";
    renderBadge();
    if (signedIn) {
      showLoginError("");
      setSlot(state.slot);
    } else {
      state.settings = false;
      state.awaitingCode = false;
      $("tab-bar").hidden = true;
      $("settings-head").hidden = true;
      hideAllPanels();
      $("login-code").value = "";
      renderLogin();
    }
  }

  function setSettings(open) {
    if (!state.signedIn) return;
    state.settings = open;
    $("tab-bar").hidden = open;
    $("settings-head").hidden = !open;
    if (open) {
      hideAllPanels();
      $("panel-settings").hidden = false;
      $("account-email").textContent = state.email || "Signed in";
      renderSettings();
    } else {
      setSlot(state.slot);
    }
    renderTabs();
  }

  function setSlot(slot) {
    if (!state.signedIn) return;
    state.slot = slot;
    state.settings = false;
    $("login-panel").hidden = true;
    $("tab-bar").hidden = false;
    $("settings-head").hidden = true;
    const id = state.slots[slot];
    state.tab = id;
    hideAllPanels();
    if (id === "clipboard" || id === "morph" || id === "shelf") {
      $(`panel-${id}`).hidden = false;
    } else {
      $("panel-generic").hidden = false;
      renderGeneric(toolById(id));
    }
    renderTabs();
    if (id === "morph") renderMorph();
  }

  function setTab(tab) {
    const slot = state.slots.indexOf(tab);
    setSlot(slot >= 0 ? slot : 0);
  }

  function addShelfItem(item) {
    const existing = state.shelf.find((s) => s.kind === item.kind && (s.value || s.subtitle) === (item.value || item.subtitle));
    if (existing) {
      state.shelf = [existing, ...state.shelf.filter((s) => s.id !== existing.id)];
    } else {
      state.shelf.unshift({ id: uid(), pinned: false, ...item });
    }
    renderShelf();
  }

  function tickClock() {
    const now = new Date();
    $("menu-clock").textContent = now.toLocaleTimeString([], { hour: "numeric", minute: "2-digit" });
  }

  document.querySelectorAll(".seg").forEach((btn) => {
    btn.addEventListener("click", () => setSlot(Number(btn.dataset.slot)));
  });

  $("clip-search").addEventListener("input", (e) => {
    state.query = e.target.value;
    renderClipboard();
  });

  $("clear-history").addEventListener("click", () => {
    state.clips = state.clips.filter((c) => c.pinned);
    renderClipboard();
  });

  $("morph-refresh").addEventListener("click", () => renderMorph());

  $("morph-undo").addEventListener("click", () => {
    if (!state.morphPrevious) return;
    setClipboard(state.morphPrevious);
    state.morphResult = { output: state.morphPrevious, summary: "Restored previous clipboard", error: false };
    state.morphPrevious = null;
    renderMorph();
    renderClipboard();
  });

  $("auto-clean-toggle").addEventListener("change", (e) => {
    state.autoClean = e.target.checked;
    if (state.autoClean) {
      const cleaned = cleanURLString(state.currentText.trim());
      if (cleaned && !/\s/.test(state.currentText.trim())) {
        setClipboard(cleaned[0]);
        state.showAutoCleaned = true;
        renderClipboard();
        renderMorph();
        setTimeout(() => { state.showAutoCleaned = false; renderClipboard(); }, 2500);
      }
    }
  });

  $("stash-clipboard").addEventListener("click", () => {
    const t = state.currentText.trim();
    if (!t) return;
    if (/^https?:\/\/\S+$/i.test(t)) {
      let host = t;
      try { host = new URL(t).host; } catch { /* keep raw */ }
      addShelfItem({ kind: "url", title: host, subtitle: t, value: t });
    } else {
      addShelfItem({ kind: "text", title: t.split("\n")[0].slice(0, 40), subtitle: `${t.length} chars`, value: t });
    }
  });

  $("add-file").addEventListener("click", () => {
    addShelfItem({ kind: "file", title: "Screenshot.png", subtitle: "~/Desktop", value: "~/Desktop/Screenshot.png" });
  });

  $("clear-unpinned").addEventListener("click", () => {
    state.shelf = state.shelf.filter((s) => s.pinned);
    renderShelf();
  });

  const dropzone = $("dropzone");
  ["dragenter", "dragover"].forEach((ev) => {
    dropzone.addEventListener(ev, (e) => {
      e.preventDefault();
      dropzone.classList.add("targeted");
    });
  });
  ["dragleave", "drop"].forEach((ev) => {
    dropzone.addEventListener(ev, (e) => {
      e.preventDefault();
      dropzone.classList.remove("targeted");
    });
  });
  dropzone.addEventListener("drop", (e) => {
    const file = e.dataTransfer.files[0];
    const text = e.dataTransfer.getData("text");
    if (file) addShelfItem({ kind: "file", title: file.name, subtitle: "Dropped file", value: file.name });
    else if (text) {
      if (/^https?:\/\/\S+$/i.test(text.trim())) {
        let host = text.trim();
        try { host = new URL(text.trim()).host; } catch { /* keep */ }
        addShelfItem({ kind: "url", title: host, subtitle: text.trim(), value: text.trim() });
      } else {
        addShelfItem({ kind: "text", title: text.trim().slice(0, 40), subtitle: `${text.trim().length} chars`, value: text.trim() });
      }
    }
  });

  menubar.addEventListener("click", () => {
    const open = popover.hidden;
    popover.hidden = !open;
    menubar.setAttribute("aria-expanded", open ? "true" : "false");
  });

  $("quit-btn").addEventListener("click", () => {
    popover.hidden = true;
    menubar.setAttribute("aria-expanded", "false");
  });

  $("login-send").addEventListener("click", () => {
    const email = $("login-email").value.trim().toLowerCase();
    if (!email.includes("@") || !email.includes(".")) {
      showLoginError("Enter a valid email address.");
      return;
    }
    state.email = email;
    state.awaitingCode = true;
    showLoginError("");
    renderLogin();
  });
  $("login-resend").addEventListener("click", () => {
    showLoginError("");
  });
  $("login-other-email").addEventListener("click", () => {
    state.awaitingCode = false;
    $("login-code").value = "";
    showLoginError("");
    renderLogin();
  });
  $("login-code").addEventListener("input", (e) => {
    e.target.value = e.target.value.replace(/\D/g, "").slice(0, 6);
  });
  $("login-verify").addEventListener("click", () => {
    const code = $("login-code").value.trim();
    if (!/^\d{6}$/.test(code)) {
      showLoginError("Enter the 6-digit code from your email.");
      return;
    }
    setSignedIn(true, state.email);
  });
  $("login-email").addEventListener("keydown", (e) => {
    if (e.key === "Enter") $("login-send").click();
  });
  $("login-code").addEventListener("keydown", (e) => {
    if (e.key === "Enter") $("login-verify").click();
  });
  $("sign-out").addEventListener("click", () => setSignedIn(false));

  $("settings-btn").addEventListener("click", () => setSettings(!state.settings));
  $("settings-done").addEventListener("click", () => setSettings(false));
  $("reset-slots").addEventListener("click", () => {
    state.slots = ["clipboard", "morph", "shelf"];
    state.editingSlot = 0;
    renderTabs();
    renderSettings();
  });

  tickClock();
  setInterval(tickClock, 30000);
  renderClipboard();
  renderMorph();
  renderShelf();
  renderLogin();
  setSignedIn(false);
})();
