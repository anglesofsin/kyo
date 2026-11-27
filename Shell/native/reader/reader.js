// SPDX-License-Identifier: BSD-2-Clause
// Executes only in the active document. No browser IPC or privileged APIs are exposed.
const portuguese = look.language === "pt-BR" || (look.language === "system" && navigator.language.toLowerCase().startsWith("pt"));
const tr = (en, pt) => portuguese ? pt : en;
const stateKey = Symbol.for("kyo.reader.state");
const previous = window[stateKey];
if (previous && typeof previous.close === "function") {
    previous.close();
    return;
}
const original = {
    body: document.body,
    overflow: document.documentElement.style.getPropertyValue("overflow"),
    priority: document.documentElement.style.getPropertyPriority("overflow"),
    inert: document.body ? document.body.inert : false,
    focus: document.activeElement,
    scroll: window.scrollY
};
let article = null;
try {
    if (document.body && document.getElementsByTagName("*").length <= 50000)
        article = new Readability(document.cloneNode(true), {maxElemsToParse: 50000, charThreshold: 300, disableJSONLD: true}).parse();
} catch (_) {}
const host = document.createElement("kyo-reader-view");
host.style.cssText = "all:initial!important;position:fixed!important;inset:0!important;z-index:2147483647!important;display:block!important;";
const shadow = host.attachShadow({mode: "closed"});
const sheet = document.createElement("style");
sheet.textContent = `
:host{color-scheme:light dark}*{box-sizing:border-box}
.surface{position:absolute;inset:0;overflow:auto;background:var(--surface);color:var(--ink);font:var(--size)/1.75 var(--font)}
.surface.light{--surface:#faf9f6;--ink:#303432;--quiet:#68716c;--line:#dcded9;color-scheme:light}
.surface.dark{--surface:#242628;--ink:#e9e9e5;--quiet:#b3b9b3;--line:#44494a;color-scheme:dark}
.controls{position:sticky;top:0;z-index:1;display:flex;justify-content:flex-end;gap:4px;padding:10px 18px;background:var(--surface);border-bottom:1px solid var(--line);font:13px system-ui,sans-serif}
button{font:inherit;color:inherit;background:transparent;border:0;border-radius:6px;padding:6px 10px;cursor:pointer}
button:hover{background:color-mix(in srgb,var(--ink) 8%,transparent)}button:focus-visible{outline:2px solid var(--quiet)}
article{max-width:760px;margin:0 auto;padding:40px 32px 100px;overflow-wrap:anywhere}
h1{font-size:1.9em;line-height:1.2;letter-spacing:-.025em;margin:0 0 24px}
h2,h3,h4,h5,h6{line-height:1.3;margin:1.6em 0 .6em}p{margin:.8em 0 1.2em}
.credit{font:13px/1.6 system-ui,sans-serif;color:var(--quiet);margin:0 0 32px}
a{color:inherit;text-underline-offset:.15em}img{display:block;max-width:100%;height:auto;margin:24px auto;border-radius:6px}
pre{overflow:auto;padding:16px;border:1px solid var(--line);border-radius:8px}code{font-family:ui-monospace,monospace;font-size:.85em}
blockquote{margin:24px 0;padding-left:24px;border-left:3px solid var(--line)}
table{border-collapse:collapse;display:block;overflow:auto;max-width:100%}td,th{padding:8px;border-bottom:1px solid var(--line)}
`;
try {
    const constructed = new CSSStyleSheet();
    constructed.replaceSync(sheet.textContent);
    shadow.adoptedStyleSheets = [constructed];
} catch (_) { shadow.appendChild(sheet); }
const surface = document.createElement("div");
surface.setAttribute("role", "dialog");
surface.setAttribute("aria-modal", "true");
surface.setAttribute("aria-label", tr("Reader view", "Modo leitura"));
surface.className = "surface " + (look.dark ? "dark" : "light");
surface.tabIndex = -1;
let size = [16, 18, 20, 23, 26].includes(look.size) ? look.size : 18;
let serif = look.font !== "sans";
let closed = false;
const sizes = [16, 18, 20, 23, 26];
function applyLook() {
    surface.style.setProperty("--size", size + "px");
    surface.style.setProperty("--font", serif ? 'ui-serif,"New York",Georgia,serif' : '-apple-system,BlinkMacSystemFont,system-ui,sans-serif');
}
applyLook();
const controls = document.createElement("nav");
controls.className = "controls";
controls.setAttribute("aria-label", tr("Reader controls", "Controles de leitura"));
const container = document.createElement("article");
const title = document.createElement("h1");
title.textContent = article && article.title ? article.title : document.title;
container.appendChild(title);
const credit = document.createElement("p");
credit.className = "credit";
const words = article && article.textContent ? article.textContent.trim().split(/\s+/).length : 0;
const minutes = Math.max(1, Math.ceil(words / 220));
credit.textContent = [location.hostname, article && article.byline, words > 0 ? tr(minutes + " min read", minutes + " min de leitura") : ""].filter(Boolean).join(" · ");
if (article && (article.dir === "rtl" || article.dir === "ltr")) container.dir = article.dir;
if (document.documentElement.lang) container.lang = document.documentElement.lang;
container.appendChild(credit);
const allowed = new Set("p div section article span h1 h2 h3 h4 h5 h6 ul ol li em strong b i u s blockquote pre code figure figcaption img a table thead tbody tfoot tr th td hr br sub sup dl dt dd".split(" "));
const blocked = new Set("script style iframe object embed form input button textarea select template svg math link meta video audio".split(" "));
function webUrl(raw) {
    try {
        const url = new URL(raw, location.href);
        return ["https:", "http:"].includes(url.protocol) && !url.username && !url.password ? url.href : null;
    } catch (_) { return null; }
}
let remaining = 50000;
function copySafe(node, destination, depth) {
    if (--remaining < 0 || depth > 128) return;
    if (node.nodeType === Node.TEXT_NODE) {
        destination.appendChild(document.createTextNode(node.textContent));
        return;
    }
    if (node.nodeType !== Node.ELEMENT_NODE) return;
    const tag = node.localName.toLowerCase();
    if (blocked.has(tag)) return;
    const element = allowed.has(tag) ? document.createElement(tag) : document.createElement("span");
    if (tag === "a") {
        const href = webUrl(node.getAttribute("href"));
        if (href) element.setAttribute("href", href);
        element.setAttribute("rel", "noreferrer noopener");
    }
    if (tag === "img") {
        const raw = node.getAttribute("src");
        if (!raw) return;
        const src = webUrl(raw);
        if (!src) return;
        element.setAttribute("src", src);
        element.setAttribute("alt", node.getAttribute("alt") || "");
        element.setAttribute("loading", "lazy");
        element.setAttribute("referrerpolicy", "no-referrer");
    }
    if (node.getAttribute("dir") === "rtl" || node.getAttribute("dir") === "ltr") element.dir = node.getAttribute("dir");
    for (const child of node.childNodes) copySafe(child, element, depth + 1);
    destination.appendChild(element);
}
if (article && article.content && article.content.length <= 4 * 1024 * 1024) {
    const parsed = document.createElement("template");
    parsed.innerHTML = article.content;
    for (const node of parsed.content.childNodes) copySafe(node, container, 0);
} else {
    const unavailable = document.createElement("p");
    unavailable.textContent = tr("Reader view is not available for this page. Close reader to return to the original page.", "O modo leitura não está disponível para esta página. Feche para voltar à página original.");
    container.appendChild(unavailable);
}
function close() {
    if (closed) return;
    closed = true;
    observer.disconnect();
    window.removeEventListener("pagehide", close);
    window.removeEventListener("keydown", onKey, true);
    host.remove();
    if (original.overflow) document.documentElement.style.setProperty("overflow", original.overflow, original.priority);
    else document.documentElement.style.removeProperty("overflow");
    if (original.body) original.body.inert = original.inert;
    if (original.focus && original.focus.isConnected && original.focus.focus) original.focus.focus({preventScroll: true});
    window.scrollTo(0, original.scroll);
    delete window[stateKey];
}
function onKey(event) {
    if (event.key === "Tab") {
        const targets = Array.from(shadow.querySelectorAll('button:not([disabled]),a[href]')).filter(node => node.getClientRects().length > 0);
        const active = shadow.activeElement;
        if (!targets.length) { event.preventDefault(); surface.focus(); return; }
        if (event.shiftKey && (active === targets[0] || !targets.includes(active))) {
            event.preventDefault(); targets[targets.length - 1].focus();
        } else if (!event.shiftKey && (active === targets[targets.length - 1] || !targets.includes(active))) {
            event.preventDefault(); targets[0].focus();
        }
    }
    if (event.key === "Escape") {
        event.preventDefault();
        event.stopImmediatePropagation();
        close();
    }
}
function button(label, action, accessibleLabel = label) {
    const control = document.createElement("button");
    control.type = "button";
    control.textContent = label;
    control.setAttribute("aria-label", accessibleLabel);
    control.addEventListener("click", action);
    controls.appendChild(control);
    return control;
}
function updateSizeControls() {
    smaller.disabled = size <= sizes[0];
    larger.disabled = size >= sizes[sizes.length - 1];
}
const smaller = button("A−", () => {
    size = sizes[Math.max(0, sizes.indexOf(size) - 1)]; applyLook(); updateSizeControls();
}, tr("Decrease text size", "Diminuir texto"));
const larger = button("A+", () => {
    size = sizes[Math.min(sizes.length - 1, sizes.indexOf(size) + 1)]; applyLook(); updateSizeControls();
}, tr("Increase text size", "Aumentar texto"));
updateSizeControls();
button(tr("Font", "Fonte"), () => { serif = !serif; applyLook(); });
button(tr("Close reader", "Fechar leitura"), close);
const observer = new MutationObserver(() => { if (!host.isConnected) close(); });
surface.append(controls, container);
shadow.appendChild(surface);
document.documentElement.style.setProperty("overflow", "hidden", "important");
if (document.body) document.body.inert = true;
document.documentElement.appendChild(host);
window[stateKey] = {close};
window.addEventListener("keydown", onKey, true);
window.addEventListener("pagehide", close);
observer.observe(document.documentElement, {childList: true});
surface.focus({preventScroll: true});
