# Setting up benny in Claude Code

benny ships inactive.
No routine exists, nothing polls Slack, and nothing writes to your tracker or GitHub until you finish the steps below.
Upstream's own setup flow (`/benny:setup-benny`, `skills/setup-benny/`, `FOR_AGENTS.md`) is Cursor-only; this file replaces it, and [the adapter](docs/harness/claude-code.md) maps the rest.

## How it runs

- Two cloud routines, `benny-triage` and `benny-reproduce`, each on an hourly cron, because Claude Code has no Slack trigger and an hour is the routine minimum.
- Each run polls the source channel, picks up reports it has not handled, and treats each one as a separate upstream run.
- Slack goes through the claude.ai Slack connector, which posts as the person who connected it. Every post ends with your configured signature line (`slack.signature_line`), which is what marks a post as benny's.
- The tracker is yours to choose: GitHub Issues on the target repository through `gh` (the example configuration's default), or another tracker through a claude.ai connector. Routines can reach claude.ai connectors and cannot reach the local MCP servers in your own Claude Code config.
- The control adapter is `control-ui` from `cursor-team-kit`, driving the target repository's own Playwright inside the routine.
- Pull requests are drafts into the target repository's default branch from `claude/benny-<source ts>` branches, never merged, never deployed.
- Runs must not overlap. Adding a Slack reaction that already exists succeeds silently, so reactions are markers, not locks. Each run stays well under an hour (`budgets.run_minutes`, 45) and, before claiming a report, skips it if it finds an in-progress marker newer than 50 minutes.

## Where benny's files live

A routine checks out every repository you list as its source and can read every file in them, while it handles untrusted Slack text with `Bash`.
So keep benny's config and pack in a small dedicated repository, called the config repo below.
Never point a routine at a private monorepo that also holds personal docs, notes, credentials or other projects.

The config repo holds only:

- `plugins/benny/` and `plugins/cursor-team-kit/`, copied from this marketplace at the same paths. To update them, read what changed upstream, then copy the new versions in.
- `config/benny/configuration.yaml` and `config/benny/feature-map.md`, plus `config/benny/routing.md` and `config/benny/tracker.md` if you use them.

Keep secrets out of all of it.
The config repo can be private; the Claude GitHub app only needs to read it.

## What actually enforces the bans

The bans on root posts, merges and deploys are enforced by the routine prompts only.
Nothing at the tool level stops a run that misreads its instructions.
At activation, add these guards:

- Restrict each routine's `allowed_tools` to the minimum it needs (triage needs no `Write` or `Edit`), and attach only the Slack connector plus your tracker's connector if it uses one.
- Give the Claude GitHub app access to the target repository and the config repo only, with branch-push and pull-request rights on the target repository but no admin or bypass rights anywhere.
- Protect the default branch on the target repository: require a pull request with an approving review before merge, block force-pushes, and do not let the app bypass the rule. Then a run cannot merge or push to that branch even if it tries.
- Keep deploys behind a manual or protected-branch trigger, so a draft PR branch never deploys.
- There is no tool-level guard for Slack root posts, because the connector posts as you. Start with a private test channel and watch the first real runs.

## Values still needed

Copy `templates/claude-code/configuration.example.yaml` to `config/benny/configuration.yaml` in the config repo and fill these:

| Value | Key | Notes |
| --- | --- | --- |
| Source channel | `slack.source_channel_id` | Your Slack channel where people post bug reports. Start with a private test channel. |
| Operations channel | `slack.operations_channel_id` | Optional but recommended, because without it repro status and PR links live only in the routine run log. |
| Workspace URL | `slack.workspace_url` | Your Slack workspace URL, for source permalinks. |
| Triage identity | `slack.triage_identity_user_id` | The Slack user the connector posts as. The connector reports it as the current logged-in user; confirm it is the account you expect. |
| Signature | `slack.signature_line` | The last line of every benny post. Pick text you never end your own messages with, because the repro routine trusts a marker only when this line follows it. |
| Repository and branch | `repository.url`, `repository.default_branch` | The one repository benny may reproduce and fix in, and its default branch. |
| Tracker | `tracker.type`, `tracker.notes_path`, `tracker.labels` | `github` uses GitHub Issues on the target repository. Create the configured labels there first, because benny never creates labels. For any other tracker, see [the adapter's tracker section](docs/harness/claude-code.md#tracker), write `config/benny/tracker.md`, and confirm its connector's token can write issues. |
| Feature map | `control.feature_map_path` | Copy `skills/reproduce-and-fix-issues/references/feature-map.example.md` to `config/benny/feature-map.md` and fill one section per feature benny may reproduce. |
| Test environment | `control.environment` | A safe environment with test accounts only. |
| Poll interval | `budgets.routine_cron_triage`, `budgets.routine_cron_reproduce` | UTC cron, hourly at most. Defaults `0 * * * *` and `30 * * * *`. Narrow the hours to when someone can watch, for example `0 9-17 * * 1-5` for 9am to 5pm UTC on weekdays. |
| Routing map | `routing.map_path` | Optional. Without it, triage classifies but never names an owner. |

## Activation steps

1. Create the config repo described above, copy the two plugin folders into it, and fill `config/benny/configuration.yaml` and `config/benny/feature-map.md`. Keep secrets out.
   Commit on a branch and land it through a PR or reviewed merge; never commit directly to `main`. A routine checks out the pushed default branch, so nothing takes effect until it has landed.
2. Confirm the target repository runs its Playwright suite headless in a clean checkout, because that is the only browser a routine has. If it has none, stop here: repro stays off and only triage can be enabled.
3. Confirm the Claude GitHub app can read the config repo, read the target repository and push branches to it, and that the routine can open a draft PR there. With `tracker.type: github`, also confirm `gh` can create and comment on issues in the target repository.
   Cloud routines push only branches that start with `claude/` by default, which is why benny names its branches `claude/benny-<source ts>`. Any other prefix needs the routine's branch-push setting changed (unrestricted branch pushes) in the routine editor.
4. In a test channel, post one harmless report by hand, then run each routine prompt once in a local Claude Code session at the root of a config repo checkout, with the target repository checked out beside it, to dry-run the flow before any routine exists.
5. Create both routines with `/schedule`, disabled, using the bodies below. Attach your tracker's connector, if it uses one, in the routine editor at `https://claude.ai/code/routines`.
6. Run each routine once with `RemoteTrigger` `run` against the test channel and walk the seven upstream thread-safety checks (setup-benny step 8): one verdict as a reply, one marker, marker trusted only from the triage identity with the signature, the same source coordinates, no root message, no worker Slack writes, and no post or ticket after a failed preflight.
7. Point `slack.source_channel_id` at the real channel, land that change through a PR or reviewed merge, and enable `benny-triage`.
8. Enable `benny-reproduce` only after triage has run cleanly on real reports and the control adapter's nine-step setup check (`references/control-adapter.md`) has passed in a routine run.

To stop benny, disable the routines at `https://claude.ai/code/routines`.

## Routine bodies

Create these with `RemoteTrigger` `create` only after the user who owns this setup explicitly says go.
Replace `CONFIG_REPO_URL`, `TARGET_REPO_URL`, `SLACK_CONNECTOR_UUID`, the cron and the event UUID, and paste the text below the line in the matching prompt file as `PROMPT`.
`SLACK_CONNECTOR_UUID` is the id of your claude.ai Slack connector. If you do not have it, leave `mcp_connections` out and attach the Slack connector in the routine editor instead.

```json
{
  "name": "benny-triage",
  "cron_expression": "0 * * * *",
  "enabled": false,
  "job_config": {
    "ccr": {
      "environment_id": "<a Default environment id from /schedule>",
      "session_context": {
        "model": "claude-opus-5-5",
        "sources": [
          {"git_repository": {"url": "CONFIG_REPO_URL"}},
          {"git_repository": {"url": "TARGET_REPO_URL"}},
          {"git_repository": {"url": "https://github.com/cursor/plugins"}}
        ],
        "allowed_tools": ["Bash", "Read", "Glob", "Grep"]
      },
      "events": [
        {"data": {"uuid": "<new lowercase v4 uuid>", "session_id": "", "type": "user", "parent_tool_use_id": null,
                  "message": {"role": "user", "content": "PROMPT from templates/claude-code/triage-routine-prompt.md"}}}
      ]
    }
  },
  "mcp_connections": [
    {"connector_uuid": "SLACK_CONNECTOR_UUID", "name": "Slack", "url": "https://mcp.slack.com/mcp"}
  ]
}
```

`benny-reproduce` is the same body with `"name": "benny-reproduce"`, `"cron_expression": "30 * * * *"`, `"allowed_tools": ["Bash", "Read", "Write", "Edit", "Glob", "Grep"]`, and the prompt from `templates/claude-code/reproduce-routine-prompt.md`.
If your tracker uses a connector, attach it to both routines in the routine editor.

## What does not carry over from Cursor

- Instant reaction to a new report. The routine minimum is one hour, so a report waits up to an hour for triage and another half hour for repro.
- Follow-up windows. A run cannot wait in a thread, and a second reply would break the one-reply rule, so direct questions wait for a person.
- Editing the operations status message. The connector cannot edit, so status is a reaction plus short replies in the operations thread.
- A Slack bot identity. Posts come from the connected person's own account, ending with `slack.signature_line`.
- Isolated workers. Subagents inherit the Slack connector, so a routine does all the work in one agent.
- The Chrome extension and `chrome-devtools-axi`. They exist only on a local machine; a routine has the target repository's Playwright only.
