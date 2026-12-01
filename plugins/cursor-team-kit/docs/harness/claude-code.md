# cursor-team-kit in Claude Code

The skills and agents in this plugin are Cursor's upstream files, copied unchanged except for one line that points here.
Read this file once per session, then map each Cursor name with the tables below.
`<kit>` means the folder that holds this plugin's `skills/`, `agents/` and `docs/`.
If a Cursor name has no row, drop it and say so in one line.
Never pass a field or value that a tool schema rejects.

## Names

| Cursor | Claude Code |
| --- | --- |
| `/add-plugin cursor-team-kit` | `claude plugin install cursor-team-kit@astack` |
| A skill, such as `/deslop` | `/cursor-team-kit:deslop`. Claude Code prefixes plugin skills with the plugin name. |
| A skill with `disable-model-invocation: true` (`pr-review-canvas`, `thermo-nuclear-code-quality-review`) | Only the user can start it with its slash name. When another skill or agent says to load it, `Read` `<kit>/skills/<name>/SKILL.md` and follow it. The `Skill` tool refuses it. |
| An agent, such as `ci-watcher` | `subagent_type: "cursor-team-kit:ci-watcher"` |
| "Load the `<name>` skill shipped in the cursor-team-kit plugin" | `Read` `<kit>/skills/<name>/SKILL.md`. |

## Tools and subagents

| Cursor | Claude Code |
| --- | --- |
| `Task` | `Agent` |
| `subagent_type: "shell"` | Run the commands yourself with `Bash`. A subagent adds nothing for a fixed list of git commands. |
| `subagent_type: "explore"` | `subagent_type: "Explore"`. The brief says "do not edit files", and you check `git status` afterward. |
| `subagent_type: "thermo-nuclear-code-quality-review"` | `subagent_type: "cursor-team-kit:thermo-nuclear-code-quality-review"` |
| "Use parallel subagents" (`review-and-ship`) | Several `Agent` calls in one message. Step 3 always runs in at least one fresh-context subagent, whatever the diff size (see [House rules on top](#house-rules-on-top)). |
| `is_background: true` | Omit. Subagents run in the background by default and notify you when they finish. |
| Ask the user, or a question tool | `AskUserQuestion` when the session has it. In `-p` mode or a cloud routine, make the choice you can undo and say what you chose. |
| Grep or Glob | `Grep` and `Glob`, or `Bash` with `rg` when the session has neither. |

## Models

This plugin runs on Opus 5.5 only.
Never route a step to Fable or to Codex, even when a skill names another model or the session offers one.

| Cursor | Claude Code |
| --- | --- |
| `model: fast` in `agents/ci-watcher.md` | A Cursor slug that Claude Code cannot use. Pass `model: "opus"` on every `Agent` call that spawns `cursor-team-kit:ci-watcher`, plus `effort: "medium"` when the Agent tool offers that parameter. |
| No `model:` line (`thermo-nuclear-code-quality-review` agent) | Pass `model: "opus"`, plus `effort: "xhigh"` when the Agent tool offers that parameter. |
| Any other model slug, `auto` or `inherit` | `model: "opus"`. |

## Rules

Cursor applies the kit's two `rules/*.mdc` files to every chat (`alwaysApply: true`).
Claude Code plugins have no always-applied rules, so the sync script converts them into review references:

- [no-inline-imports](../rules/no-inline-imports.md)
- [typescript-exhaustive-switch](../rules/typescript-exhaustive-switch.md)

Apply both as review checks, and cite the file by name in a finding, whenever you run `deslop`, `review-and-ship`, `make-pr-easy-to-review`, `fix-merge-conflicts`, `thermo-nuclear-code-quality-review` (skill or agent) or `verify-this` on TypeScript or JavaScript code.
When you write new code under any skill in this kit, follow both.
They do not apply to languages where they make no sense, such as `no-inline-imports` for Python's deliberate lazy imports that the file documents.

## control-ui

Pick the first browser driver that works, in this order, and say which one you used:

1. The repository's own Playwright, Cypress or Electron harness, exactly as the skill says. Never add Playwright as a dependency just for a probe.
2. The Chrome extension tools (`mcp__claude-in-chrome__*`). Invoke the `claude-in-chrome` skill first, then load the tools in one `ToolSearch` call: `tabs_context_mcp`, `navigate`, `computer`, `read_page`, `find`, `tabs_create_mcp`, `tabs_close_mcp`, plus `read_console_messages`, `read_network_requests`, `javascript_tool` or `gif_creator` when the task needs them. Open your own tab and close it when done.
3. `chrome-devtools-axi`, installed globally. It launches its own headless Chrome and drives it by accessibility uid: `chrome-devtools-axi open <url>`, `snapshot`, `click @<uid>`, `fill @<uid> <text>`, `press <key>`, `screenshot <path>`, `console`, `network`, `perf-start`/`perf-stop`, `heap <path>`, then `stop`. Set `CHROME_DEVTOOLS_AXI_HEADED=1` to watch it.

The skill's mapping onto these drivers:

| Skill step | Playwright | claude-in-chrome | chrome-devtools-axi |
| --- | --- | --- | --- |
| Accessibility snapshot | `page.accessibility` or `ariaSnapshot()` | `read_page` | `snapshot` |
| One structural action | locator `click`, `fill`, `press` | `computer` or `find` then `computer` | `click`, `fill`, `type`, `press`, `scroll`, `drag`, `resize` |
| Screenshot | `page.screenshot` | `computer` with `action: "screenshot"` | `screenshot <path>` |
| Recording | `recordVideo` on the context | `gif_creator` | Not available. Use Playwright or `gif_creator`. |
| Console and network | `page.on("console")`, `page.on("request")` | `read_console_messages`, `read_network_requests` | `console`, `network` |
| CPU profile, heap snapshot | CDP session | Not available | `perf-start`, `perf-stop`, `heap <path>` |
| Electron or a CDP debug port | `chromium.connectOverCDP` | Not available | `CHROME_DEVTOOLS_AXI_BROWSER_URL=http://127.0.0.1:<port>` |

The Chrome extension drives the user's real, signed-in browser.
Use it only on local dev URLs or pages the task names, never to submit forms, place orders, or change account settings on a live site.
In a cloud routine neither the extension nor `chrome-devtools-axi` exists, so only option 1 is available there.

## Paths and Cursor-only surfaces

| Cursor | Claude Code |
| --- | --- |
| `.cursor/skills/`, `~/.cursor/skills/` | `.claude/skills/`, `~/.claude/skills/`. If `~/.claude/skills/` holds symlinks into another folder, write the new skill in that folder so it stays with the user's other skills. |
| `.cursor/rules/*.mdc`, a "rule" artifact (`workflow-from-chats`) | A line in the repository's `CLAUDE.md`, or, for a rule that holds across all of the user's work, in the user's outranking rules file: for Astack users the one named in `~/.astack/profile.md`, otherwise `~/.claude/CLAUDE.md`. Claude Code never reads `.mdc` files. |
| "Recent Cursor chats", parent and subagent transcripts | `~/.claude/projects/<slug>/<session>.jsonl`. The slug is the workspace path with each `/`, `.` and `_` changed to `-`, so `/home/me/work/my_app` is `-home-me-work-my-app`. Each session's `<session>/subagents/` folder holds its subagent transcripts. Cite a parent session by its file name. |
| "Navigate the in-app browser" (`pr-review-canvas`) | Open the page in a browser: `open http://127.0.0.1:8432/pr-review-<n>.html` on macOS, or `navigate` with the Chrome extension tools. Publish it as a shared page only when the user asks, because it contains the PR's code. |
| Cursor Bugbot, Cursor cloud agents, Cursor Automations | None of this kit's steps need them. If one appears after an upstream sync, write `Skipped in Claude Code: <step>. <reason>.` and go on. |
| `npm run smoketest` and its variants (`run-smoke-tests`) | Cursor's own repository scripts. Use the current repository's smoke or end-to-end script instead, found in its `package.json`, `Makefile` or docs. |

## House rules on top

These hold whichever skill is running:

- Never commit or push directly to `main` (or `master`, or the repository's default branch) on any repository.
  Commit on a branch and land it through a pull request or reviewed merge.
  If the work sits on `main` when a skill reaches its commit step, create a branch first (`new-branch-and-pr`).
- Never merge a pull request unless the user explicitly asks for that merge.
- Read `~/.astack/profile.md` if it exists: its Git section can add stricter rules (for example repositories where you never merge at all), and those win.
- `review-and-ship` step 3 (the review) always runs as a fresh-context subagent that did not write the code, whatever the diff size.
  Use `cursor-team-kit:thermo-nuclear-code-quality-review`, or a reviewer given only the diff, the changed files and the user's intent, never the authoring session's reasoning.
  Larger diffs get several such reviewers in parallel.
  The session that wrote the code may run tests and fix findings, but it is never the only reviewer.
- Never add an AI co-author line to a commit message.
- Never write the em dash character in commit messages, PR text or code comments. Use a plain `-`.
- Never pass `--no-verify` or otherwise bypass hooks unless the user says so.
