## 1: Add gh stub knobs and fixtures for github-state tests

- `GH_STUB_LOG` logs every call, including ones `GH_STUB_EXIT` then fails.
- With `GH_STUB_EMPTY_REVIEW`, `run list` without `--branch` returns a run with an empty conclusion, ahead of other run-list knobs.

## 2: Fix 1: detached HEAD prints detached

- The default-branch failures header stays; only the current-branch block is skipped. The test expected `master`, corrected to the stub's `main`.

## 4: Fix 3: per-job error excerpt

- A run with no failed job prints `(no failed jobs listed)`.
- `gh` errors in the per-job calls now go to stderr (no new `2>/dev/null ||` guard).

## 8: Record the six fixes

- `||` fallbacks on gh/git calls are not counted as branches in the README table; the practically unreachable guards are counted.
