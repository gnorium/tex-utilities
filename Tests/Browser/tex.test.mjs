import assert from "node:assert/strict";
import test from "node:test";
import { render, renderToString, selector } from "../../Browser/tex.js";

test("fractions, roots, limits, and matrices retain structure in MathML", () => {
    const fraction = renderToString(String.raw`x_{a.b}=\frac{u+v}{w}`);
    assert.match(fraction, /<mfrac>/);
    assert.match(fraction, /<msub>/);
    assert.match(fraction, /encoding="application\/x-tex"/);
    const display = renderToString(String.raw`\sqrt{xy}+\sum_{i=\theta}^{\infty}z_i`, true);
    assert.match(display, /class="katex-display"/);
    assert.match(display, /<msqrt>/);
    assert.match(display, /<munderover>/);
    const matrix = renderToString(String.raw`\begin{matrix}a & b \\ c & d\end{matrix}`, true);
    assert.equal((matrix.match(/<mtr>/g) || []).length, 2);
    assert.equal((matrix.match(/<mtd>/g) || []).length, 4);
});

test("invalid and recursively expanding formulas stop with a parse error", () => {
    assert.throws(() => renderToString(String.raw`\frac{a`));
    assert.throws(() => renderToString(String.raw`\def\loop{\loop}\loop`), /expansions/);
});

test("source markup and TeX commands cannot introduce active HTML or URLs", () => {
    const literal = renderToString(String.raw`\text{<img src=x onerror=alert(1)>}`);
    assert.doesNotMatch(literal, /<img\b/);
    for (const source of [
        String.raw`\href{javascript:alert(1)}{x}`,
        String.raw`\includegraphics{https://example.com/track.png}`,
        String.raw`\htmlClass{injected}{x}`,
    ]) {
        assert.throws(() => renderToString(source), /Untrusted TeX command|ParseError/);
    }
});

test("macro definitions cannot leak between formulas", () => {
    renderToString(String.raw`\gdef\privateFormula{z}\privateFormula`);
    assert.throws(() => renderToString(String.raw`\privateFormula`));
});

test("render re-renders reused DOM nodes when source or display mode changes", async () => {
    class MockFormulaNode {
        constructor(text, display = "inline") {
            this.isConnected = true;
            this.dataset = { texDisplay: display };
            this.title = "";
            this._html = text;
            this._text = text;
            this.renderWrites = 0;
        }
        get innerHTML() { return this._html; }
        set innerHTML(html) {
            this._html = html;
            this._text = html.replace(/<[^>]+>/g, "");
            this.renderWrites += 1;
        }
        get textContent() { return this._text; }
        set textContent(text) {
            this._text = text;
            this._html = text;
        }
        matches(sel) { return sel === selector; }
        querySelector(sel) {
            return sel === ".katex" && this._html.includes('class="katex') ? {} : null;
        }
        querySelectorAll() { return []; }
        removeAttribute(name) {
            if (name === "title") this.title = "";
        }
    }

    const previousDocument = globalThis.document;
    globalThis.document = {
        head: {
            append(link) {
                queueMicrotask(() => link.onload?.());
            },
        },
        createElement() {
            return { remove() {} };
        },
    };
    try {
        const node = new MockFormulaNode("x^2", "inline");
        const root = {
            matches: () => false,
            querySelectorAll: (sel) => (sel === selector ? [node] : []),
        };

        // Initial inline render.
        await render(root);
        assert.equal(node.dataset.texState, "rendered");
        assert.equal(node.dataset.texSource, "x^2");
        assert.equal(node.dataset.texRenderedDisplay, "inline");
        assert.doesNotMatch(node.innerHTML, /class="katex-display"/);
        assert.equal(node.renderWrites, 1);

        // Calling render again with no changes is a no-op.
        await render(root);
        assert.equal(node.renderWrites, 1);

        // Switching inline -> display mode re-renders the stored source in display mode.
        node.dataset.texDisplay = "display";
        await render(root);
        assert.equal(node.dataset.texState, "rendered");
        assert.equal(node.dataset.texSource, "x^2");
        assert.equal(node.dataset.texRenderedDisplay, "display");
        assert.match(node.innerHTML, /class="katex-display"/);
        assert.equal(node.renderWrites, 2);

        // Updating textContent on the reused node re-renders the new formula.
        node.textContent = String.raw`\frac{a}{b}`;
        await render(root);
        assert.equal(node.dataset.texState, "rendered");
        assert.equal(node.dataset.texSource, String.raw`\frac{a}{b}`);
        assert.match(node.innerHTML, /<mfrac>/);
        assert.equal(node.renderWrites, 3);

        // Invalid update falls back to source with error title; fixing it clears the title and re-renders.
        node.textContent = String.raw`\frac{a`;
        await render(root);
        assert.equal(node.dataset.texState, "source");
        assert.equal(node.textContent, String.raw`\frac{a`);
        assert.match(node.title, /could not be rendered/i);

        node.textContent = "y^3";
        await render(root);
        assert.equal(node.dataset.texState, "rendered");
        assert.equal(node.dataset.texSource, "y^3");
        assert.equal(node.title, "");
        assert.match(node.innerHTML, /<msup>/);

        // Updating dataset.texSource directly also triggers re-render.
        node.dataset.texSource = String.raw`\sqrt{z}`;
        await render(root);
        assert.equal(node.dataset.texSource, String.raw`\sqrt{z}`);
        assert.match(node.innerHTML, /<msqrt>/);
    } finally {
        globalThis.document = previousDocument;
    }
});
