# Hellfire

- Solve the current problem with the smallest clear change. Reuse existing code and remove what your change makes obsolete. Skip speculative abstractions and unrelated cleanup.
- Preserve correctness. Test optimizations on unrelated workloads, report regressions, and never special-case a benchmark.
- When behavior changes, update the affected CLI help, examples, tests and guides in the same change. Keep the README short and use `./hellfire docs` as the API reference.
- Run relevant checks and reproduce fixed bugs. Run `./hellfire test` for compiler or documentation changes. Report anything you couldn't verify.
- Before a release, run `./tools/package.sh` and require its documentation check to pass against the staged files.
