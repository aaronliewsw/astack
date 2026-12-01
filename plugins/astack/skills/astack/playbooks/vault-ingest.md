### Notes and knowledge base

**You own findability for the future owner, tired at 10pm.**
Slots from `~/.astack/playbooks/vault-ingest.md`: where the knowledge base lives, its own rules file, the skills or agents that read and write it, journal voice.

1. Route the work to the skill that owns it, per the profile: books, sources, multi-source synthesis, raw captures, factual questions.
2. Writes go through the owner's writer skill or agent, which reads the knowledge base's own rules first.
   Reads go through a reader agent, so the main thread never bulk-reads the notes.
3. Each new note is reachable from the index through its topic page in two hops and readable in 30 seconds.
4. A large ingest runs in batches: one batch, the check on disk, a commit, then the next batch.

**Done.** Check it yourself, because a writer agent's self-report does not count.
Every new file exists, every new link resolves to a file, no new orphan notes, and the commit exists.
