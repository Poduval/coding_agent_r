---
name: ellmer-agent-patterns
description: Reference for building agents with the ellmer R package: tool() signatures across versions, approval hooks (on_tool_request, tool_reject), annotations, token/cost tracking, tool modes, and related Posit packages (btw, mcptools, shinychat). Use when editing agent.R/chat.R, upgrading ellmer, or adding agent features such as approvals, cost limits, or MCP.
---

# ellmer agent patterns

Verified against ellmer's documentation (site showed 0.5.2) and the local install (0.2.1, December 2026). Re-check `packageVersion("ellmer")` before relying on newer APIs.

## tool() signature changed in 0.3.0

- Old (<= 0.2.x, installed here): `tool(.fun, .description, ..., .name, .convert, .annotations)`, with arguments passed as named `type_*()` in `...`. Without `.name`, tools get names like `tool_001`. Always set `.name`.
- New (>= 0.3.0): `tool(fun, description, arguments = list(...), name, convert, annotations)`.
- `make_tool()` in `agent.R` handles both. Keep it working on 0.2.1 until the user upgrades.
- 0.5.0 deprecates tools that return data frames or lists; return a string/atomic vector/JSON string/`Content`.

## Approval and rejection

- `chat$on_tool_request(function(request) ...)`: callback takes exactly one argument, `request`, with `request@name` and `request@arguments`. Available since 0.2.0. It returns a function that removes the callback.
- `ellmer::tool_reject(reason)` inside that callback (or inside the tool) stops the call; the model receives the reason. Used by `make_tool_guard()` for the call budget.
- `chat$on_tool_result(function(result) ...)` observes results.
- Ellmer has no built-in max-rounds setting; budget in a callback.
- `tool_annotations()` (`read_only_hint`, `destructive_hint`, `idempotent_hint`, `open_world_hint`, `title`) are hints from MCP and are not enforced. The docs' example uses `annotations =`; the argument is `.annotations` in the old signature.

## Cost, tokens, hooks

- `chat$get_cost()` (cumulative; `include = "last"` in newer versions), `chat$get_tokens()`.
- 0.5.0 adds `chat$token_count()` (estimate before sending), `chat$on_request_start()` / `on_request_end()` (around every model request, including each tool-loop round), `chat$get_rounds()`, and `tool_context()` (a tool can read its own request and the history).
- 0.4.1 emits OpenTelemetry spans per tool call (`execute_tool <tool>`).
- `tool_mode = "sequential"` (interactive) vs `"concurrent"` (default) applies to `chat_async()`/`stream_async()`.
- `type_ignore()` (0.4.0): an argument the model must not supply.

## Related packages (Posit)

- **btw**: tool groups for files, git, docs, packages, sessions; `btw_client()`/`btw_tools()` give an ellmer chat/tool list; `btw.md`/`AGENTS.md` project context; custom agents in `.btw/agents/*.md`; skills.
- **mcptools**: serve R tools over MCP and consume MCP servers as ellmer tools.
- **shinychat**: chat UI for Shiny, for a GUI front-end.
- **chatlas**: the Python sibling of ellmer.

## Gotchas

- Sourcing a file that calls `chat$chat()` calls the live API. Keep examples commented out.
- `chat_groq()` only needs `GROQ_API_KEY` to be set to construct, not to be valid; tests use a dummy key.
- Warnings like "replacing previous import ‘S7:::=’" on ellmer 0.2.1 are harmless.
