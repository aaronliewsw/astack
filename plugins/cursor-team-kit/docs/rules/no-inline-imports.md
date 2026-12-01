# Review rule: no-inline-imports

Generated from upstream `rules/no-inline-imports.mdc`, which Cursor applies to every chat.
Claude Code plugins have no always-applied rules, so the review skills cite this file instead (see the adapter).

> Keep imports at top of file and avoid inline imports

## No inline imports

Always place imports at the top of the module. Avoid inline imports in function bodies, type annotations, or interface fields unless there is a strict circular-dependency reason and it is documented.
