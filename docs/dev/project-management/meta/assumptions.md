## 1: Class listed dependency PRs as bot or manual by an exact bot login list

- The doubled form `app/renovate[bot]` (and the dependabot one), which the old regex accepted, is now `manual`.
- A PR with a null author that matches by title is classed `manual`.
- `class` is the last key of each PR object; other keys keep their order and values.
- The fixture marks the two `renovate` PRs `is_bot: true`, so code that reads `is_bot` fails.
- The `[security]`, `chore(deps)` and `fix(deps)` title patterns stay start-anchored.
- A fourth test (non-bot login from an author query) was added beyond the three named ones.
