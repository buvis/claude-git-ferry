## 1: Add size guard and FULL_DIFF_OMITTED marker to branch-diff.sh

- The limit is strict: a branch exactly at the limit prints the diff. `BRANCH_DIFF_MAX_LINES=0` is a valid limit.
- Full Diff stays the last section of the output.
- An empty `BRANCH_DIFF_MAX_LINES` means 4000, without a warning. Signed values such as `-1` or `+5` warn and use 4000.
- The non-integer warning goes to stdout inside the Full Diff section (open LOW from review).
- An all-digit value beyond the bash integer range is not guarded (not run).
