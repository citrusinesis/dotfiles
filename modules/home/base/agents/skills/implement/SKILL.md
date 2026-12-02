---
name: implement
description: Implement an approved spec by orchestrating Codex, Gemini (Antigravity), and Claude agents, then review the result. Use when executing a spec file under docs/specs/ or running /implement.
argument-hint: "<path to spec file> [--agent codex|gemini|claude|<profile>]"
---

# Implement

Implement a spec by orchestrating Codex, Gemini (`antigravity`), and Claude agents, then review the result.

Optional arguments: `<path to spec file> [--agent codex|gemini|claude|<profile>]`.

By default (when `--agent` is omitted), you choose the best available agent per task (or task group) based on the task's shape and the configured profiles.
Pass `--agent <codex|gemini|claude|<profile>>` to force a specific provider or profile for all tasks with no fallback.

Agents run through one of two executors, picked in step 1:
- **Paseo**: Paseo MCP tools (`list_profiles`, `list_providers`, `create_agent`, etc.) are available in this session. Agents run as Paseo agents and appear in the Paseo apps.
- **Direct**: anywhere else. Agents run as native subagents or non-interactive CLI invocations (`codex exec`, `agy -p`, `claude -p`).

Everything outside step 2 is shared by both executors.

## Dispatch Strategy

You are the orchestrator — read the spec, decide how to split and assign work, pick the right agent for each task, coordinate execution, handle merges, and review the result.

Some valid shapes:
- Run everything sequentially in one agent session
- Fan out independent tasks into separate worktrees in parallel
- Group tasks that touch the same module together and run the rest independently
- Run foundational tasks first to unblock downstream tasks, then fan out in parallel
- Mix providers across tasks when different tasks suit different strengths (for example, Codex for systems/backend implementation, Gemini for UI/frontend or broad-context work, Claude for nuanced refactoring or architecture-sensitive changes)

State your dispatch plan — including which tasks run in parallel and which provider/profile you picked for each — briefly before executing.

## Task Prompt

Give every worker this prompt, whichever executor runs it:

```
Read <spec-path> and implement <specific task(s)> only.

You are running non-interactively for an orchestrator. This worker contract overrides interactive rules (chat, design collaboration); do not ask questions or wait for confirmation. If the task is blocked or ambiguous, stop and report why. You are authorized to commit per the /implement workflow; never push and never add Co-Authored-By trailers.

1. Implement the change
2. Run the L1 verification command from the spec
3. If it passes, commit with `git -c gpg.program=gpg-nopinentry commit` using a short conventional commit message
4. Check off the task in the spec file and commit that too with `git -c gpg.program=gpg-nopinentry commit`

Report any skipped steps and why.
```

## Workflow

### 1. Parse arguments and pick the executor

Extract the spec file path and optional `--agent` override from the user's request.

Read the spec file. Confirm it exists and has at least one unchecked task; if none remain, say so and stop.

Pick the executor: **Paseo** if the Paseo MCP tools (`list_providers`, `create_agent`) are available in this session, otherwise **Direct**. State which executor you picked.

Decide sequential, fan-out, or grouped execution.
For fan-out or grouped work, name each branch `implement/<spec-slug>-<task-id>`, where `<spec-slug>` is the spec file name without its date prefix and extension.

### 2. Run the agents

Follow only the section for the executor picked in step 1.

#### Paseo executor

Discover available profiles and providers first:
- Call `list_profiles` and `list_providers`.
- Map shorthand `--agent` values: `gemini` maps to provider `antigravity`; `codex` maps to `codex`; `claude` maps to `claude`.

For each task (or group), resolve the launch configuration:
1. **Pick a profile or provider**:
   - If `--agent` names a configured profile, use that profile (no fallback if unavailable).
   - If `--agent` names a provider, pick a configured profile for that provider whose `notes` fit implementation; if none exists, use that provider directly (no fallback if the provider is unavailable).
   - If `--agent` was omitted, pick the best available provider/profile for that task based on the task's shape and profile `notes`. If a chosen provider is unavailable, fall back to another available provider and report the fallback.
2. **Resolve the model** (Paseo `create_agent` requires `provider/model`):
   - If the selected profile sets `model`, use `<provider>/<model>`.
   - Otherwise, call `list_models` for that provider (once per provider) and pick a current, high-capability model that fits the task. For `antigravity`, prefer `gemini-*` models over non-Gemini models unless the user asked otherwise.
3. **Resolve a safe `modeId`**:
   - If the selected profile sets `modeId`, use it.
   - Otherwise, call `inspect_provider` (once per provider) and explicitly pass a safe mode:
     - `antigravity`: `"auto"` (do not let `antigravity` default to `full-access`)
     - `codex`: `"auto-review"`
     - `claude`: `"auto"`
   - Never omit `modeId` when a provider has modes; omitting it can inherit `bypassPermissions` or a wider default mode.

For fan-out or grouped work, create a worktree workspace per task (or group) with `create_workspace`:
- `isolation: "worktree"`, `mode: "branch-off"`, `branchName: "implement/<spec-slug>-<task-id>"`.
- `baseBranch`: the current local branch. Paseo otherwise bases new worktrees on the upstream, which lacks unpushed commits such as the spec itself.

Start each agent with `create_agent`:
- `provider: "<provider>/<model>"`
- `settings`: include `modeId`, plus `thinkingOptionId` and `features` (from the profile's `featureValues`) when set.
- `title: "<task-id>: <short summary>"`, `initialPrompt`: the task prompt above.
- `workspaceId`: the task's workspace; omit it for sequential work so the agent runs in your own workspace.

Wait for the finish notifications instead of polling.
When an agent needs permission, inspect it with `list_pending_permissions`: approve requests that stay within its task with `respond_to_permission`, deny the rest and report them.
When an agent errors, report it and leave the other agents running.

#### Direct executor

Check readiness only for the providers you plan to use:
- **Codex**: if your session has the Codex companion (`/codex:setup`), follow the Codex Execution rule; otherwise check `command -v codex`.
- **Gemini (`antigravity`)**: check `command -v agy`.
- **Claude**: always available as a native subagent inside Claude Code; outside Claude Code, check `command -v claude`.

If a chosen provider is missing or unauthenticated and `--agent` was not forced, fall back to another ready provider and report the fallback.
A Codex *sandbox* failure is not a fallback trigger — Codex still runs unsandboxed per the sandbox probe below.

For fan-out or grouped work, create a worktree per task (or group) on its own branch:

```bash
git worktree add -b implement/<spec-slug>-<task-id> .worktrees/<task-id> HEAD
```

Invoke each worker in its worktree (or project root if sequential) with the task prompt, running parallel tasks concurrently and waiting for all to complete:
- **Codex**: follow the Codex Execution rule if loaded; otherwise probe `codex sandbox -- true >/dev/null 2>&1` and run `codex exec -C <workdir> -s workspace-write "<prompt>"` (or `-s danger-full-access` if the probe fails).
- **Gemini (`antigravity`)**: if you are running inside Antigravity and the task is sequential (no worktree), you may use a native subagent; for worktree-isolated tasks or outside Antigravity, always run non-interactively in the target directory with `auto` mode:
  ```bash
  (cd <workdir> && agy -p --mode auto "<prompt>")
  ```
- **Claude**: inside Claude Code, spawn a native subagent with `Working directory: <workdir>` followed by the task prompt; outside Claude Code, run:
  ```bash
  (cd <workdir> && claude -p --permission-mode auto "<prompt>")
  ```

### 3. Merge branches (if parallel)

After all agents complete, merge each task branch back into the current branch:

```bash
git -c gpg.program=gpg-nopinentry merge implement/<spec-slug>-<task-id>
```

Resolve any merge conflicts directly — do not stop to ask the user.

Then remove each worktree: `archive_workspace` for the Paseo executor, `git worktree remove .worktrees/<task-id>` for the Direct executor.
Delete each merged task branch with `git branch -d implement/<spec-slug>-<task-id>`; `archive_workspace` removes only the worktree directory and leaves the branch behind.

### 4. Run L3 verification and review the diff

If the spec defines an `L3 (final)` verification command, run it now against the integrated tree and record the result.

Run:

```bash
git log --oneline -10
git diff HEAD~<n>  # n = number of commits made
```

Review the diff and report:
- Which executor, provider, and model ran each task, and any fallback
- What was implemented
- L3 verification result (pass/fail or skipped if the spec has no L3 command)
- Any issues found (bugs, missing tests, style problems, anything unexpected)
- Severity: critical / should-fix / minor / looks good
- Any merge conflicts that were resolved and how

Keep the review concise.
Do not auto-fix — the user decides what to do next.

## Notes

- If an agent fails to start or exits with an error, report it clearly.
- If the spec has no unchecked tasks, say so and stop.
- Remove worktrees even on failure: Paseo workspaces with `archive_workspace`, `.worktrees/` with `git worktree remove`.
