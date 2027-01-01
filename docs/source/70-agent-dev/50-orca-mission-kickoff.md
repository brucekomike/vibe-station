# Orca mission kickoff and multi-repo worker orchestration

This page records the workflow used to run a multi-repo implementation mission on the Apple Silicon
workstation with **Orca workers** as the implementers and the coordinator only planning, supervising,
integrating, and reporting. It is the practical companion to the `mission-kickoff` skill and
[driving a remote station](30-driving-remotely.md).

| tool | version | source | use |
| --- | --- | --- | --- |
| Orca CLI | 1.4.329 | `/Applications/Orca.app/Contents/Resources/bin/orca` | Task graph, worker dispatch, supervision, worktree cleanup |
| `mission-kickoff` skill | local | `~/.agents/skills/mission-kickoff/` | Workspace profile, docs/workspace survey, task plan, integration steps |
| `orchestration` skill | local | `~/.agents/skills/orchestration/` | Orca run/task/worker protocol and completion rules |
| `git-policy` helpers | local | `~/.agents/skills/git-policy/scripts/` | `merge.sh` policy/branch merge integration |
| `kore-deck` | local | `~/.agents/skills/kore-deck/scripts/kore_deck.py` | Optional local Kanban/project mirror of the task DAG |

## Workspace configuration that the workflow reads

- Workspace root on this station: `/Users/brucekomike/Workspace` (a **folder** workspace over many git repos under `qing-audio/`).
- Mission profile: `/Users/brucekomike/Workspace/.config/.mission-kickoff.sh`.
- Git policy: `/Users/brucekomike/Workspace/.config/.git-policy.sh` (existence turns policy on; typical values here are `COMMIT_MODE="auto"`, `MERGE_MODE="auto"`, `PUSH_MODE="ask"`, `SANITIZE_MODE="auto"`).
- Local board/project store: `/Users/brucekomike/Workspace/.local/kore-deck/{kanban.json,projects.json}`.

Never put credentials or tokens in the profile; profiles are mode `600` and outside repositories.

## Task graph first

Create one Run bound to the coordinator session, then create tasks with explicit dependency arrays before
starting any worker:

```bash
ORCA=/Applications/Orca.app/Contents/Resources/bin/orca
$ORCA orchestration run-create --environment local --objective "<mission outcome>" --json
$ORCA orchestration task-create --environment local --run <run_id> --task-title "A01 repo" \
  --spec-file /tmp/specs/A01.md --json
$ORCA orchestration task-create --environment local --run <run_id> --task-title "B01 repo" \
  --spec-file /tmp/specs/B01.md --deps '["<A01_task_id>"]' --json
$ORCA orchestration task-list --environment local --run <run_id> --brief
```

- A task's `--spec-file` is the worker brief: target repo, exact change, acceptance/tests, guardrails
  (no push/force-push/MR, no commits to main, unsigned Conventional Commits, no secrets), and the
  completion command using the worker's Task/Dispatch IDs.
- Dependencies make a dependent `pending` → `ready` only after every dependency is `completed`.
  A **failed/cancelled dependency blocks dependents**: recreate the downstream task with the dependency
  removed rather than editing the old spec silently.
- Keep **one active task per repo** (chain them with deps) so concurrent workers do not edit the same
  files; independent repos can run in parallel.

## Dispatch and verify workers (parallel, max ~4)

In a folder workspace Orca needs a registered repo id; find ids with `ORCA repo list --json`
(`.result.repos`). Register missing repos once:

```bash
$ORCA repo add --environment local --path /Users/brucekomike/Workspace/qing-audio/<repo> --kind git --json
```

Start a worker bound to its task in a **child worktree**:

```bash
$ORCA orchestration worker-start --environment local \
  --task <task_id> --worktree new-child --name <short-name> \
  --repo id:<repo_id> --base-branch main --agent pi --json
```

Important details measured on this station:

- **Use `--base-branch main`.** Default worktree base is `refs/remotes/origin/main`; when local `main`
  is ahead of origin (common here because pushes are `ask`), a new worker otherwise starts from a stale
  tree. If it already started stale, a worker can `git merge main --ff-only` in its branch before editing.
- `--worktree new-child` without `--repo id:...` in a folder workspace adds a duplicate workspace
  instance rather than a git checkout. Always name the repo id.
- A `worker-start` receipt with `state: "ready"` does **not** prove the prompt was delivered. Verify with
  `$ORCA terminal read --environment local --terminal <handle> --screen` (expect working/tool output,
  not an idle prompt) and/or `$ORCA orchestration worker-list --environment local --json`
  (`liveness: live`, `state: dispatched/ready`). If idle, deliver with
  `$ORCA orchestration send --to dispatch:<id> --type dispatch --subject ... --body ...`.
- Do not poll or run watch scripts. After dispatching independent workers, **end the turn**; Orca wakes
  the coordinator with `worker_done` messages. Read them with:
  `$ORCA orchestration check --run <run_id> --terminal <coordinator_terminal_handle>`.
- Preferred agent on this station is `pi` (`--agent pi`). Four workers in parallel was stable; more
  causes contention.
- Keep **WIP time-boxing**: if a feature/test is still not implemented after >5 fix attempts, workers
  document it as WIP (failing test/command, error, attempts, next step) and move on. They must not loop.
- **Real-DAW testing policy:** do not launch/interact with REAPER, Logic, Cubase, Ardour, Pro Tools, or
  live plugin hosts unless the user explicitly approves it in the current task. Use deterministic
  fixtures/mocks and record live-host blockers; never fabricate a live pass.

## Integration: merged, preserved or conflicted

Workers commit on their own branch/worktree and never merge to `main`. Check the merge policy, then
merge from the repo holding `main` through `merge.sh` (never hand-merge):

```bash
~/.agents/skills/git-policy/scripts/merge.sh policy --repo <repo_path>
~/.agents/skills/git-policy/scripts/merge.sh branch <worker_branch> --repo <repo_path>
```

- With `MERGE_MODE="auto"` the helper merges with `--no-ff`, never pushes, never deletes the branch.
  `PUSH_MODE="ask"` still governs any push separately — pushes are not implied by auto-merge.
- If `merge.sh` reports a conflict it **aborts and leaves main unchanged**. Do not resolve silently:
  report the conflicting files to the user and, when approved, dispatch a conflict-resolution worker
  from the worker branch that merges current `main` into it, preserves both feature sets, runs tests,
  and commits on that branch. Then merge the resolution branch with `merge.sh`.
- After a worker has reported and its branch is merged, close and clean:
  ```bash
  $ORCA orchestration worker-release --environment local --dispatch <dispatch_id>
  $ORCA worktree rm --environment local --worktree path:<worktree_path> --delete-branch --json
  ```
  `--delete-branch` only removes the branch when Orca proves it merged; a conflict-preserved branch is
  kept (`branchDeleteOutcome: preserved`). For active/abandoned work use
  `$ORCA orchestration worker-stop --environment local --dispatch <dispatch_id>` first, then
  `task-update --status failed --result cancelled`.

## Mirroring the DAG on the local board (optional)

`kore-deck` uses `<workspace>/.local/kore-deck/` and is read by the Kore desktop app (`K`/`M`). Useful
single-line commands:

```bash
KD=~/.agents/skills/kore-deck/scripts/kore_deck.py
python3 $KD path; python3 $KD boards --json; python3 $KD projects --json
python3 $KD create-project "Qing Audio v0.9.0" --slug qing-audio-v090 --status active
python3 $KD project-link-board qing-audio-v090 qing-audio --default
python3 $KD add qing-audio To-do "[A01] qd-hub: fix entrypoint" "Orca task_id=..." -
python3 $KD move qing-audio <card_id> Doing
python3 $KD done qing-audio <card_id>
```

Keep a `Skipped` stack for cancelled/deferred items and labels such as `integration-blocked` or phase
labels (`v0.9-alpha` …). The board is a mirror, not the source of truth: Orca tasks/statuses and git
history remain authoritative.

## Inspect versions and paths

```bash
/Applications/Orca.app/Contents/Resources/bin/orca --version
/Applications/Orca.app/Contents/Resources/bin/orca repo list --json | head -40
cat /Users/brucekomike/Workspace/.config/.git-policy.sh
python3 ~/.agents/skills/kore-deck/scripts/kore_deck.py path
python3 ~/.agents/skills/kore-deck/scripts/kore_deck.py boards --json
```
