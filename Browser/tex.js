import katex from "./vendor/katex-0.18.7/katex.mjs";

export const selector = '.tex-formula[data-tex-display]';
let stylesReady;

function options(displayMode, onUntrustedCommand) {
    return {
        displayMode,
        output: "htmlAndMathml",
        throwOnError: true,
        trust: () => {
            onUntrustedCommand();
            return false;
        },
        strict: "error",
        maxExpand: 1000,
        maxSize: 20,
        // Each formula gets its own scope: definitions never leak to another.
        macros: {},
    };
}

/** Render one formula, without surrounding dollar delimiters. Invalid TeX throws. */
export function renderToString(source, displayMode = false) {
    let untrustedCommand = false;
    const html = katex.renderToString(source, options(displayMode, () => {
        untrustedCommand = true;
    }));
    // KaTeX otherwise draws only a rejected command's name in red, dropping
    // its arguments from the visible reading. Keep the entire source instead.
    if (untrustedCommand) throw new Error("Untrusted TeX command; original notation required");
    return html;
}

function loadStyles() {
    if (!stylesReady) {
        stylesReady = new Promise((resolve, reject) => {
            const link = document.createElement("link");
            link.rel = "stylesheet";
            // Through the page's import map, which may name a copy versioned
            // by its bytes (fonts too) that is cached for good.
            link.href = import.meta.resolve("./vendor/katex-0.18.7/katex.min.css");
            link.onload = resolve;
            link.onerror = () => {
                link.remove();
                stylesReady = undefined;
                reject(new Error("TeX stylesheet could not be loaded"));
            };
            document.head.append(link);
        });
    }
    return stylesReady;
}

const ERROR_TITLE = "Formula could not be rendered; original notation shown.";
const rendered = new WeakMap();

function displayModeOf(node) {
    return node.dataset.texDisplay === "display" ? "display" : "inline";
}

function nextRender(node) {
    const display = displayModeOf(node);
    const record = rendered.get(node);
    if (record) {
        const contentChanged =
            node.innerHTML !== record.renderedHTML || node.textContent !== record.renderedText;
        const sourceAttrChanged =
            node.dataset.texSource !== undefined && node.dataset.texSource !== record.source;
        const displayChanged = display !== record.display;
        if (!contentChanged && !sourceAttrChanged && !displayChanged) return null;
        const source = contentChanged
            ? node.textContent
            : (node.dataset.texSource ?? record.source);
        return { source, display };
    }
    if (node.dataset.texState === "rendered" && node.dataset.texSource !== undefined) {
        const hasRenderedMarkup = Boolean(node.querySelector?.(".katex"));
        const displayChanged = display !== (node.dataset.texRenderedDisplay ?? display);
        if (hasRenderedMarkup && !displayChanged) {
            rendered.set(node, {
                source: node.dataset.texSource,
                display,
                renderedHTML: node.innerHTML,
                renderedText: node.textContent,
            });
            return null;
        }
        return {
            source: hasRenderedMarkup ? node.dataset.texSource : node.textContent,
            display,
        };
    }
    if (node.dataset.texState === "source" && node.dataset.texSource !== undefined) {
        if (
            node.textContent === node.dataset.texSource &&
            display === node.dataset.texRenderedDisplay
        ) {
            rendered.set(node, {
                source: node.dataset.texSource,
                display,
                renderedHTML: node.innerHTML,
                renderedText: node.textContent,
            });
            return null;
        }
        return { source: node.textContent, display };
    }
    return { source: node.dataset.texSource ?? node.textContent, display };
}

/** Typeset explicitly tagged formulas only; ordinary text is never scanned. */
export async function render(root = document) {
    const formulas = [
        ...(root.matches?.(selector) ? [root] : []),
        ...root.querySelectorAll(selector),
    ];
    const pending = formulas.filter(node => nextRender(node) !== null);
    if (!pending.length) return;
    await loadStyles();
    for (const node of pending) {
        // Inserted ancestors can schedule the same formula while assets load.
        if (!node.isConnected) continue;
        const job = nextRender(node);
        if (!job) continue;
        const { source, display } = job;
        try {
            const html = renderToString(source, display === "display");
            // Only KaTeX output reaches innerHTML, after parsing succeeds with
            // trust disabled. The source itself is always assigned as text.
            node.innerHTML = html;
            node.dataset.texState = "rendered";
            node.dataset.texSource = source;
            node.dataset.texRenderedDisplay = display;
            if (node.title === ERROR_TITLE) {
                if (typeof node.removeAttribute === "function") {
                    node.removeAttribute("title");
                } else {
                    node.title = "";
                }
            }
            rendered.set(node, {
                source,
                display,
                renderedHTML: node.innerHTML,
                renderedText: node.textContent,
            });
        } catch (_) {
            node.textContent = source;
            node.dataset.texState = "source";
            node.dataset.texSource = source;
            node.dataset.texRenderedDisplay = display;
            node.title = ERROR_TITLE;
            rendered.set(node, {
                source,
                display,
                renderedHTML: node.innerHTML,
                renderedText: node.textContent,
            });
        }
    }
}
