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
const nodeGeneration = new WeakMap();
let generationCounter = 0;

function displayModeOf(node) {
    return node.dataset.texDisplay === "display" ? "display" : "inline";
}

function nextRender(node) {
    const display = displayModeOf(node);
    const hasRenderedMarkup = Boolean(node.querySelector?.(".katex"));
    const sourceAttr = node.dataset.texSource;
    const renderedSource = node.dataset.texRenderedSource;
    const renderedDisplay = node.dataset.texRenderedDisplay;
    const record = rendered.get(node);

    if (record) {
        const sourceAttrChanged = sourceAttr !== undefined && sourceAttr !== record.source;
        const displayChanged = display !== record.display;
        const renderedAttrChanged =
            renderedSource !== record.source || renderedDisplay !== record.display;

        if (hasRenderedMarkup) {
            // While renderer-owned KaTeX markup is present, stored data-tex-source
            // is authoritative; never feed KaTeX's combined HTML+MathML textContent
            // back into the TeX parser.
            if (!sourceAttrChanged && !displayChanged && !renderedAttrChanged) return null;
            return { source: sourceAttr ?? record.source, display };
        }

        const contentChanged =
            record.state === "rendered"
                ? true
                : (node.innerHTML !== record.renderedHTML || node.textContent !== record.renderedText);
        if (!contentChanged && !sourceAttrChanged && !displayChanged && !renderedAttrChanged) {
            return null;
        }
        const source = sourceAttrChanged
            ? sourceAttr
            : (contentChanged ? node.textContent : (sourceAttr ?? record.source));
        return { source, display };
    }

    if (node.dataset.texState === "rendered" && sourceAttr !== undefined) {
        if (
            hasRenderedMarkup &&
            renderedSource === sourceAttr &&
            renderedDisplay === display
        ) {
            rendered.set(node, {
                source: sourceAttr,
                display,
                state: "rendered",
                renderedHTML: node.innerHTML,
                renderedText: node.textContent,
            });
            return null;
        }
        if (hasRenderedMarkup) {
            return { source: sourceAttr, display };
        }
        const source =
            renderedSource !== undefined && sourceAttr !== renderedSource
                ? sourceAttr
                : node.textContent;
        return { source, display };
    }

    if (node.dataset.texState === "source" && sourceAttr !== undefined) {
        if (
            !hasRenderedMarkup &&
            renderedSource === sourceAttr &&
            node.textContent === sourceAttr &&
            renderedDisplay === display
        ) {
            rendered.set(node, {
                source: sourceAttr,
                display,
                state: "source",
                renderedHTML: node.innerHTML,
                renderedText: node.textContent,
            });
            return null;
        }
        const source =
            renderedSource !== undefined && sourceAttr !== renderedSource
                ? sourceAttr
                : (hasRenderedMarkup ? sourceAttr : node.textContent);
        return { source, display };
    }

    return { source: sourceAttr ?? node.textContent, display };
}

/** Typeset explicitly tagged formulas only; ordinary text is never scanned. */
export async function render(root = document) {
    const formulas = [
        ...(root.matches?.(selector) ? [root] : []),
        ...root.querySelectorAll(selector),
    ];
    const pending = formulas.filter(node => nextRender(node) !== null);
    if (!pending.length) return;
    const generation = ++generationCounter;
    for (const node of pending) {
        nodeGeneration.set(node, generation);
    }
    await loadStyles();
    for (const node of pending) {
        // Re-verify ownership, connection, and selector match after awaiting assets.
        if (nodeGeneration.get(node) !== generation) continue;
        if (!node.isConnected) continue;
        if (typeof node.matches === "function" && !node.matches(selector)) continue;
        if (
            root !== document &&
            root !== node &&
            typeof root.contains === "function" &&
            !root.contains(node)
        ) {
            continue;
        }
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
            node.dataset.texRenderedSource = source;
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
                state: "rendered",
                renderedHTML: node.innerHTML,
                renderedText: node.textContent,
            });
        } catch (_) {
            node.textContent = source;
            node.dataset.texState = "source";
            node.dataset.texSource = source;
            node.dataset.texRenderedSource = source;
            node.dataset.texRenderedDisplay = display;
            node.title = ERROR_TITLE;
            rendered.set(node, {
                source,
                display,
                state: "source",
                renderedHTML: node.innerHTML,
                renderedText: node.textContent,
            });
        }
    }
}
