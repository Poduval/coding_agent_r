---
name: agent-security-review
description: Review changes to this coding agent for safety, covering file sandbox escapes, secret leakage to the LLM provider, shell execution, approval prompts, and prompt injection. Use before merging anything that touches tools.R, agent.R, run_command, safe_path, or adds a tool that writes, deletes, runs code, or uses the network.
---

# Security review for the coding agent

Framework from Hadley Wickham's posts on agent security (2026): a **dangerous operation** is one that is expensive, slow, or impossible to undo: deleting untracked files, spending money, sending email, revealing secrets/PII. Protections, weakest to strongest: ask permission (becomes "security theatre" if prompts are frequent), sandbox the process (OS-level), have a second LLM review failures. This repo implements narrow tools plus approval; treat everything else as an open gap. See `docs/HANDBOOK.md` section "Security".

## Checklist

**Data leaving the machine.** Everything a tool returns is sent to a third-party API.
- [ ] No tool can return `.Renviron`, `.env*`, `.Rhistory`, `.RData`, `.git/`, `.Rproj.user/` content (`is_sensitive()`), including via search, glob, list, git diff/status, or error messages.
- [ ] No tool follows a symlink out of the project (`walk_files()`, `resolve_path()`).

**Path handling.**
- [ ] Every path argument goes through `safe_path()` before use.
- [ ] Paths that do not exist yet (new files) cannot smuggle `..` past the check.
- [ ] Case-insensitive filesystems (macOS, Windows): `.RENVIRON` must be blocked like `.Renviron` (`is_sensitive()` ignores case).

**Execution.**
- [ ] No shell string is built from model-supplied text except in `run_command`, which requires `confirm_command()`.
- [ ] Commands that run unattended use `system2()` with `shQuote()`d fixed arguments.
- [ ] Timeouts and output limits apply.
- [ ] `confirm_command()` fails closed (refuses when not interactive).

**Approval and limits.**
- [ ] New non-read-only tools need approval or are confined to the project and reversible (git).
- [ ] The tool-call budget (`make_tool_guard`) still applies to the new tool.

**Prompt injection ("lethal trifecta": private data + untrusted content + a way to exfiltrate).** Files, git logs, command output and web pages can contain instructions aimed at the model.
- [ ] Any tool that fetches web content or sends data out (network, email, GitHub) is a separate, explicitly approved capability.
- [ ] Tool output is never treated as instructions by the harness.

**Residual risks to state honestly.** An approved `run_command` is unsandboxed; users approve by habit; `safe_path()` is a name/prefix check, not an OS sandbox. If a change makes any of these worse, say so in the review.

## Output

List findings by severity with a concrete failing scenario each (input, expected, actual), then the checklist items you could not verify.
