// Static app browser for Flatstore.
//
// Runs in the browser. It only reads static JSON/XML files and does not execute
// manifests or build scripts.

const state = {
  apps: [],
  category: "",
  query: "",
};

const searchInput = document.getElementById("search");
const categoryFilter = document.getElementById("category-filter");
const appList = document.getElementById("app-list");
const featuredList = document.getElementById("featured-list");
const popularList = document.getElementById("popular-list");
const newList = document.getElementById("new-list");
const resultCount = document.getElementById("result-count");
const catalogError = document.getElementById("catalog-error");
const dialog = document.getElementById("app-dialog");
const dialogContent = document.getElementById("dialog-content");
const closeDialogButton = document.getElementById("close-dialog");
const installDialog = document.getElementById("install-dialog");
const installDialogContent = document.getElementById("install-dialog-content");
const closeInstallDialogButton = document.getElementById("close-install-dialog");
const REPO_FILE_URL = "https://flatstore.purplecontroller.com/flatstore.flatpakrepo";

function escapeHtml(value) {
  return String(value ?? "")
    .replaceAll("&", "&amp;")
    .replaceAll("<", "&lt;")
    .replaceAll(">", "&gt;")
    .replaceAll('"', "&quot;")
    .replaceAll("'", "&#039;");
}

function iconHtml(app, className) {
  if (app.icon) {
    return `<img class="${className}" src="${escapeHtml(app.icon)}" alt="" loading="lazy">`;
  }
  const letter = (app.name || app.id || "?").trim().charAt(0).toUpperCase();
  return `<div class="${className} app-icon placeholder" aria-hidden="true">${escapeHtml(letter)}</div>`;
}

function categoryBadges(app) {
  return (app.categories || [])
    .slice(0, 2)
    .map((category) => `<span class="badge">${escapeHtml(category)}</span>`)
    .join(" ");
}

const OARS_LABELS = {
  "violence-cartoon": "Cartoon violence",
  "violence-fantasy": "Fantasy violence",
  "violence-bloodshed": "Bloodshed",
  "violence-realistic": "Realistic violence",
  "violence-intense-depiction": "Intense violence",
  "language-profanity": "Profanity",
  "language-humor": "Crude humor",
  "language-inappropriate": "Inappropriate language",
  "social-chat": "Chat / user interaction",
  "social-audio": "Voice chat",
  "social-location": "Location sharing",
  "social-contacts": "Contact list access",
  "money-purchasing": "In-app purchases",
  "money-gambling": "Gambling",
  "alcohol-use": "Alcohol use",
  "tobacco-use": "Tobacco use",
  "drugs-use": "Drug use",
  "sex-explicit": "Explicit sexual content",
  "sex-nudity": "Nudity",
  "self-harm": "Self-harm",
  "fear": "Scary content",
  "despicable-humor": "Despicable humor",
};

const OARS_LEVELS = ["none", "mild", "moderate", "intense"];

function oarsEntries(app) {
  return Object.entries(app.content_rating || {})
    .filter(([key]) => key in OARS_LABELS)
    .map(([key, value]) => [OARS_LABELS[key], String(value).toLowerCase()]);
}

const OARS_ADULT_ATTRIBUTES = new Set([
  "sex-explicit",
  "sex-nudity",
  "violence-realistic",
  "violence-bloodshed",
  "self-harm",
  "drugs-use",
  "tobacco-use",
  "alcohol-use",
  "money-gambling",
]);

// Estimate an age band from OARS 1.1 content descriptors.
// Apps without publisher OARS data get a clearly labeled Flatstore default
// estimate so every listed app has an age rating.
function ageFromOars(app) {
  const rawEntries = Object.entries(app.content_rating || {})
    .filter(([, value]) => typeof value === "string")
    .map(([key, value]) => [key, value.toLowerCase()]);

  if (!rawEntries.length) {
    const fallbackAge = app.default_age || "12+";
    return {
      age: fallbackAge,
      severity: "moderate",
      known: true,
      source: "flatstore-default",
    };
  }

  const present = rawEntries.filter(([, level]) => level !== "none" && OARS_LEVELS.includes(level));
  const highest = present.reduce(
    (max, [, level]) => Math.max(max, OARS_LEVELS.indexOf(level)),
    0
  );
  const severity = OARS_LEVELS[highest];

  let age;
  if (severity === "intense") {
    age = rawEntries.some(([key, level]) => level === "intense" && OARS_ADULT_ATTRIBUTES.has(key))
      ? "18+"
      : "16+";
  } else if (severity === "moderate") {
    age = "12+";
  } else if (severity === "mild") {
    age = "7+";
  } else {
    age = "All ages";
  }

  return { age, severity, known: true, source: app.rating_source || "publisher" };
}

function ageBadge(app) {
  const info = ageFromOars(app);
  if (!info.known) {
    return '<span class="badge muted-badge">Age not specified</span>';
  }
  const suffix = info.source === "flatstore-default" ? " (default)" : "";
  return `<span class="badge age-badge">Age ${escapeHtml(info.age)}${suffix}</span>`;
}

const REVIEWED_TOOLTIP =
  "Reviewed app: Flatstore maintainers checked this app's manifest, permissions, and metadata before publication. Extra permissions are shown in the app details; this is not a security guarantee.";
const COMMUNITY_TOOLTIP =
  "Community maintained: this packaging is updated by the community. Flatstore still reviews changes before publishing, but upstream releases and maintenance are community-driven. Extra permissions are shown in the app details.";

// Inline mark shown right after an app title. Normal apps get a green checkmark;
// community-maintained apps get a yellow checkmark with an "i" for extra info.
// Hovering or focusing explains why the mark is there.
function trustBadge(app) {
  const community = Boolean(app.community);
  const tooltip = community ? COMMUNITY_TOOLTIP : REVIEWED_TOOLTIP;
  const label = community ? "Community maintained" : "Reviewed app";
  const glyph = community ? "✓i" : "✓";
  return `<span class="trust-badge ${community ? "trust-community" : "trust-reviewed"}" data-tooltip="${escapeHtml(tooltip)}" aria-label="${escapeHtml(label)}: ${escapeHtml(tooltip)}">${glyph}</span>`;
}

function appCard(app, extraBadge = "") {
  return `
    <button class="app-card" type="button" data-app-id="${escapeHtml(app.id)}">
      ${iconHtml(app, "app-icon")}
      <div>
        <h3>${escapeHtml(app.name)}${trustBadge(app)}</h3>
        <p>${escapeHtml(app.summary)}</p>
        ${ageBadge(app)}
        ${extraBadge}
        ${categoryBadges(app)}
      </div>
    </button>
  `;
}

function matchesQuery(app, query) {
  if (!query) return true;
  const haystack = [app.name, app.id, app.summary, app.developer, ...(app.categories || [])]
    .join(" ")
    .toLowerCase();
  return haystack.includes(query.toLowerCase());
}

function attachCardHandlers(container) {
  container.querySelectorAll(".app-card").forEach((button) => {
    button.addEventListener("click", () => openAppById(button.dataset.appId));
  });
}

function renderSection(container, apps, emptyText, badgeFn) {
  container.innerHTML = apps.length
    ? apps.map((app) => appCard(app, badgeFn ? badgeFn(app) : "")).join("")
    : `<p class="muted">${escapeHtml(emptyText)}</p>`;
  attachCardHandlers(container);
}

function renderFeatured() {
  const featured = state.apps.filter((app) => app.featured);
  renderSection(featuredList, featured, "No featured apps have been configured yet.", () => '<span class="badge">Featured</span>');
}

function renderPopular() {
  const ranked = [...state.apps]
    .filter((app) => Number(app.downloads) > 0)
    .sort((a, b) => Number(b.downloads) - Number(a.downloads) || a.name.localeCompare(b.name));

  // If no real counts exist yet, show featured/all apps with an honest note.
  if (!ranked.length) {
    renderSection(
      popularList,
      state.apps.slice(0, 6),
      "No apps available.",
      () => '<span class="badge muted-badge">Counts not enabled yet</span>'
    );
    return;
  }

  renderSection(popularList, ranked.slice(0, 6), "No download data yet.", (app) => `<span class="badge">${Number(app.downloads)} downloads</span>`);
}

function parseDate(value) {
  const time = Date.parse(value || "");
  return Number.isNaN(time) ? 0 : time;
}

function renderNew() {
  const recent = [...state.apps]
    .sort((a, b) => parseDate(b.updated || b.added) - parseDate(a.updated || a.added) || a.name.localeCompare(b.name))
    .slice(0, 6);
  renderSection(newList, recent, "No apps available.", (app) => {
    const date = app.updated || app.added;
    return date ? `<span class="badge">Updated ${escapeHtml(date)}</span>` : "";
  });
}

function populateCategories() {
  const categories = new Set();
  state.apps.forEach((app) => {
    (app.categories || []).forEach((category) => categories.add(category));
  });

  [...categories].sort().forEach((category) => {
    const option = document.createElement("option");
    option.value = category;
    option.textContent = category;
    categoryFilter.append(option);
  });
}

function renderApps() {
  const visible = state.apps.filter((app) => {
    const categoryMatches = !state.category || (app.categories || []).includes(state.category);
    return categoryMatches && matchesQuery(app, state.query);
  });

  resultCount.textContent = `${visible.length} of ${state.apps.length} app(s) shown`;
  renderSection(appList, visible, "No apps match this search.");
}

function linkList(urls) {
  const labels = {
    homepage: "Homepage",
    bugtracker: "Report a bug",
    "vcs-browser": "Source code",
    donate: "Donate",
  };

  const entries = Object.entries(urls || {});
  if (!entries.length) return "";

  return `
    <div class="detail-section">
      <h3>Links</h3>
      <p>${entries
        .map(([type, url]) => {
          const label = labels[type] || type;
          return `<a href="${escapeHtml(url)}" target="_blank" rel="noopener noreferrer">${escapeHtml(label)}</a>`;
        })
        .join(" · ")}</p>
    </div>
  `;
}

function permissionSection(app) {
  const warning = "This application has access to parts of your system beyond the standard Flatpak sandbox.";
  if (!app.permissions || !app.permissions.length) {
    return `
      <div class="detail-section">
        <h3>Permissions</h3>
        <p class="muted">The reviewed manifest does not request additional Flatpak permissions.</p>
      </div>
    `;
  }

  return `
    <div class="detail-section">
      <h3>Permissions</h3>
      <div class="permission-box">
        <p>${warning}</p>
        <p class="muted">Requesting extra permissions does not mean the application is malicious.</p>
        <ul>
          ${app.permissions
            .map((permission) => `<li><code>${escapeHtml(permission.flag)}</code> — ${escapeHtml(permission.description)}</li>`)
            .join("")}
        </ul>
      </div>
    </div>
  `;
}

function releaseSection(app) {
  if (!app.releases || !app.releases.length) return "";
  return `
    <div class="detail-section">
      <h3>Releases</h3>
      ${app.releases
        .map((release) => `
          <p><strong>${escapeHtml(release.version || "Unknown version")}</strong>
          ${release.date ? `<span class="muted">· ${escapeHtml(release.date)}</span>` : ""}</p>
          ${release.description_html || ""}
        `)
        .join("")}
    </div>
  `;
}

function screenshotSection(app) {
  if (!app.screenshots || !app.screenshots.length) return "";
  return `
    <div class="detail-section">
      <h3>Screenshots</h3>
      ${app.screenshots
        .map(
          (shot) =>
            `<a href="${escapeHtml(shot.url)}" target="_blank" rel="noopener noreferrer">
              <img class="screenshot" src="${escapeHtml(shot.url)}" alt="${escapeHtml(app.name)} screenshot" loading="lazy">
            </a>`
        )
        .join("")}
    </div>
  `;
}

function contentRatingSection(app) {
  const info = ageFromOars(app);
  const entries = oarsEntries(app);
  if (!info.known || !entries.length) {
    const fallback = app.default_age || "12+";
    return `
      <div class="detail-section">
        <h3>Age suitability</h3>
        <p><strong>Age ${escapeHtml(fallback)} (Flatstore default)</strong></p>
        <p class="muted">The publisher did not provide OARS content descriptors. Flatstore applies a conservative default age estimate so every app has age guidance. Accurate OARS metadata from the publisher replaces this default.</p>
      </div>
    `;
  }
  const note = info.source === "flatstore-default"
    ? "Flatstore default estimate, not an official publisher age rating."
    : "Estimated from the app's OARS content descriptors, not an official publisher age rating.";
  return `
    <div class="detail-section">
      <h3>Age suitability</h3>
      <p><strong>Age ${escapeHtml(info.age)}</strong></p>
      <p class="muted">${note}</p>
    </div>
  `;
}

function openAppById(appId) {
  const app = state.apps.find((candidate) => candidate.id === appId);
  if (!app) return;

  const branch = app.bundle?.ref?.split("/").pop() || "stable";
  const installRef = `${app.id}//${branch}`;

  dialogContent.innerHTML = `
    <div class="detail-header">
      ${iconHtml(app, "app-icon")}
      <div>
        <h2>${escapeHtml(app.name)}${trustBadge(app)}</h2>
        <p class="muted">${escapeHtml(app.summary)}</p>
      </div>
    </div>

    <div class="detail-section">
      <button class="install-button" id="show-install-instructions" type="button">Install ${escapeHtml(app.name)}</button>
    </div>

    <div class="detail-meta">
      <span><strong>ID:</strong> <code>${escapeHtml(app.id)}</code></span>
      <span><strong>Developer:</strong> ${escapeHtml(app.developer || "Unknown")}</span>
      <span><strong>License:</strong> ${escapeHtml(app.license || "Not specified")}</span>
      <span><strong>Downloads:</strong> ${Number(app.downloads) > 0 ? escapeHtml(String(app.downloads)) : "Not counted"}</span>
    </div>

    <p>${categoryBadges(app)} ${app.featured ? '<span class="badge">Featured</span>' : ""}</p>

    <div class="detail-section">
      <h3>Description</h3>
      <div>${app.description_html || "No description provided."}</div>
    </div>

    ${contentRatingSection(app)}
    ${permissionSection(app)}
    ${linkList(app.urls)}
    ${screenshotSection(app)}
    ${releaseSection(app)}

    <div class="detail-section">
      <h3>AppStream / appdata XML</h3>
      <p><a href="${escapeHtml(app.metadata)}" target="_blank" rel="noopener noreferrer">Open raw XML</a></p>
      <details>
        <summary>Preview XML</summary>
        <pre class="xml-preview" id="xml-preview">Loading…</pre>
      </details>
    </div>
  `;

  document.getElementById("show-install-instructions").addEventListener("click", () => {
    openInstallInstructions(app, installRef);
  });

  dialog.showModal();

  fetch(app.metadata)
    .then((response) => {
      if (!response.ok) throw new Error(`HTTP ${response.status}`);
      return response.text();
    })
    .then((text) => {
      const preview = document.getElementById("xml-preview");
      if (preview) preview.textContent = text;
    })
    .catch((error) => {
      const preview = document.getElementById("xml-preview");
      if (preview) preview.textContent = `Could not load XML: ${error.message}`;
    });
}

function openInstallInstructions(app, installRef) {
  installDialogContent.innerHTML = `
    <h2 id="install-dialog-title">Install ${escapeHtml(app.name)}</h2>
    <p>First add the Flatstore repository to Flatpak:</p>
    <pre><code>flatpak remote-add --if-not-exists flatstore ${escapeHtml(REPO_FILE_URL)}</code></pre>
    <p>Then install this app:</p>
    <pre><code>flatpak install flatstore ${escapeHtml(installRef)}</code></pre>
  `;
  installDialog.showModal();
}

closeDialogButton.addEventListener("click", () => dialog.close());
dialog.addEventListener("click", (event) => {
  if (event.target === dialog) dialog.close();
});
closeInstallDialogButton.addEventListener("click", () => installDialog.close());
installDialog.addEventListener("click", (event) => {
  if (event.target === installDialog) installDialog.close();
});

searchInput.addEventListener("input", (event) => {
  state.query = event.target.value.trim();
  renderApps();
});

categoryFilter.addEventListener("change", (event) => {
  state.category = event.target.value;
  renderApps();
});

fetch("catalog.json", { cache: "no-cache" })
  .then((response) => {
    if (!response.ok) throw new Error(`HTTP ${response.status}`);
    return response.json();
  })
  .then((catalog) => {
    state.apps = catalog.apps || [];
    renderFeatured();
    renderPopular();
    renderNew();
    populateCategories();
    renderApps();
  })
  .catch((error) => {
    resultCount.textContent = "Catalog unavailable";
    catalogError.hidden = false;
    catalogError.textContent = "Could not load the app catalog. Please try again later.";
  });
