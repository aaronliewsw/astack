# benny in Claude Code

benny's skills are Cursor's upstream files, copied unchanged except for one line that points here.
Read this file once per run, then map each Cursor name with the tables below.
Where this file and an upstream skill disagree, this file wins, because it records what Claude Code can and cannot do.
`<benny>` means the folder that holds this file's `docs/`, which is `plugins/benny/` in the config repo checkout (see [SETUP.md](../../SETUP.md#where-bennys-files-live)).
If a Cursor name has no row, drop it and say so in the run output.

## Trigger: a polled routine instead of a Slack event

Cursor starts each automation on every new top-level Slack message.
Claude Code has no Slack trigger, so benny runs as two cloud routines on an hourly cron (the routine minimum is one hour).
Each run builds its own triggers by polling, then handles every trigger exactly as one upstream run would, one after another.

| Cursor | Claude Code |
| --- | --- |
| A Cursor automation, `/automate`, the Automations editor | A Claude Code routine made with `/schedule` (the `RemoteTrigger` tool). [SETUP.md](../../SETUP.md) holds the exact bodies. Never create or enable one without the user's explicit go. |
| The trigger JSON `{source_channel_id, message_ts, thread_ts}` | Built by the poll step in [the routine prompts](../../templates/claude-code/). For each top-level message in the source channel newer than `slack.lookback_hours`: `source_channel_id` is the configured channel, and `message_ts` and `thread_ts` are both that message's `ts`. |
| `poll_seconds`, `verdict_wait_minutes` | The routine's cron. The repro routine sees a verdict on its first run after triage posts it. |
| `triage_follow_up_minutes`, `operations_follow_up_minutes`, "watch one follow-up window" | Dropped. A routine run cannot wait in a thread, and a second reply would break the one-reply rule. Direct questions wait for a person. |
| `rejection_window_minutes` | Repro and fix run in different routine runs. The fix phase starts only on a later run, at least this many minutes after the repro reply, and only if no person rejected the repro in between. |
| "The automation run output" | The routine's run log at `https://claude.ai/code/routines`, read with `RemoteTrigger` `list_runs` and `get_run_log`. |

## State between runs

A routine run starts with no memory of earlier runs, so benny keeps its state in Slack itself.
Every marker and reaction below is written by the configured triage identity, which is the Slack user who connected the claude.ai Slack connector, because the connector posts as that person.

| State | Where it lives |
| --- | --- |
| Triage done | A reply under the root from the triage identity that contains a `[benny:*]` marker. Triage skips any thread that has one. |
| Repro claimed | The `status_emoji.reproducing` reaction on the source root, added before any repro work. The repro routine skips a thread that already has it from the triage identity. |
| Repro confirmed, fix not yet tried | The repro reply in the source thread, which carries the line `[benny:reproduced]` above the signature. |
| Fix claimed | The `status_emoji.fixing` reaction on the source root. |
| Operations root | The one status root in `slack.operations_channel_id` whose text holds the source thread permalink. A later run finds it by reading the operations channel with `slack_read_channel` from `oldest` = the source message's `ts` and matching that permalink, then posts status as replies in its thread. |
| Final outcome | The matching `status_emoji` reaction on the source root, plus the operations thread when one is configured. |

Hard rule: never create a second operations root for the same report.
If the search finds one, reply in it; if the search fails, post nothing in the operations channel and keep status in the run summary.

A reaction is not a message, so it never breaks "one reply per thread" or "never a root message".
Upstream status emoji are Unicode strings; the connector takes reaction names, so the configuration holds names such as `eyes` and `mag`.

### Reactions are markers, not locks

Adding a reaction that already exists succeeds silently, so two runs can both "claim" the same thread.
benny avoids overlapping runs instead of locking:

- Each run stays well under an hour: it claims a trigger only while that phase's budget still fits inside `budgets.run_minutes` (45), and the cron fires hourly.
- Before claiming, each run checks for an in-progress marker and skips the thread if it finds one: that phase's claim reaction on the source root, or an in-progress status post for the report in the operations channel newer than 50 minutes.
- Triage, which claims nothing, re-reads the thread right before posting and skips if a `[benny:` reply from the triage identity has appeared.

## Slack: the claude.ai connector

The connector's tools are named `mcp__claude_ai_Slack__<tool>` in a local session and may carry another prefix inside a routine.
Find them by the tool name after the last `__`.

| Cursor | Claude Code |
| --- | --- |
| `read_action` | `slack_read_channel` (newest first, with `oldest`) and `slack_read_thread` |
| `thread_post_action` | `slack_send_message` with `channel_id` and a nonempty `thread_ts`. Never pass `reply_broadcast: true`, because that copies the reply into the channel. |
| `file_download_action` | `slack_read_file` |
| `operations_edit_action` | None. The connector cannot edit a message. Post a short status reply in the operations thread instead, and set the status reaction on the operations root. |
| `optional_bot_token_env`, `BENNY_SLACK_BOT_TOKEN` | Dropped. A routine has no safe secret store, and the connector covers reads, thread posts and file reads. |
| The source permalink | `<slack.workspace_url>/archives/<channel>/p<ts without the dot>` |
| `SendSlackMessage`, `PostToSlack`, `chat.postMessage` and "every other Slack write" | Every connector tool that writes: `slack_send_message`, `slack_send_message_draft`, `slack_schedule_message`, `slack_add_reaction`, `slack_create_conversation`, `slack_create_canvas`, `slack_update_canvas`, `slack_get_file_upload_url`, `slack_complete_file_upload`, `slack_create_list`, `slack_add_list_record`, `slack_update_list`, `slack_update_list_record`, `slack_add_list_comment`, `slack_update_list_comment`. A child prompt bans all of them by name. |

### Every post is signed

Every Slack post ends with `slack.signature_line` as its very last line.
The connector posts as a person, so the signature is what marks a post as benny's.
The triage verdict puts its single marker line directly above that signature line, so the post still "ends with exactly one marker line" before the signature.
The repro routine trusts a marker only when it comes from the triage identity, sits in the source thread under the root, and is followed by `slack.signature_line` as the final line.
That rules out a marker the connected person types by hand in passing.

## Tracker

benny's tracker is an adapter, as upstream step 6 says, and `tracker.type` picks it.
Routines can reach claude.ai connectors and the tools in their own checkout, not the local MCP servers in your Claude Code config.
If the tracker's tools are missing in the run, or its credentials cannot write, the tracker is unavailable and triage fails closed for every tracker write.
Never create a label, team or project, and never invent an id; resolve the configured ones at runtime.

### GitHub Issues (`tracker.type: github`)

benny uses `gh issue` against `repository.url` when `gh` is authenticated in the session.

| Adapter contract (upstream step 6) | GitHub Issues |
| --- | --- |
| Search by text, state, label, date | `gh issue list --repo <repo> --state all --search "<text> in:title,body,comments" --json number,title,state,url,updatedAt,labels`, adding `label:` and `created:`/`updated:` qualifiers as needed. Search for the error signature and for the source permalink. |
| Read one issue | `gh issue view <number> --repo <repo> --json number,title,body,state,labels,comments,url` |
| Create | `gh issue create --repo <repo> --title <title> --body <body> --label <each configured label>`. The body holds the reporter quote, expected, observed, steps, cause notes and the source permalink. New issues start open, which is the intake status. |
| Update without replacing other fields | `gh issue edit <number> --repo <repo> --add-label <label>`, which changes only what it names. Never pass `--body` to an issue benny did not create in this run; add a comment instead. |
| Add a source link and recurrence note | `gh issue comment <number> --repo <repo> --body <permalink and one line>` |
| Compensate when the verdict does not land | `gh issue close <number> --repo <repo> --reason "not planned" --comment <one line saying the Slack handoff failed>`. Verify with `gh issue view <number> --repo <repo> --json state,stateReason`. |
| `team`, `project` | Not used. The configured labels scope benny's issues. |
| Link a draft pull request | `gh issue comment` with the PR URL. |

### Another tracker through a claude.ai connector

Set `tracker.type` to the tracker's name and attach its claude.ai connector to both routines in the routine editor.
Write `config/benny/tracker.md` (`tracker.notes_path`) with one row per adapter-contract operation in the same shape as the GitHub table: the connector tool to call and the arguments it takes.
Confirm the connector's token can write issues.
A connector's tools are named `mcp__<connector>__<tool>` in a local session and may carry another prefix inside a routine; find them by the tool name after the last `__`.
If an operation has no tool, triage fails closed for that write.

## pstack skills

benny names pstack skills: `why`, `tdd`, `unslop`, and the `principle-*` skills.
Locally, pstack is a separate install, `pstack@cursor-plugins` from the cursor/plugins marketplace; read its own adapter before following one of its skills.

| Cursor | Claude Code |
| --- | --- |
| `.cursor/settings.json` with `plugins.pstack.enabled` | Locally, nothing to do once pstack is installed. In a routine, add `https://github.com/cursor/plugins` as a source and `Read` `harness/pstack/claude-code/skills/<name>/SKILL.md` from that checkout. |
| "Verify the shared skills resolve in project scope" | Check that each named `SKILL.md` exists in the cursor/plugins checkout. |

## Paths

| Cursor | Claude Code |
| --- | --- |
| `.cursor/automations/benny/` in the target repository | `<benny>` in the config repo checkout. The pack is not copied into the target repository, so running it needs no commit there. |
| `.cursor/benny/` (configuration, feature map, routing map, tracker notes) | `config/benny/` in the config repo, outside the copied pack so updating the pack never touches it. |
| "Commit before enabling" | Commit on a branch and land it on the config repo's default branch through a PR or reviewed merge, because a routine checks out the pushed default branch. Never commit directly to `main`. |
| `/benny:setup-benny`, `skills/setup-benny/`, `FOR_AGENTS.md` | Cursor-only: they write `.cursor/` files and Cursor automations. Do not run them. [SETUP.md](../../SETUP.md) replaces them. |
| Plugin cache paths | Never. A routine reads the pack from its config repo checkout. |

## Models

benny runs on Opus 5.5 only.
Set the routine model to `claude-opus-5-5`, and pass `model: "opus"` on any `Agent` call, plus an `effort` value when the Agent tool offers that parameter.
Never use Fable or Codex for any role, including media review.
Every `models.*` value in the configuration is `opus`.

## Workers

Upstream lets the coordinator delegate only to workers that provably cannot write to Slack.
Claude Code subagents inherit the session's MCP servers, so that proof is not available in a routine.
In a routine the coordinator does all the work itself and launches no subagent.
In a local session, a subagent is allowed only when its agent definition has a `tools` allowlist that names no MCP tool, and its brief still carries the full Slack-write ban.

## Control adapter

`control.skill_name` is `control-ui` from the `cursor-team-kit` plugin, read from `plugins/cursor-team-kit/skills/control-ui/SKILL.md` in the config repo checkout and its adapter.
In a routine only the target repository's own Playwright works: install its browsers with the repository's own command, record with Playwright's `recordVideo`, and save artifacts under `control.artifact_directory`.
The Chrome extension and `chrome-devtools-axi` exist only on a local machine.
If the target repository has no Playwright, the control adapter is missing and the repro routine fails closed, as upstream requires.

## Pull requests

| Cursor | Claude Code |
| --- | --- |
| `pull_request_action` | `gh pr create --draft --base <repository.default_branch>` when `gh` is authenticated in the session, else the session's own GitHub pull request tool. If neither can open a draft PR, mark `Fix did not land`. |
| Draft only, never merge or deploy | Unchanged. On every repository the PR targets `repository.default_branch`, stays a draft, and is never merged. Never commit or push directly to `main` or the default branch. |
| Commits | No AI co-author line, no em dash. Branch name `claude/benny-<source ts without the dot>`, because cloud routines push only `claude/`-prefixed branches by default (see [SETUP.md](../../SETUP.md) for other prefixes). |
