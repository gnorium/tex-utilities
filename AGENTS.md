# Repository guidance

This directory is its own Git repository. The parent Gnorium workspace is not a repository; run Git commands here and inspect sibling repositories separately.

- `tex-utilities` is a 100% pure-Swift, zero-dependency TeX math to Presentation MathML Core library. Keep it Foundation-free and `Sendable` with zero JavaScript or external assets.
- Preserve unrelated working changes. When renaming an internal API, update callers in sibling packages rather than leave obsolete aliases.
- Run focused checks for the changed behavior from the parent package (`gnorium-server`); do not build child `.build` directories inside this package.
- Keep build caches and `.build` directories. Diagnose build/toolchain errors before rebuilding; do not wipe caches to troubleshoot.
- Batch related changes before building. Deployment requires an explicit user request; a local build or server restart is not deployment.
- If committing authorized work, omit attribution trailers and push normally after the commit; never force-push.

## Formula fidelity

Preserve the source's symbols, fraction/radical scope, indices, limits, equation numbers, and table/matrix positions. Do not silently correct inconsistent mathematics. Keep conversion separate from transcription and verify TeX/MathML equivalence with focused cases.
