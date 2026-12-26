import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import { readFileSync } from "node:fs";
import test from "node:test";
import { render, renderToString, selector } from "../../Browser/tex.js";
import katex from "../../Browser/vendor/katex-0.18.7/katex.mjs";

function mathmlOf(html) {
    const match = html.match(/<math\b[\s\S]*?<\/math>/);
    assert.ok(match, "expected rendered output to contain a <math> element");
    return match[0];
}

function katexHtmlOf(html) {
    const idx = html.indexOf('<span class="katex-html"');
    assert.notEqual(idx, -1, "expected rendered output to contain .katex-html");
    return html.slice(idx);
}

function rowsOf(mathml) {
    return mathml.match(/<mtr>[\s\S]*?<\/mtr>/g) || [];
}

function cellsOf(row) {
    return row.match(/<mtd\b[^>]*>[\s\S]*?<\/mtd>/g) || [];
}

function tableAttrOf(mathml, attr) {
    const match = mathml.match(new RegExp(`<mtable\\b[^>]*\\b${attr}="([^"]*)"`));
    return match ? match[1] : null;
}

function equalsColumnIndexOf(row) {
    const cells = cellsOf(row);
    const idx = cells.findIndex((cell) => /<mo\b[^>]*>=<\/mo>/.test(cell));
    assert.notEqual(idx, -1, `expected '=' cell in row: ${row}`);
    return idx + 1;
}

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

test("array equation tags emit explicit MathML tag content, auto-numbers, \\notag, and leqno placement", () => {
    const aligned = mathmlOf(renderToString(
        String.raw`\begin{align} a &= 1 \tag{7} \\ b &= 2 \tag*{*} \\ c &= 3 \\ d &= 4 \notag \end{align}`,
        true,
    ));
    const rows = rowsOf(aligned);
    assert.equal(rows.length, 4);
    for (const row of rows) {
        assert.equal(cellsOf(row).length, 5);
        assert.equal(equalsColumnIndexOf(row), 3);
    }
    assert.equal(tableAttrOf(aligned, "columnalign"), "center right left center right");
    assert.equal(tableAttrOf(aligned, "columnspacing"), "0em 0em 0em 0em");

    // Manual \tag{7} renders "(7)" in the trailing tag cell rather than .mml-eqn-num.
    assert.doesNotMatch(rows[0], /mml-eqn-num/);
    assert.match(rows[0], /^<mtr><mtd class\s*=\s*"mtr-glue"><\/mtd>[\s\S]*<mtd class\s*=\s*"mtr-glue"><\/mtd><mtd><mtext>\(7\)<\/mtext><\/mtd><\/mtr>$/);

    // Manual \tag*{*} renders literal "*" without parentheses or .mml-eqn-num.
    assert.doesNotMatch(rows[1], /mml-eqn-num/);
    assert.match(rows[1], /^<mtr><mtd class\s*=\s*"mtr-glue"><\/mtd>[\s\S]*<mtd class\s*=\s*"mtr-glue"><\/mtd><mtd><mtext>\*<\/mtext><\/mtd><\/mtr>$/);

    // Unmodified align row keeps automatic .mml-eqn-num numbering.
    assert.match(rows[2], /^<mtr><mtd class\s*=\s*"mtr-glue"><\/mtd>[\s\S]*<mtd class\s*=\s*"mtr-glue"><\/mtd><mtd class\s*=\s*"mml-eqn-num"><\/mtd><\/mtr>$/);

    // \notag suppresses equation numbering while preserving .mtr-glue alignment cells and an empty tag slot.
    assert.doesNotMatch(rows[3], /mml-eqn-num/);
    assert.match(rows[3], /^<mtr><mtd class\s*=\s*"mtr-glue"><\/mtd>[\s\S]*<mtd class\s*=\s*"mtr-glue"><\/mtd><mtd><\/mtd><\/mtr>$/);

    const starred = mathmlOf(renderToString(
        String.raw`\begin{align*} x &= 1 \tag{7} \\ y &= 2 \end{align*}`,
        true,
    ));
    const starredRows = rowsOf(starred);
    assert.equal(starredRows.length, 2);
    for (const row of starredRows) {
        assert.equal(cellsOf(row).length, 5);
        assert.equal(equalsColumnIndexOf(row), 3);
    }
    assert.equal(tableAttrOf(starred, "columnalign"), "center right left center right");
    assert.equal(tableAttrOf(starred, "columnspacing"), "0em 0em 0em 0em");
    assert.doesNotMatch(starredRows[0], /mml-eqn-num/);
    assert.match(starredRows[0], /<mtd class\s*=\s*"mtr-glue"><\/mtd><mtd><mtext>\(7\)<\/mtext><\/mtd><\/mtr>$/);
    assert.doesNotMatch(starredRows[1], /mml-eqn-num/);
    assert.match(starredRows[1], /^<mtr><mtd class\s*=\s*"mtr-glue"><\/mtd>[\s\S]*<mtd class\s*=\s*"mtr-glue"><\/mtd><mtd><\/mtd><\/mtr>$/);

    const equationTagged = mathmlOf(renderToString(
        String.raw`\begin{equation} E = mc^2 \tag{7} \end{equation}`,
        true,
    ));
    const eqRows = rowsOf(equationTagged);
    assert.equal(eqRows.length, 1);
    assert.equal(cellsOf(eqRows[0]).length, 4);
    assert.equal(tableAttrOf(equationTagged, "columnalign"), "center center center right");
    assert.equal(tableAttrOf(equationTagged, "columnspacing"), "0em 0em 0em");
    assert.doesNotMatch(equationTagged, /mml-eqn-num/);
    assert.match(equationTagged, /<mtd><mtext>\(7\)<\/mtext><\/mtd><\/mtr>/);

    const leftNumbered = mathmlOf(katex.renderToString(
        String.raw`\begin{align} a &= 1 \tag{7} \\ b &= 2 \tag*{*} \\ c &= 3 \\ d &= 4 \notag \end{align}`,
        { displayMode: true, leqno: true, output: "htmlAndMathml", throwOnError: true, strict: "error" },
    ));
    const leftRows = rowsOf(leftNumbered);
    assert.equal(leftRows.length, 4);
    for (const row of leftRows) {
        assert.equal(cellsOf(row).length, 5);
        assert.equal(equalsColumnIndexOf(row), 4);
    }
    assert.equal(tableAttrOf(leftNumbered, "columnalign"), "left center right left center");
    assert.equal(tableAttrOf(leftNumbered, "columnspacing"), "0em 0em 0em 0em");
    assert.doesNotMatch(leftRows[0], /mml-eqn-num/);
    assert.match(leftRows[0], /^<mtr><mtd><mtext>\(7\)<\/mtext><\/mtd><mtd class\s*=\s*"mtr-glue"><\/mtd>[\s\S]*<mtd class\s*=\s*"mtr-glue"><\/mtd><\/mtr>$/);
    assert.doesNotMatch(leftRows[1], /mml-eqn-num/);
    assert.match(leftRows[1], /^<mtr><mtd><mtext>\*<\/mtext><\/mtd><mtd class\s*=\s*"mtr-glue"><\/mtd>[\s\S]*<mtd class\s*=\s*"mtr-glue"><\/mtd><\/mtr>$/);
    assert.match(leftRows[2], /^<mtr><mtd class\s*=\s*"mml-eqn-num"><\/mtd><mtd class\s*=\s*"mtr-glue"><\/mtd>[\s\S]*<mtd class\s*=\s*"mtr-glue"><\/mtd><\/mtr>$/);
    assert.doesNotMatch(leftRows[3], /mml-eqn-num/);
    assert.match(leftRows[3], /^<mtr><mtd><\/mtd><mtd class\s*=\s*"mtr-glue"><\/mtd>[\s\S]*<mtd class\s*=\s*"mtr-glue"><\/mtd><\/mtr>$/);
});

test("mixed numbered and unnumbered equations preserve consistent MathML columns and table descriptors", () => {
    const mixedAlign = mathmlOf(renderToString(
        String.raw`\begin{align} a &= 1 \\ b &= 2 \notag \\ c &= 3 \end{align}`,
        true,
    ));
    const mixedRows = rowsOf(mixedAlign);
    assert.equal(mixedRows.length, 3);
    for (const row of mixedRows) {
        assert.equal(cellsOf(row).length, 5);
        assert.equal(equalsColumnIndexOf(row), 3);
    }
    assert.equal(tableAttrOf(mixedAlign, "columnalign").split(/\s+/).length, 5);
    assert.equal(tableAttrOf(mixedAlign, "columnalign"), "center right left center right");
    assert.equal(tableAttrOf(mixedAlign, "columnspacing"), "0em 0em 0em 0em");
    assert.doesNotMatch(mixedRows[1], /mml-eqn-num/);
    assert.match(mixedRows[1], /<mtd class\s*=\s*"mtr-glue"><\/mtd><mtd><\/mtd><\/mtr>$/);

    const mixedAlignLeqno = mathmlOf(katex.renderToString(
        String.raw`\begin{align} a &= 1 \\ b &= 2 \notag \\ c &= 3 \end{align}`,
        { displayMode: true, leqno: true, output: "htmlAndMathml", throwOnError: true, strict: "error" },
    ));
    const mixedLeqnoRows = rowsOf(mixedAlignLeqno);
    assert.equal(mixedLeqnoRows.length, 3);
    for (const row of mixedLeqnoRows) {
        assert.equal(cellsOf(row).length, 5);
        assert.equal(equalsColumnIndexOf(row), 4);
    }
    assert.equal(tableAttrOf(mixedAlignLeqno, "columnalign").split(/\s+/).length, 5);
    assert.equal(tableAttrOf(mixedAlignLeqno, "columnalign"), "left center right left center");
    assert.equal(tableAttrOf(mixedAlignLeqno, "columnspacing"), "0em 0em 0em 0em");
    assert.doesNotMatch(mixedLeqnoRows[1], /mml-eqn-num/);
    assert.match(mixedLeqnoRows[1], /^<mtr><mtd><\/mtd><mtd class\s*=\s*"mtr-glue"><\/mtd>/);

    // Multi-column align with an uneven shorter \notag row preserves glue/tag columns and 1em pair spacing.
    const multiCol = mathmlOf(renderToString(
        String.raw`\begin{align} a &= 1 & x &= 2 \\ b &= 3 \notag \\ c &= 4 & y &= 5 \end{align}`,
        true,
    ));
    const multiRows = rowsOf(multiCol);
    assert.equal(multiRows.length, 3);
    for (const row of multiRows) {
        assert.equal(cellsOf(row).length, 7);
        assert.equal(equalsColumnIndexOf(row), 3);
    }
    assert.equal(tableAttrOf(multiCol, "columnalign"), "center right left right left center right");
    assert.equal(tableAttrOf(multiCol, "columnspacing"), "0em 0em 1em 0em 0em 0em");
    assert.doesNotMatch(multiRows[1], /mml-eqn-num/);
    assert.match(multiRows[1], /<mtd><\/mtd><mtd><\/mtd><mtd class\s*=\s*"mtr-glue"><\/mtd><mtd><\/mtd><\/mtr>$/);

    const multiColLeqno = mathmlOf(katex.renderToString(
        String.raw`\begin{align} a &= 1 & x &= 2 \\ b &= 3 \notag \\ c &= 4 & y &= 5 \end{align}`,
        { displayMode: true, leqno: true, output: "htmlAndMathml", throwOnError: true, strict: "error" },
    ));
    const multiLeqnoRows = rowsOf(multiColLeqno);
    assert.equal(multiLeqnoRows.length, 3);
    for (const row of multiLeqnoRows) {
        assert.equal(cellsOf(row).length, 7);
        assert.equal(equalsColumnIndexOf(row), 4);
    }
    assert.equal(tableAttrOf(multiColLeqno, "columnalign"), "left center right left right left center");
    assert.equal(tableAttrOf(multiColLeqno, "columnspacing"), "0em 0em 0em 1em 0em 0em");

    // gather with mixed \notag emits 4 consistent columns in both right and leqno modes.
    const mixedGather = mathmlOf(renderToString(
        String.raw`\begin{gather} a = 1 \\ b = 2 \notag \\ c = 3 \end{gather}`,
        true,
    ));
    const gatherRows = rowsOf(mixedGather);
    assert.equal(gatherRows.length, 3);
    for (const row of gatherRows) {
        assert.equal(cellsOf(row).length, 4);
    }
    assert.equal(tableAttrOf(mixedGather, "columnalign"), "center center center right");
    assert.equal(tableAttrOf(mixedGather, "columnspacing"), "0em 0em 0em");
    assert.doesNotMatch(gatherRows[1], /mml-eqn-num/);
    assert.match(gatherRows[1], /<mtd class\s*=\s*"mtr-glue"><\/mtd><mtd><\/mtd><\/mtr>$/);

    const mixedGatherLeqno = mathmlOf(katex.renderToString(
        String.raw`\begin{gather} a = 1 \\ b = 2 \notag \\ c = 3 \end{gather}`,
        { displayMode: true, leqno: true, output: "htmlAndMathml", throwOnError: true, strict: "error" },
    ));
    const gatherLeqnoRows = rowsOf(mixedGatherLeqno);
    assert.equal(gatherLeqnoRows.length, 3);
    for (const row of gatherLeqnoRows) {
        assert.equal(cellsOf(row).length, 4);
    }
    assert.equal(tableAttrOf(mixedGatherLeqno, "columnalign"), "left center center center");
    assert.equal(tableAttrOf(mixedGatherLeqno, "columnspacing"), "0em 0em 0em");
    assert.doesNotMatch(gatherLeqnoRows[1], /mml-eqn-num/);
    assert.match(gatherLeqnoRows[1], /^<mtr><mtd><\/mtd><mtd class\s*=\s*"mtr-glue"><\/mtd>/);

    // Pure untagged align* emits no glue or tag columns.
    const pureUntagged = mathmlOf(renderToString(
        String.raw`\begin{align*} a &= 1 \\ b &= 2 \end{align*}`,
        true,
    ));
    const untaggedRows = rowsOf(pureUntagged);
    assert.equal(untaggedRows.length, 2);
    for (const row of untaggedRows) {
        assert.equal(cellsOf(row).length, 2);
        assert.equal(equalsColumnIndexOf(row), 2);
    }
    assert.doesNotMatch(pureUntagged, /mtr-glue|mml-eqn-num/);
    assert.equal(tableAttrOf(pureUntagged, "columnalign"), "right left");
    assert.equal(tableAttrOf(pureUntagged, "columnspacing"), "0em");

    // All-\notag align (including a trailing \\ whose empty row is dropped) emits no glue or tag columns.
    for (const source of [
        String.raw`\begin{align} a &= 1 \notag \\ b &= 2 \notag \end{align}`,
        String.raw`\begin{align} a &= 1 \notag \\ \end{align}`,
    ]) {
        const allNotag = mathmlOf(renderToString(source, true));
        const allNotagRows = rowsOf(allNotag);
        assert.ok(allNotagRows.length >= 1);
        for (const row of allNotagRows) {
            assert.equal(cellsOf(row).length, 2);
            assert.equal(equalsColumnIndexOf(row), 2);
        }
        assert.doesNotMatch(allNotag, /mtr-glue|mml-eqn-num/);
        assert.equal(tableAttrOf(allNotag, "columnalign"), "right left");
        assert.equal(tableAttrOf(allNotag, "columnspacing"), "0em");
    }
});

test("array outer border edges map to matching MathML <menclose> notations", () => {
    const leftEdge = mathmlOf(renderToString(
        String.raw`\begin{array}{|c} a \\ b \end{array}`,
        true,
    ));
    assert.match(leftEdge, /<menclose notation="left"><mtable\b/);

    const rightEdge = mathmlOf(renderToString(
        String.raw`\begin{array}{c|} a \\ b \end{array}`,
        true,
    ));
    assert.match(rightEdge, /<menclose notation="right"><mtable\b/);

    const topEdge = mathmlOf(renderToString(
        String.raw`\begin{array}{c} \hline a \\ b \end{array}`,
        true,
    ));
    assert.match(topEdge, /<menclose notation="top"><mtable\b/);

    const bottomEdge = mathmlOf(renderToString(
        String.raw`\begin{array}{c} a \\ b \\ \hline \end{array}`,
        true,
    ));
    assert.match(bottomEdge, /<menclose notation="bottom"><mtable\b/);

    const topLeftEdges = mathmlOf(renderToString(
        String.raw`\begin{array}{|c} \hline a \\ b \end{array}`,
        true,
    ));
    assert.match(topLeftEdges, /<menclose notation="left top"><mtable\b/);

    const allEdges = mathmlOf(renderToString(
        String.raw`\begin{array}{|c|c|} \hline a & b \\ \hline c & d \\ \hline \end{array}`,
        true,
    ));
    assert.match(allEdges, /<menclose notation="left right top bottom"><mtable\b/);
    assert.match(allEdges, /columnlines="solid"/);
    assert.match(allEdges, /rowlines="solid"/);

    const interiorOnly = mathmlOf(renderToString(
        String.raw`\begin{array}{c|c} a & b \\ \hline c & d \end{array}`,
        true,
    ));
    assert.doesNotMatch(interiorOnly, /<menclose\b/);
    assert.match(interiorOnly, /columnlines="solid"/);
    assert.match(interiorOnly, /rowlines="solid"/);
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

        // Overlapping in-flight renders awaiting loadStyles apply the latest source once.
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

class ScopedFormulaNode {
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
}

function createContainer(initialNodes = []) {
    const members = new Set(initialNodes);
    return {
        members,
        matches: () => false,
        querySelectorAll(sel) {
            return sel === selector ? [...members] : [];
        },
        contains(target) {
            return members.has(target);
        },
    };
}

async function withDeferredStyles(caseName, fn) {
    const { render: freshRender } = await import(`../../Browser/tex.js?case=${caseName}`);
    const previousDocument = globalThis.document;
    const links = [];
    const documentNodes = new Set();
    globalThis.document = {
        head: {
            append(link) {
                links.push(link);
            },
        },
        createElement() {
            return { remove() {} };
        },
        querySelectorAll(sel) {
            return sel === selector ? [...documentNodes] : [];
        },
    };
    const resolveStyles = () => {
        assert.equal(links.length, 1, "expected exactly one pending stylesheet link");
        links[0].onload?.();
    };
    try {
        await fn({ render: freshRender, documentNodes, resolveStyles });
    } finally {
        globalThis.document = previousDocument;
    }
}

test("overlapping render(document) and render(container) still renders when node moves out of container", async () => {
    await withDeferredStyles("overlap-doc-container", async ({ render: freshRender, documentNodes, resolveStyles }) => {
        const node = new ScopedFormulaNode("x^2", "inline");
        documentNodes.add(node);
        const container = createContainer([node]);

        const p1 = freshRender(globalThis.document);
        const p2 = freshRender(container);

        // Move node out of container while keeping it connected in document.
        container.members.delete(node);
        assert.equal(container.contains(node), false);
        assert.equal(node.isConnected, true);

        resolveStyles();
        await Promise.all([p1, p2]);

        assert.equal(node.renderWrites, 1);
        assert.equal(node.dataset.texState, "rendered");
        assert.equal(node.dataset.texSource, "x^2");
        assert.equal(node.dataset.texRenderedSource, "x^2");
        assert.match(node.innerHTML, /class="katex/);
        assert.match(node.innerHTML, /encoding="application\/x-tex">x\^2</);
    });
});

test("overlapping render(container) then render(document) still renders when node moves out of container", async () => {
    await withDeferredStyles("overlap-container-doc", async ({ render: freshRender, documentNodes, resolveStyles }) => {
        const node = new ScopedFormulaNode(String.raw`\frac{a}{b}`, "display");
        documentNodes.add(node);
        const container = createContainer([node]);

        const p1 = freshRender(container);
        const p2 = freshRender(globalThis.document);

        // Move node out of container while keeping it connected in document.
        container.members.delete(node);
        assert.equal(container.contains(node), false);
        assert.equal(node.isConnected, true);

        resolveStyles();
        await Promise.all([p1, p2]);

        assert.equal(node.renderWrites, 1);
        assert.equal(node.dataset.texState, "rendered");
        assert.equal(node.dataset.texSource, String.raw`\frac{a}{b}`);
        assert.equal(node.dataset.texRenderedSource, String.raw`\frac{a}{b}`);
        assert.equal(node.dataset.texRenderedDisplay, "display");
        assert.match(node.innerHTML, /class="katex-display"/);
        assert.match(node.innerHTML, /<mfrac>/);
    });
});

test("overlapping sibling container renders render moved nodes once in their destination container", async () => {
    await withDeferredStyles("overlap-container-move", async ({ render: freshRender, documentNodes, resolveStyles }) => {
        const nodeToB = new ScopedFormulaNode("y^3", "inline");
        const nodeBackToA = new ScopedFormulaNode("z^4", "inline");
        documentNodes.add(nodeToB);
        documentNodes.add(nodeBackToA);

        const containerA = createContainer([nodeToB, nodeBackToA]);
        const containerB = createContainer([]);

        let checkedAForNodeToB = false;
        let writesWhenBCheckedNodeToB = -1;
        const origContainsA = containerA.contains;
        containerA.contains = (target) => {
            if (target === nodeToB) checkedAForNodeToB = true;
            return origContainsA(target);
        };
        const origContainsB = containerB.contains;
        containerB.contains = (target) => {
            if (target === nodeToB) writesWhenBCheckedNodeToB = nodeToB.renderWrites;
            return origContainsB(target);
        };

        const pA = freshRender(containerA);

        // Move both nodes from containerA into containerB before containerB's render starts.
        containerA.members.delete(nodeToB);
        containerB.members.add(nodeToB);
        containerA.members.delete(nodeBackToA);
        containerB.members.add(nodeBackToA);

        const pB = freshRender(containerB);

        // Move nodeBackToA back to containerA before styles resolve.
        containerB.members.delete(nodeBackToA);
        containerA.members.add(nodeBackToA);

        resolveStyles();
        await Promise.all([pA, pB]);

        assert.equal(checkedAForNodeToB, true);
        assert.equal(writesWhenBCheckedNodeToB, 0);
        assert.equal(nodeToB.renderWrites, 1);
        assert.equal(nodeToB.dataset.texState, "rendered");
        assert.equal(nodeToB.dataset.texSource, "y^3");
        assert.equal(nodeToB.dataset.texRenderedSource, "y^3");
        assert.match(nodeToB.innerHTML, /class="katex/);
        assert.match(nodeToB.innerHTML, /<msup>/);

        assert.equal(nodeBackToA.renderWrites, 1);
        assert.equal(nodeBackToA.dataset.texState, "rendered");
        assert.equal(nodeBackToA.dataset.texSource, "z^4");
        assert.equal(nodeBackToA.dataset.texRenderedSource, "z^4");
        assert.match(nodeBackToA.innerHTML, /class="katex/);
        assert.match(nodeBackToA.innerHTML, /<msup>/);
    });
});

test("maxSize clamps positive and negative lengths symmetrically and rejects nonfinite lengths", async () => {
    const positive = renderToString(String.raw`\hspace{25em}`);
    assert.match(katexHtmlOf(positive), /margin-right:20em/);
    assert.doesNotMatch(katexHtmlOf(positive), /25em/);
    assert.match(mathmlOf(positive), /<mspace width="20em"\/>/);
    assert.doesNotMatch(mathmlOf(positive), /width="25em"/);

    const negative = renderToString(String.raw`\hspace{-25em}`);
    assert.match(katexHtmlOf(negative), /margin-right:-20em/);
    assert.doesNotMatch(katexHtmlOf(negative), /25em/);
    assert.match(mathmlOf(negative), /<mspace width="-20em"\/>/);
    assert.doesNotMatch(mathmlOf(negative), /width="-25em"/);

    const positiveRaise = renderToString(String.raw`\raisebox{25em}{x}`);
    assert.doesNotMatch(katexHtmlOf(positiveRaise), /25em/);
    assert.match(mathmlOf(positiveRaise), /voffset="20em"/);
    assert.doesNotMatch(mathmlOf(positiveRaise), /voffset="25em"/);

    const negativeRaise = renderToString(String.raw`\raisebox{-25em}{x}`);
    assert.doesNotMatch(katexHtmlOf(negativeRaise), /25em/);
    assert.match(mathmlOf(negativeRaise), /voffset="-20em"/);
    assert.doesNotMatch(mathmlOf(negativeRaise), /voffset="-25em"/);

    const zeroClamped = katex.renderToString(String.raw`\hspace{-25em}`, {
        maxSize: 0,
        output: "htmlAndMathml",
        throwOnError: true,
        strict: "error",
    });
    assert.match(zeroClamped, /margin-right:0em/);
    assert.match(mathmlOf(zeroClamped), /<mspace width="0em"\/>/);

    for (const badSize of [
        String.raw`\kern1e309em`,
        String.raw`\hspace{1e309em}`,
        String.raw`\rule{1e309em}{1em}`,
        String.raw`\kern` + "9".repeat(310) + "em",
        String.raw`\kern-` + "9".repeat(310) + "em",
        String.raw`\kern` + "9".repeat(308) + "cm",
    ]) {
        assert.throws(() => renderToString(badSize), /Invalid size/);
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
        const node = new ScopedFormulaNode(String.raw`\kern1e309em`, "inline");
        await render(node);
        assert.equal(node.dataset.texState, "source");
        assert.equal(node.textContent, String.raw`\kern1e309em`);
        assert.match(node.title, /could not be rendered/i);
    } finally {
        globalThis.document = previousDocument;
    }
});

test("standalone \\tag and \\tag* honor leqno placement in MathML", () => {
    const leftTagged = mathmlOf(katex.renderToString(
        String.raw`x\tag{7}`,
        { displayMode: true, leqno: true, output: "htmlAndMathml", throwOnError: true, strict: "error" },
    ));
    const leftRows = rowsOf(leftTagged);
    assert.equal(leftRows.length, 1);
    const leftCells = cellsOf(leftRows[0]);
    assert.equal(leftCells.length, 4);
    assert.equal(leftCells[0], "<mtd><mtext>(7)</mtext></mtd>");
    assert.equal(leftCells[1], '<mtd width="50%"></mtd>');
    assert.match(leftCells[2], /<mi>x<\/mi>/);
    assert.equal(leftCells[3], '<mtd width="50%"></mtd>');

    const leftStarred = mathmlOf(katex.renderToString(
        String.raw`x\tag*{*}`,
        { displayMode: true, leqno: true, output: "htmlAndMathml", throwOnError: true, strict: "error" },
    ));
    const leftStarredCells = cellsOf(rowsOf(leftStarred)[0]);
    assert.equal(leftStarredCells.length, 4);
    assert.equal(leftStarredCells[0], "<mtd><mtext>*</mtext></mtd>");

    const rightTagged = mathmlOf(katex.renderToString(
        String.raw`x\tag{7}`,
        { displayMode: true, leqno: false, output: "htmlAndMathml", throwOnError: true, strict: "error" },
    ));
    const rightRows = rowsOf(rightTagged);
    assert.equal(rightRows.length, 1);
    const rightCells = cellsOf(rightRows[0]);
    assert.equal(rightCells.length, 4);
    assert.equal(rightCells[0], '<mtd width="50%"></mtd>');
    assert.match(rightCells[1], /<mi>x<\/mi>/);
    assert.equal(rightCells[2], '<mtd width="50%"></mtd>');
    assert.equal(rightCells[3], "<mtd><mtext>(7)</mtext></mtd>");
});

test("alignat pair counts and array dimensions reject oversized allocations with ParseError", () => {
    assert.throws(
        () => renderToString(String.raw`\begin{alignat}{999999999} a&=b \end{alignat}`, true),
        /Too many alignment column pairs/,
    );
    assert.throws(
        () => renderToString(String.raw`\begin{alignat*}{513} a&=b \end{alignat*}`, true),
        /Too many alignment column pairs/,
    );
    assert.throws(
        () => renderToString(String.raw`\begin{alignat}{99999999999999999999999} a&=b \end{alignat}`, true),
        /positive integer/,
    );
    assert.throws(
        () => renderToString(String.raw`\begin{alignat}{0} a&=b \end{alignat}`, true),
        /positive integer/,
    );

    const manyRows = Array.from({ length: 101 }, () => "a&=b").join(String.raw` \\ `);
    assert.throws(
        () => renderToString(String.raw`\begin{alignat}{500} ${manyRows} \end{alignat}`, true),
        /maximum cell count/,
    );

    assert.throws(
        () => renderToString(String.raw`\begin{array}{${"c".repeat(1025)}} a \end{array}`, true),
        /Too many columns in array/,
    );

    const validAlignat = mathmlOf(renderToString(
        String.raw`\begin{alignat}{2} a &= 1 & b &= 2 \end{alignat}`,
        true,
    ));
    assert.equal(rowsOf(validAlignat).length, 1);
});

test("\\arraystretch requires a complete finite positive numeric token and valid row dimensions", () => {
    for (const invalid of [
        String.raw`\def\arraystretch{1e309}\begin{array}{c}a\\b\end{array}`,
        String.raw`\def\arraystretch{1}\renewcommand{\arraystretch}{1e309}\begin{array}{c}a\\b\end{array}`,
        String.raw`\def\arraystretch{1e308}\begin{array}{c}a\\b\end{array}`,
        String.raw`\def\arraystretch{2abc}\begin{array}{c}a\\b\end{array}`,
        String.raw`\def\arraystretch{1}\renewcommand{\arraystretch}{2abc}\begin{array}{c}a\\b\end{array}`,
        String.raw`\def\arraystretch{0}\begin{array}{c}a\\b\end{array}`,
        String.raw`\def\arraystretch{-1}\begin{array}{c}a\\b\end{array}`,
        String.raw`\def\arraystretch{NaN}\begin{array}{c}a\\b\end{array}`,
        String.raw`\def\arraystretch{Infinity}\begin{array}{c}a\\b\end{array}`,
        String.raw`\def\arraystretch{}\begin{array}{c}a\\b\end{array}`,
    ]) {
        assert.throws(() => renderToString(invalid, true), /Invalid \\arraystretch/);
    }

    assert.throws(
        () => renderToString(String.raw`\def\arraystretch{5e-324}\begin{array}{c}a\\b\end{array}`, true),
        /Invalid array row dimensions/,
    );

    const valid = renderToString(String.raw`\def\arraystretch{1.5}\begin{array}{c}a\\b\end{array}`, true);
    assert.doesNotMatch(valid, /Infinityem|NaNem/);
    assert.equal(tableAttrOf(mathmlOf(valid), "rowspacing"), "0.66em");
});

test("array MathML rowspacing reflects per-boundary converted row gaps", () => {
    const firstGapOnly = mathmlOf(renderToString(
        String.raw`\begin{array}{c}a\\[1em]b\\c\end{array}`,
        true,
    ));
    assert.equal(tableAttrOf(firstGapOnly, "rowspacing"), "1.16em 0.16em");

    const secondGapOnly = mathmlOf(renderToString(
        String.raw`\begin{array}{c}a\\b\\[1em]c\end{array}`,
        true,
    ));
    assert.equal(tableAttrOf(secondGapOnly, "rowspacing"), "0.16em 1.16em");

    const twoRowsGap = mathmlOf(renderToString(
        String.raw`\begin{array}{c}a\\[1em]b\end{array}`,
        true,
    ));
    assert.equal(tableAttrOf(twoRowsGap, "rowspacing"), "1.16em");

    const uniformNoGap = mathmlOf(renderToString(
        String.raw`\begin{array}{c}a\\b\\c\end{array}`,
        true,
    ));
    assert.equal(tableAttrOf(uniformNoGap, "rowspacing"), "0.16em");

    const alignedWithGap = mathmlOf(renderToString(
        String.raw`\begin{align} a &= 1 \\[1em] b &= 2 \\ c &= 3 \end{align}`,
        true,
    ));
    assert.equal(tableAttrOf(alignedWithGap, "rowspacing"), "1.25em 0.25em");

    const ptUnitsGap = mathmlOf(renderToString(
        String.raw`\begin{array}{c}a\\[10pt]b\\c\end{array}`,
        true,
    ));
    assert.equal(tableAttrOf(ptUnitsGap, "rowspacing"), "1.16em 0.16em");

    const clampedGap = mathmlOf(renderToString(
        String.raw`\begin{array}{c}a\\[25em]b\\c\end{array}`,
        true,
    ));
    assert.equal(tableAttrOf(clampedGap, "rowspacing"), "20.16em 0.16em");

    const negativeGap = mathmlOf(renderToString(
        String.raw`\begin{array}{c}a\\[-0.1em]b\\c\end{array}`,
        true,
    ));
    assert.equal(tableAttrOf(negativeGap, "rowspacing"), "0.06em 0.16em");

    const trailingPoppedRow = mathmlOf(renderToString(
        String.raw`\begin{array}{c}a\\b\\[1em]\end{array}`,
        true,
    ));
    assert.equal(tableAttrOf(trailingPoppedRow, "rowspacing"), "0.16em");
});

test("terminating empty rows do not inflate array budgets while padded tag/glue columns are bounded", () => {
    const fiftyShortRows = Array.from({ length: 50 }, () => "a&=b").join(String.raw` \\ `);
    const withoutTrailing = mathmlOf(renderToString(
        String.raw`\begin{alignat*}{500} ${fiftyShortRows} \end{alignat*}`,
        true,
    ));
    const withTrailing = mathmlOf(renderToString(
        String.raw`\begin{alignat*}{500} ${fiftyShortRows} \\ \end{alignat*}`,
        true,
    ));
    assert.equal(rowsOf(withoutTrailing).length, 50);
    assert.equal(rowsOf(withTrailing).length, 50);

    assert.throws(
        () => renderToString(String.raw`\begin{alignat*}{500} ${fiftyShortRows} \\ a \end{alignat*}`, true),
        /maximum cell count/,
    );
    assert.throws(
        () => renderToString(String.raw`\begin{alignat*}{500} ${fiftyShortRows} \\ \\ \end{alignat*}`, true),
        /maximum cell count/,
    );

    for (const output of ["htmlAndMathml", "html", "mathml"]) {
        assert.throws(
            () => katex.renderToString(
                String.raw`\begin{alignat}{500} ${fiftyShortRows} \end{alignat}`,
                { displayMode: true, output, throwOnError: true, strict: "error" },
            ),
            /maximum cell count/,
        );
        assert.throws(
            () => katex.renderToString(
                String.raw`\begin{alignat}{512} a&=b \end{alignat}`,
                { displayMode: true, output, throwOnError: true, strict: "error" },
            ),
            /Too many columns in array/,
        );
    }

    const fortyNineRows = Array.from({ length: 49 }, () => "a&=b").join(String.raw` \\ `);
    const fortyNineNumbered = mathmlOf(renderToString(
        String.raw`\begin{alignat}{500} ${fortyNineRows} \\ \end{alignat}`,
        true,
    ));
    assert.equal(rowsOf(fortyNineNumbered).length, 49);

    assert.equal(
        rowsOf(mathmlOf(renderToString(String.raw`\begin{alignat*}{512} a&=b \end{alignat*}`, true))).length,
        1,
    );
    assert.equal(
        rowsOf(mathmlOf(renderToString(String.raw`\begin{alignat}{512} a&=b \notag \end{alignat}`, true))).length,
        1,
    );
});

test("array separator descriptors neither inflate alignment columns nor emit spurious internal columnlines", () => {
    for (const badArray of [
        String.raw`\begin{array}{c}a&b\end{array}`,
        String.raw`\begin{array}{|c|}a&b\end{array}`,
        String.raw`\begin{array}{||c||}a&b\end{array}`,
        String.raw`\begin{array}{c|c}a&b&c\end{array}`,
        String.raw`\begin{array}{|}a&b\end{array}`,
    ]) {
        assert.throws(() => renderToString(badArray, true), /Too few columns/);
    }

    const trailingDouble = mathmlOf(renderToString(
        String.raw`\begin{array}{cc||}x&y\end{array}`,
        true,
    ));
    assert.match(trailingDouble, /<menclose notation="right"><mtable\b/);
    assert.equal(tableAttrOf(trailingDouble, "columnalign"), "center center");
    assert.equal(tableAttrOf(trailingDouble, "columnlines"), null);

    const singleColTrailing = mathmlOf(renderToString(
        String.raw`\begin{array}{c|}x\end{array}`,
        true,
    ));
    assert.match(singleColTrailing, /<menclose notation="right"><mtable\b/);
    assert.equal(tableAttrOf(singleColTrailing, "columnalign"), "center");
    assert.equal(tableAttrOf(singleColTrailing, "columnlines"), null);

    const singleColDoubleTrailing = mathmlOf(renderToString(
        String.raw`\begin{array}{c||}x\end{array}`,
        true,
    ));
    assert.match(singleColDoubleTrailing, /<menclose notation="right"><mtable\b/);
    assert.equal(tableAttrOf(singleColDoubleTrailing, "columnalign"), "center");
    assert.equal(tableAttrOf(singleColDoubleTrailing, "columnlines"), null);

    const multiRunBorders = mathmlOf(renderToString(
        String.raw`\begin{array}{||c|c::c||}x&y&z\end{array}`,
        true,
    ));
    assert.match(multiRunBorders, /<menclose notation="left right"><mtable\b/);
    assert.equal(tableAttrOf(multiRunBorders, "columnalign"), "center center center");
    assert.equal(tableAttrOf(multiRunBorders, "columnlines"), "solid dashed");
});

test("commutative diagrams ({CD}) omit phantom empty trailing MathML rows", () => {
    const singleRowCd = mathmlOf(renderToString(
        String.raw`\begin{CD}A @>>> B\end{CD}`,
        true,
    ));
    const singleRows = rowsOf(singleRowCd);
    assert.equal(singleRows.length, 1);
    assert.equal(cellsOf(singleRows[0]).length, 3);
    assert.doesNotMatch(singleRowCd, /<mtr><\/mtr>/);

    const trailingNewlineCd = mathmlOf(renderToString(
        String.raw`\begin{CD}A @>>> B \\ \end{CD}`,
        true,
    ));
    assert.equal(rowsOf(trailingNewlineCd).length, 1);
    assert.doesNotMatch(trailingNewlineCd, /<mtr><\/mtr>/);

    const squareCd = mathmlOf(renderToString(
        String.raw`\begin{CD}A @>>> B \\ @VVV @VVV \\ C @>>> D\end{CD}`,
        true,
    ));
    const squareRows = rowsOf(squareCd);
    assert.equal(squareRows.length, 3);
    assert.doesNotMatch(squareCd, /<mtr><\/mtr>/);
});

test("MathML rowspacing absorbs positive row gaps covered by cell depth and validates struts across all output modes", () => {
    const deepNoGap = renderToString(
        String.raw`\begin{array}{c}\rule[-2em]{1em}{3em}\\b\end{array}`,
        true,
    );
    const deepAbsorbedGap = renderToString(
        String.raw`\begin{array}{c}\rule[-2em]{1em}{3em}\\[1em]b\end{array}`,
        true,
    );
    const deepExceedingGap = renderToString(
        String.raw`\begin{array}{c}\rule[-2em]{1em}{3em}\\[2em]b\end{array}`,
        true,
    );
    assert.equal(katexHtmlOf(deepAbsorbedGap), katexHtmlOf(deepNoGap));
    assert.equal(tableAttrOf(mathmlOf(deepNoGap), "rowspacing"), "0.16em");
    assert.equal(tableAttrOf(mathmlOf(deepAbsorbedGap), "rowspacing"), "0.16em");
    assert.equal(tableAttrOf(mathmlOf(deepExceedingGap), "rowspacing"), "0.52em");

    const deepAbsorbedMathmlOnly = mathmlOf(katex.renderToString(
        String.raw`\begin{array}{c}\rule[-2em]{1em}{3em}\\[1em]b\end{array}`,
        { displayMode: true, output: "mathml", throwOnError: true, strict: "error" },
    ));
    assert.equal(tableAttrOf(deepAbsorbedMathmlOnly, "rowspacing"), "0.16em");

    const deepThreeRows = mathmlOf(renderToString(
        String.raw`\begin{array}{c}\rule[-2em]{1em}{3em}\\[1em]b\\c\end{array}`,
        true,
    ));
    assert.equal(tableAttrOf(deepThreeRows, "rowspacing"), "0.16em");

    for (const output of ["htmlAndMathml", "html", "mathml"]) {
        assert.throws(
            () => katex.renderToString(
                String.raw`\def\arraystretch{5e-324}\begin{array}{c}a\\b\end{array}`,
                { displayMode: true, output, throwOnError: true, strict: "error" },
            ),
            /Invalid array row dimensions/,
        );
    }
});

test("MathML \\rule preserves natural height at zero shift and computes true shifted extents", () => {
    const unshiftedRule = mathmlOf(renderToString(String.raw`\rule{1em}{2em}`));
    assert.doesNotMatch(unshiftedRule, /<mpadded\b/);
    assert.match(unshiftedRule, /<mspace mathbackground="black" width="1em" height="2em"><\/mspace>/);

    const zeroShiftedRule = mathmlOf(renderToString(String.raw`\rule[0em]{1em}{2em}`));
    assert.doesNotMatch(zeroShiftedRule, /<mpadded\b/);
    assert.match(zeroShiftedRule, /<mspace mathbackground="black" width="1em" height="2em"><\/mspace>/);

    const raisedRule = mathmlOf(renderToString(String.raw`\rule[1em]{1em}{2em}`));
    assert.match(
        raisedRule,
        /<mpadded height="3em" voffset="1em"><mspace mathbackground="black" width="1em" height="2em"><\/mspace><\/mpadded>/,
    );

    const loweredRule = mathmlOf(renderToString(String.raw`\rule[-2em]{1em}{3em}`));
    assert.match(
        loweredRule,
        /<mpadded height="1em" depth="2em" voffset="-2em"><mspace mathbackground="black" width="1em" height="3em"><\/mspace><\/mpadded>/,
    );

    const belowBaselineRule = mathmlOf(renderToString(String.raw`\rule[-3em]{1em}{1em}`));
    assert.match(
        belowBaselineRule,
        /<mpadded height="0em" depth="3em" voffset="-3em"><mspace mathbackground="black" width="1em" height="1em"><\/mspace><\/mpadded>/,
    );
});

test("ordinary arraystretch 0.5 stays continuous while smallmatrix and subarray retain compact MathML spacing", () => {
    for (const stretch of ["0.499999", "0.5", "0.500001"]) {
        const mml = mathmlOf(renderToString(
            String.raw`\def\arraystretch{${stretch}}\begin{array}{c}a\\b\end{array}`,
            true,
        ));
        assert.equal(tableAttrOf(mml, "rowspacing"), "-0.34em");
        assert.doesNotMatch(mml, /<mstyle scriptlevel="1"><mtable\b/);
    }

    const smallMat = mathmlOf(renderToString(
        String.raw`\begin{smallmatrix}a & b \\ c & d\end{smallmatrix}`,
        true,
    ));
    assert.equal(tableAttrOf(smallMat, "rowspacing"), "0.1em");
    assert.match(smallMat, /<mstyle scriptlevel="1"><mtable\b/);

    const subArr = mathmlOf(renderToString(
        String.raw`\sum_{\begin{subarray}{l}i=1\\j=2\end{subarray}} x_{ij}`,
        true,
    ));
    assert.equal(tableAttrOf(subArr, "rowspacing"), "0.1em");
    assert.match(subArr, /<mstyle scriptlevel="1"><mtable\b/);
});

test("vendored KaTeX provenance records local patches and matches katex.mjs SHA-256", () => {
    const provenanceUrl = new URL("../../Browser/vendor/katex-0.18.7/provenance.json", import.meta.url);
    const katexUrl = new URL("../../Browser/vendor/katex-0.18.7/katex.mjs", import.meta.url);
    const provenance = JSON.parse(readFileSync(provenanceUrl, "utf8"));
    const entry = provenance.files.find((item) => item.file === "katex.mjs");
    assert.ok(entry, "expected provenance entry for katex.mjs");
    const actualSha256 = createHash("sha256").update(readFileSync(katexUrl)).digest("hex");
    assert.equal(actualSha256, entry.sha256);
    const patchIds = new Set((provenance.localPatches || []).map((patch) => patch.id));
    for (const id of [
        "TEX-01", "TEX-02", "TEX-03", "TEX-04", "TEX-05", "TEX-06", "TEX-07", "TEX-08",
        "TEX-09", "TEX-10", "TEX-11", "TEX-12", "TEX-13", "TEX-14", "TEX-15", "TEX-16", "TEX-17",
    ]) {
        assert.ok(patchIds.has(id), `expected local patch ${id} in provenance.json`);
    }
});
