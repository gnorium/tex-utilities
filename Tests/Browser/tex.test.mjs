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
        assert.equal(node.dataset.texRenderedSource, String.raw`\sqrt{z}`);
        assert.match(node.innerHTML, /<msqrt>/);
    } finally {
        globalThis.document = previousDocument;
    }
});

test("cloned rendered formulas re-render when data-tex-source changes and reuse when unchanged", async () => {
    class CloneableFormulaNode {
        constructor(text, display = "inline") {
            this.isConnected = true;
            this.isFormula = true;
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
        matches(sel) {
            return sel === selector && this.isFormula && this.dataset.texDisplay !== undefined;
        }
        querySelector(sel) {
            return sel === ".katex" && this._html.includes('class="katex') ? {} : null;
        }
        querySelectorAll() { return []; }
        removeAttribute(name) {
            if (name === "title") this.title = "";
        }
        cloneNode() {
            const copy = new CloneableFormulaNode("", this.dataset.texDisplay);
            copy.isConnected = this.isConnected;
            copy.isFormula = this.isFormula;
            copy.dataset = { ...this.dataset };
            copy.title = this.title;
            copy._html = this._html;
            copy._text = this._text;
            copy.renderWrites = 0;
            return copy;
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
        const original = new CloneableFormulaNode("x^2", "inline");
        await render(original);
        assert.equal(original.dataset.texSource, "x^2");
        assert.equal(original.dataset.texRenderedSource, "x^2");
        assert.match(original.innerHTML, />x</);

        // Untouched clone adopts rendered state without rewriting DOM.
        const untouchedClone = original.cloneNode();
        await render(untouchedClone);
        assert.equal(untouchedClone.renderWrites, 0);
        assert.equal(untouchedClone.dataset.texRenderedSource, "x^2");

        // Cloned node whose data-tex-source changed from x^2 to y^3 MUST re-render y^3.
        const updatedClone = original.cloneNode();
        updatedClone.dataset.texSource = "y^3";
        await render(updatedClone);
        assert.equal(updatedClone.renderWrites, 1);
        assert.equal(updatedClone.dataset.texSource, "y^3");
        assert.equal(updatedClone.dataset.texRenderedSource, "y^3");
        assert.match(updatedClone.innerHTML, /encoding="application\/x-tex">y\^3</);
        assert.doesNotMatch(updatedClone.innerHTML, /encoding="application\/x-tex">x\^2</);

        // DOM decoration inside a rendered node must never feed MathML+HTML textContent back as TeX.
        const decorated = new CloneableFormulaNode(String.raw`\frac{a}{b}`, "inline");
        await render(decorated);
        const beforeDecorateWrites = decorated.renderWrites;
        decorated._html = decorated._html + '<span class="ext-note">highlight</span>';
        decorated._text = decorated._html.replace(/<[^>]+>/g, "");
        await render(decorated);
        assert.equal(decorated.renderWrites, beforeDecorateWrites);
        assert.equal(decorated.dataset.texState, "rendered");
        assert.equal(decorated.dataset.texSource, String.raw`\frac{a}{b}`);

        // Explicit display change on a decorated node uses stored data-tex-source, not decorated textContent.
        decorated.dataset.texDisplay = "display";
        await render(decorated);
        assert.equal(decorated.renderWrites, beforeDecorateWrites + 1);
        assert.equal(decorated.dataset.texState, "rendered");
        assert.equal(decorated.dataset.texSource, String.raw`\frac{a}{b}`);
        assert.equal(decorated.dataset.texRenderedDisplay, "display");
        assert.match(decorated.innerHTML, /class="katex-display"/);
        assert.match(decorated.innerHTML, /<mfrac>/);

        // Element repurposed (no longer matching selector) while awaiting loadStyles is skipped.
        const repurposed = new CloneableFormulaNode("a+b", "inline");
        const pendingRepurposed = render(repurposed);
        repurposed.isFormula = false;
        delete repurposed.dataset.texDisplay;
        await pendingRepurposed;
        assert.equal(repurposed.renderWrites, 0);
        assert.equal(repurposed.innerHTML, "a+b");
        assert.equal(repurposed.dataset.texState, undefined);

        // Newer render generation supersedes an older in-flight render awaiting loadStyles.
        const racing = new CloneableFormulaNode("x^2", "inline");
        const firstRender = render(racing);
        racing.dataset.texSource = "z^5";
        const secondRender = render(racing);
        await Promise.all([firstRender, secondRender]);
        assert.equal(racing.renderWrites, 1);
        assert.equal(racing.dataset.texSource, "z^5");
        assert.equal(racing.dataset.texRenderedSource, "z^5");
        assert.match(racing.innerHTML, /encoding="application\/x-tex">z\^5</);
    } finally {
        globalThis.document = previousDocument;
    }
});
