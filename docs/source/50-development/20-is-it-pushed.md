# is it pushed?

`git status` cannot answer this question, and the reason is structural rather than a matter of
degree: it compares your branch against the **remote-tracking ref** stored under
`.git/refs/remotes/`, which is a local file describing what the remote looked like the last time
something fetched. if nothing has fetched, the comparison is against a fiction.

the same trap has a second, quieter shape. when the current branch has **no upstream at all**,
`git status` does not warn you — it simply omits the subject. measured on this very checkout:

```text
On branch brucekomike/coding-docs
nothing to commit, working tree clean
```

that is a branch with commits that exist on exactly one machine, reported as *clean*. `git status
-sb` is even terser about it:

```text
## brucekomike/coding-docs
```

a tracked branch with a stale remote prints `## main [behind 2]`; an untracked branch prints a
bare branch name and nothing else. silence is the failure mode, not a lie.

## the three-command check

```bash
git fetch origin
git rev-list --left-right --count origin/main...HEAD
git branch -r --contains HEAD
```

the middle command prints two integers separated by a **tab**. the left side counts commits
reachable from `origin/main` that you do not have; the right side counts commits you have that the
remote does not:

| output | meaning | action |
| --- | --- | --- |
| `0	0` | the remote has everything here, and here has everything there | nothing |
| `0	3` | three commits are **only local** | push |
| `2	0` | you are **behind**; the remote moved | see [sync, merge, rebase](30-sync-and-rebase.md) |
| `2	3` | diverged | reconcile before pushing; a plain push is rejected |

````{warning}
the `...` is three dots, not two. `origin/main..HEAD` is a *range* and prints only the right-hand
side, so the count you read off it looks like `0 3` even when you are forty commits behind.
the asymmetry is silent — verify with the tab, not the vibe.
````

the third command is the one that survives the case the count cannot: it lists every remote branch
that literally contains your current commit.

```text
  origin/HEAD -> origin/main
  origin/main
```

if it prints **nothing**, `HEAD` is on no branch of no remote. that is the strongest available
"not pushed" signal, and unlike the count it does not care which local branch name you happen to be
standing on, or whether a remote branch of that name exists.

## every branch at once

`git branch -vv` prints upstream and divergence for all local branches:

```text
* brucekomike/coding-docs b142491 record the windows line-ending, wsl and clean-build facts
+ main                    1caba9f (/…/vibe-station) [origin/main: behind 2] extract cross-platform repo access
```

the leading `+` means that branch is checked out in **another worktree** of the same repository — a
stale `main` in the primary checkout is normal here and is not a bug. to machine-read the same facts
without the column layout:

```bash
git for-each-ref --format='%(refname:short) -> upstream=%(upstream:short) track=%(upstream:track)' refs/heads
```

```text
brucekomike/coding-docs -> upstream= track=
main -> upstream=origin/main track=[behind 2]
```

an empty `upstream=` is the unbacked-up case. fix it with either of:

```bash
git push -u origin brucekomike/coding-docs      # publish and track in one step
git branch --set-upstream-to=origin/main main   # attach tracking to an existing remote branch
```

## proof that does not touch your own refs

`git fetch` is the honest way to compare, but it rewrites the remote-tracking refs as a side effect.
when you want the remote's state without changing anything locally — while reviewing someone else's
checkout, or an Orca worktree you do not own — ask the remote directly:

```bash
git rev-parse HEAD
git ls-remote origin main
```

```text
b14249113f15dfbf34a276deef4dc0d507b99546
b14249113f15dfbf34a276deef4dc0d507b99546	refs/heads/main
```

`ls-remote` talks to the server and reads nothing in `.git`. the forge API is a third opinion, and
the useful one when the branch is protected or the default branch has been renamed under you:

```bash
gh api repos/brucekomike/vibe-station/commits/main --jq .sha
GITLAB_HOST=gitlab.ossmedia.cn glab api projects/:id/repository/branches/main --jq .commit.id
```

````{note}
an API call proves what the *server* holds. `gh auth status` and `glab auth status` read the local
credential store and succeed offline, so they prove a token exists, not that the forge is reachable
— see the warning in [repo access](../80-tooling/10-repo-access.md).
````

## no remote is not the same as up to date

a repository can be perfectly healthy and still exist in one copy. some trees are deliberately
local-only, and for those every check above reports "untracked", which is accurate but must not be
misread as "in sync". if losing the disk would lose the work, the repo needs a second home:

```bash
git remote add backup https://github.com/brucekomike/vibe-station.git
git push --all backup && git push --tags backup
```

or, for a gitlab-resident project, `glab repo mirror` does the same job server-side without your
machine being the transport.

for the push-side rules — what may be rewritten, and what to do instead of `--force` — see
[sync, merge, rebase](30-sync-and-rebase.md).
