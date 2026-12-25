import assert from "node:assert/strict";
import test from "node:test";
import { render, renderToString, selector } from "../../Browser/tex.js";
import katex from "../../Browser/vendor/katex-0.18.7/katex.mjs";

function mathmlOf(html) {
    const match = html.match(/<math\b[\s\S]*?<\/math>/);
    assert.ok(match, "expected rendered output to contain a <math> element");
    return match[0];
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
