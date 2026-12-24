## 1: Encode every non-alphanumeric character in the load-memories project dir name

- Only ASCII letters and digits are kept, matching the PRD's sed expression. Non-ASCII paths are not tested.
- A second test (other punctuation) beyond the named one is in scope.
- The new tests add no script branch, so tests/README.md names them in a note, not as branch rows.
