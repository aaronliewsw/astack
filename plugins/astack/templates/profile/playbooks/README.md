# Playbook overrides

Put `<name>.md` here to fill a public playbook's slots: paths, tools, accounts and numbers.
The router reads the public playbook first, then this file, and this file wins where they disagree.
A file whose name matches no public playbook is your own playbook; list it in the Areas table of `profile.md`.

Example, `trading-session.md`:

    ### Trading session - my specifics
    - Window: 20:00-22:00 Europe/London, weekdays.
    - Charts: the tradingview MCP, read-only.
    - Entries file: ~/notes/trading/YYYY-MM-DD-entries.md
    - Rules file: ~/notes/trading/rules.md
