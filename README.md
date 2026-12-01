# astack

Astack applies [pstack](https://github.com/cursor/plugins/tree/main/pstack)'s 24 principles to the rest of your life: trading, content, notes, planning and money.
pstack does this for code.
Astack points at pstack and never copies it, so pstack updates reach Astack on their own.

This repo is a Claude Code plugin marketplace with three plugins:

| Plugin | What it is |
| --- | --- |
| `astack` | The `/astack` router: principles, autonomy rules, and playbooks for trading sessions, trading research, social posts, notes, planning, money and a weekly gardener. |
| `cursor-team-kit` | A Claude Code build of Cursor's team kit (CI, review, shipping, control-ui, control-cli, verify-this, deslop). |
| `benny` | A Claude Code build of Cursor's benny Slack bug-triage automation. Ships inactive; see `plugins/benny/SETUP.md`. |

## Install

```bash
claude plugin marketplace add cursor/plugins        # pstack, which Astack builds on
claude plugin install pstack@cursor-plugins
claude plugin marketplace add aaronliewsw/astack
claude plugin install astack@astack
claude plugin install cursor-team-kit@astack        # optional
```

## Your profile

The framework is public; you are not.
Everything about you (schedule, accounts, people, numbers, tools) goes in a private folder at `~/.astack/`:

```bash
cp -R "$(ls -d ~/.claude/plugins/cache/astack/astack/*/ | sort -V | tail -1)templates/profile" ~/.astack
```

Then fill in `~/.astack/profile.md`.
Files in `~/.astack/playbooks/` fill each public playbook's slots and win where they disagree.
Keep `~/.astack/` out of any public repo.

Type `/astack` (or `/astack:astack`) to start.

## Autonomy

Astack does reversible work without asking and always pauses before trades, money, public posts, messages to outsiders, calendar invites, deletions and deploys.
The full list is in the Autonomy section of `plugins/astack/skills/astack/SKILL.md`.

## Updating the Cursor ports

`plugins/cursor-team-kit` and `plugins/benny` are generated from github.com/cursor/plugins plus the hand-written files in `overlays/`:

```bash
bin/sync-cursor-plugins.sh --check     # is the build current for the pinned commit?
bin/sync-cursor-plugins.sh --latest    # pull newer upstream and pin it
```

Never edit the generated trees by hand.

## License

MIT. See [LICENSE](LICENSE) and [NOTICE.md](NOTICE.md) for the upstream credits.
