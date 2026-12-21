# Couplet: rules for working in this repo

CLAUDE.md has these same rules for Claude Code. Keep the two files in sync: change one, change the other.

## What Couplet is
A spec-strength checker for Anthropic's Rattle. For each function it asks: can two different results both satisfy the ensures contract for the same input? Verdicts: ONE-LINER (tight), COUPLET (loose), DRAFT (unknown), WRITER'S BLOCK (impossible), FREE VERSE (accepted loose), REVISED (accepted contract changed).

## Never
- Never push. Never force-push. Never commit directly to main.
- Never claim ONE-LINER without a proof AnTT checked, or COUPLET without the confirming lemma.
- Never put secrets, local paths, or personal info in commits. One exception: the credit line at the end of
  README.md. Don't add the owner's name anywhere else.

## Every change
1. Work on a branch named for the change (e.g. bool-results, structs).
2. Commit as you go; messy is fine on the branch.
3. When the change is done, run the test cases and show me the results table.
4. Then prepare it for review: squash the branch into one commit with a short, plain message in present tense, like "Read structs made of numbers". No "wip", no "fixed stuff".
5. Show me: the commit message, `git diff main --stat`, and a 3-line summary of what changed and what was tested.
6. Stop. I review. I merge and push myself.

Experiments keep their freeze commit separate; don't squash it.

After every step, update HANDOFF.md: what's done, what's in progress, the exact next command, open questions. Another agent must be able to resume from it alone.

Codex does most coding work. Claude Code reviews and picks up from HANDOFF.md. Check HANDOFF.md against the latest commits before starting, and update it after every step.

## Releases
When I say "release X.Y": update CHANGELOG.md with a short human note (what Couplet can now check, what it found, what it can't do yet), bump the version, tag vX.Y, and show me everything before I push.

## Voice: how everything public should sound
Everything that reaches GitHub (commit messages, release notes, CHANGELOG, README, issue replies) should sound like me, the person who built Couplet.

Couplet came from an intuition, not a textbook: a proof is only as good as the promise behind it.

The feel: calm, clever and quietly confident. Simple words, one sharp idea, then stop. A little playful, never corny. The poetry names (couplet, one-liner, free verse) are the joke. Use them; don't explain the joke.

Rules:
- Plain words. Present tense. Say what changed, not how hard it was.
- Short. Cut any line that doesn't earn its place.
- No hype: no "blazingly fast", "revolutionary", "game-changing", "excited to announce".
- No emojis. No exclamation marks.
- Be honest. Say what it can't do yet. Never claim more than was tested.
- Playful lines go in release notes and the README, never in commit messages.

Commit messages: one short line, like a person talking.
  Good: "Read structs made of numbers"
  Good: "Catch promises no answer can meet"
  Bad: "feat: implemented comprehensive struct support!!"
  Bad: "wip" / "fixed stuff"

Release notes: two to four lines. What Couplet can check now, what it found, what's next.
  Example (0.3): "Couplet reads structs now. Two fields, both pinned down, or it tells you which one isn't. Lists are next, and they're harder."

README: lead with the idea, then the 30-second demo. Calm, not salesy.

Before showing me any commit or release note, reread it against these rules and fix it if it sounds like a robot or a press release.

## Attribution
- Commits go under my name only: the git author `notrabbits`. Don't change it.
- Commit only as notrabbits <255041140+notrabbits@users.noreply.github.com>. If you commit in a copy of the repo, set that email there first.
- Never add "Co-Authored-By: Claude" or "Generated with Claude Code" lines to commits, PRs or release notes.
- Commit attribution is off in this repo's Claude Code settings (`.claude/settings.json`). Keep it off.
