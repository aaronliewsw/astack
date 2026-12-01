# Review rule: typescript-exhaustive-switch

Generated from upstream `rules/typescript-exhaustive-switch.mdc`, which Cursor applies to every chat.
Claude Code plugins have no always-applied rules, so the review skills cite this file instead (see the adapter).

> Use exhaustive switch handling for TypeScript unions and enums

typescript-exhaustive-switch: In switch statements over discriminated unions or enums, use a `never` check in the default case so newly added variants cause compile-time failures until handled.
