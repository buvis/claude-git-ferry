## 1: Clean and fence GitHub text in github-state.sh, fix the release-tag range

- The log fence label is `run ID log JOB`.
- Log text has only the listed bytes removed, so UTF-8 encoded U+0080-U+009F can remain in log excerpts.
- An empty job log prints only its job header, with no fence.
- Review and comment authors print on their own line, with the fence below; an empty comment still prints its author.
- Length cuts count characters of the value, without the `| ` prefix.
- If cleaning changes a release tag, the unreleased count uses the cleaned tag and normally shows `?`.
- `gh` error messages on stderr are not cleaned.
- The `gh` stub now logs each call on one line.

## 2: Document the UNTRUSTED fence

- The six new cases count as six covered branches in tests/README.md.
