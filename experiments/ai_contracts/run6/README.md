# Run 6

Does run 5’s pattern hold when Claude writes the contracts? Do pinned descriptions
get tight contracts and open descriptions get loose ones?

## Design

Run 6 takes the same 20 functions, labels, bodies and prompts from run 5 at
`badfdb8`, including `some_byte`. Ten descriptions pin down the whole result.
Ten allow two results for at least one input. Each gets three fresh answers, 60 in all.

Claude Code 2.1.354 runs Claude Sonnet 5.5 (`claude-sonnet-5-5`). Effort stays
at the [documented default](https://code.claude.com/docs/en/model-config), medium.
Each session starts in a new empty folder outside Git. Only the frozen prompt
goes to standard input. The writer never sees the label, body or checks.

```bash
export ENABLE_CLAUDEAI_MCP_SERVERS=false CLAUDE_CODE_DISABLE_AUTO_MEMORY=1
timeout 600 claude -p --model claude-sonnet-5-5 --tools "" \
    --strict-mcp-config --no-session-persistence --output-format json \
    --setting-sources project,local --disable-slash-commands < "$prompt"
```

Two throwaway sessions confirm the model and zero tools. In the first, the
client still fetches a list of connectors. The second adds the connector switch
above and the debug log confirms it takes effect. We see no user instructions,
rules, auto-memory, user startup hooks, user plugins or user skills in the
writer context. The default system prompt remains. The client lists bundled
skills and runs built-in startup hooks. Neither probe reports seeing skill
instructions, hook text or MCP servers.

`sample.sh` checks the model for each answer and saves the final text exactly,
even if empty. Full JSON stays local. A usage limit pauses the run at that slot.
No repairs or second tries for bad answers.

## Checking

`make.py` pairs each usable answer with its frozen body. Couplet `a6f32ea`
checks one crate at a time, with caching off and no other builds running.
The limit is ten minutes. Each timeout gets one retry alone. We report both
attempts and check the execution logs for local RattleTheorem actions and cache hits.

ONE-LINER needs a uniqueness proof checked by AnTT. COUPLET needs a confirmed
lemma and two witness bodies verified by Rattle. We count unusable answers,
build failures, timeouts and other DRAFTs separately. We also compare each
contract with its description by hand.
