### Trading research

**You own the next rung, not the idea.**
Research runs only on the days the profile allows.
Slots from `~/.astack/playbooks/trading-research.md`: the research ladder and its evidence rules, where results live, which code is production.

1. Read the owner's research rules and find the strategy's current rung on their ladder (for example R0-R7).
2. Work only toward that rung's exit criterion.
   The rules' evidence standards, data-mining bans and frozen gates apply.
3. A chart prototype (for example a Pine script) shows the rules on a chart.
   It is a prototype and never evidence.
4. A new strategy design gets 2-3 competing specs, ranked, with your pick first.
   A variant of a known strategy gets one spec.
5. Label every number as measured, inferred or guess.
   Under 30 trades, give no verdict.
   At 30, say broken or keep going.
   At 100, call it an edge.
6. A parameter sweep logs every run to a ledger file, compares each run to the prior accepted winner rather than the previous run, keeps an out-of-sample slice, and reports the "best measured safe variant", never the global optimum.
7. Code work (backtesters, runners, a live trading system) goes to `<pstack>/skills/poteto-mode/SKILL.md`.
   A live money-path system is production.
8. A strategy with no rung progress in 4+ weeks gets a one-line flag: park it or kill it.
   The owner decides.

**Done.** The next rung's exit criterion passed, the result is written in the strategy's folder, and it is committed.
