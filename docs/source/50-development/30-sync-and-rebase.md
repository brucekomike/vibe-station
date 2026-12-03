# sync, merge, rebase

the remote moved. this is the point where "just pull" starts costing people branches, so the rules
below are ordered by how much they can destroy.

## 1. find out before you touch anything

run the check in [is it pushed?](20-is-it-pushed.md) first — `git fetch`, then the counts. `git pull`
fetches *and* integrates in one step, which means it decides the question you have not asked yet. on a
shared or agent-managed checkout, keep the two apart:

```bash
git fetch origin
git log --oneline HEAD..origin/main      # what you lack
git log --oneline origin/main..HEAD      # what they lack
git diff --stat HEAD...origin/main       # files the two sides disagree about
```

this matters here specifically because pushing `main` is a publish action: `.github/workflows/build.yml`
triggers on `push` to `main` with `paths: docs/**`, so a docs commit landing on `main` rebuilds and
republishes github pages.

## 2. merge or rebase — what each actually costs

| | `git merge origin/main` | `git rebase origin/main` |
| --- | --- | --- |
| your commits | unchanged SHAs | **new SHAs** for every replayed commit |
| history | keeps both lines plus a merge commit | linear, your work sits on top |
| safe after you pushed? | yes | no — see rule 4 |
| conflicts | one session, both sides visible | one session per replayed commit |

both reach the same tree. the difference is identity: a rebase deletes the commits other people may
already have built on.

for the local-only case, rebasing your own unpushed work onto current `main` is the cleaner history
and the usual habit on this station. before you report test or CI results for a long-lived branch,
rebase onto the current base and **re-measure every gate** — a branch that passed against a two-day-old
`main` has not been tested against `main`.

`git pull` inherits whichever of these you configure. neither is set on this machine:

```bash
git config --get pull.rebase   # exit 1 — unset, so git's default (merge) applies
```

if you want a pull that can never invent a merge commit or rewrite anything, ask for it per-command
rather than in config:

```bash
git pull --ff-only    # refuses and exits non-zero instead of diverging
```

`--ff-only`, `--ff` and `--no-ff` are all documented in `git pull --help` on 2.55.0.

## 3. syncing a fork from upstream

github has a subcommand for it. `gh repo sync --help` states that it updates the destination's
matching branch from the source's default branch "so they are equal", using a fast-forward, "except
when the `--force` flag is specified, then the two branches will be synced using a hard reset" — and
that the source defaults to **the parent of the destination repository**:

```bash
gh repo sync                      # local repo's default branch from its parent
gh repo sync --branch v1          # a specific branch
gh repo sync -s upstream/repo     # an explicit source
```

````{warning}
`gh repo sync` writes to the **remote** — the plain form can fast-forward your published default
branch, and `--force` hard-resets it, which drops commits on the destination that are not in the
source. it is not a local operation with a local undo.
````

there is no `glab repo sync`: the subcommands of `glab repo` in 1.53.0 are `archive`, `clone`,
`contributors`, `create`, `delete`, `fork`, `list`, `mirror`, `search`, `transfer`, `view`. on
gitlab the sync is ordinary git, so the fetch-then-decide rule above applies unchanged:

```bash
git remote add upstream https://gitlab.motewiki.cn/org/project.git   # once
git fetch upstream
git rebase upstream/main        # or: git merge upstream/main
git push origin my-feature
```

`glab repo fork --remote=true` is the flag that adds the remote for you when creating the fork;
without it you are back to wiring remotes by hand, as in [creating a repo](10-new-repo.md).

for an open merge request, `glab mr rebase` rebases the **source branch against its target branch
server-side** — i.e. it rewrites a branch that is published and under review. it exists to clear a
"cannot merge" state, so use it on your own MR, not one you are merely reviewing.

## 4. never force-push a branch someone else may have used

`git push --force` to a shared branch deletes their checkpoint from the remote, and their next pull
reports a confusing divergence rather than an error. the replacement is usually not a flag but a
different ref — publishing a sibling costs nothing and rewrites nobody:

```bash
git push origin HEAD:refs/heads/brucekomike/coding-docs-v2
```

if a branch is unambiguously yours and you must rewrite it, use the lease rather than the blunt
force, and rehearse it first. both of these are documented in `git push --help` on git 2.55.0:

```bash
git push --dry-run --force-with-lease origin my-feature
git push --force-with-lease --force-if-includes origin my-feature
```

`--force-with-lease` fails if the remote ref moved since your last fetch, so it refuses to clobber a
push you never saw. `--force-if-includes` tightens that further by requiring your knowledge of the
remote to actually include its current tip — the lease alone is satisfied by a stale-but-uncontested
fetch, which is exactly how a lease gets defeated in practice.
