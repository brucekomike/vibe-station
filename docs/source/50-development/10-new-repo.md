# creating a repo — and actually wiring its remote

a project and a remote are two separate facts. `glab repo create` and `gh repo create` make the
*project* on the forge; whether your existing directory learns about it is a different question,
and the two CLIs answer it differently. check which remote you are about to push to before you
push, not after.

## which forge

| what the repo is | forge | command shape |
| --- | --- | --- |
| personal work, the thing you want published | github | `gh repo create …` |
| a test, a private experiment, an internal service | self-hosted gitlab | `GITLAB_HOST=<host> glab repo create …` |

there is no host flag on `glab repo create` — the instance comes from `GITLAB_HOST`, or from the
`host:` key in `~/.config/glab-cli/config.yml` if the variable is unset. the per-host wrappers in
`~/.bashrc` (`glmw`, `gloss`, `glaicc`, `gllif`) are one-line shims over exactly that variable, and
they are **shell functions, not binaries**, so a non-interactive shell cannot see them:

```bash
type glmw          # prints nothing from a script, a cron job or an agent tool shell
bash -ic 'type glmw'   # interactive shell: glmw is a function
```

````{warning}
`type glmw` printing nothing is **not** evidence the wrapper is missing — it is evidence only that
this shell did not source `~/.bashrc`. write the expansion, never the function name, in anything
that has to survive outside a terminal:

```bash
GITLAB_HOST=gitlab.motewiki.cn glab repo create my-project
```

`source ~/.bashrc` is not a workaround; the file returns early behind its own interactivity guard.
````

## what each CLI admits to doing

read off `--help` on 2026-11-29, not from memory.

### glab 1.53.0 — `glab repo create [path]`

| flag | help text, abridged |
| --- | --- |
| `-g, --group` | namespace or group; defaults to the current user's namespace |
| `-n, --name` | name of the new project |
| `-d, --description` | description |
| `-p, --private` / `-P, --public` / `--internal` | visibility — the help marks **`--internal` as the default** |
| `--readme` | initialize the project with `README.md` |
| `--defaultBranch` | **`master`** — "Defaults to master if not provided" |
| `--remoteName` | "Remote name for the Git repository you're in" (default `origin`) |
| `--tag` | repeatable tag list |

two traps are visible in that table without running anything. the default branch is `master`, so a
project created this way and a local tree on `main` will not line up until you say which name wins.
and visibility defaults to *internal* — visible to any authenticated user of that instance, not to
you alone. pass `-p` explicitly for a private repo.

````{note}
`--remoteName` promises a remote for "the Git repository you're in", but on this station the
observed result of `glab repo create` was a project with the local clone left **unwired** —
`git remote -v` still empty. the flag's existence in the help text was confirmed today; the
behaviour was not re-tested, because creating a project is a write to a shared server. do not
assume either way: run `git remote -v` after creating, and add the remote yourself when it is
missing. that one command costs nothing and closes the whole question.
````

### gh 2.102.0 — `gh repo create [<name>]`

`gh` does carry the wiring flags, and its own examples use them:

```bash
gh repo create my-project --private --source=. --remote=upstream
```

| flag | help text, abridged |
| --- | --- |
| `-s, --source` | path to a local repository to use as source |
| `-r, --remote` | remote name for the new repository |
| `--push` | push local commits to the new repository |
| `-c, --clone` | clone the new repository into the current directory |
| `--public` / `--private` / `--internal` | required, one of them, for a non-interactive create |
| `--add-readme`, `--gitignore`, `--license`, `--template` | content at creation |

the help states that the repository "is created with the configured repository default branch", so
unlike glab it follows the account setting rather than hard-coding `master`.

## the sequence that cannot lie

```bash
# 1. create the project on the chosen forge
gh repo create vibe-station --public --description "tool chains of the vibe station"

# 2. point the local tree at it — do this yourself unless git remote -v already shows it
git remote get-url origin 2>/dev/null || \
  git remote add origin https://github.com/brucekomike/vibe-station.git

# 3. push and record the tracking branch in one step
git push -u origin main

# 4. prove it landed by comparing SHAs, not by reading the push output
git rev-parse HEAD
git ls-remote origin main
```

````{warning}
step 4 compares the remote's SHA — from `git ls-remote`, or from the forge API as in
[is it pushed?](20-is-it-pushed.md) — against `git rev-parse HEAD`, and the two must match
character for character as full 40-character objects. on an unborn branch — a fresh `git init`
with no commit yet — `git rev-parse HEAD` prints the literal string `HEAD` instead of failing, so
any comparison built on it silently passes or fails for the wrong reason. commit first, or guard
with `git rev-parse --verify HEAD`.
````

Once the branch is published, opening the merge request is ordinary repo-scoped `gh pr create` /
`glab mr create`; the host-selection rules for those are in
[repo access](../80-tooling/10-repo-access.md), and what to do when the target branch has moved
under you is in [sync, merge, rebase](30-sync-and-rebase.md).
