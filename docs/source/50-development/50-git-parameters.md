# git parameters — config, ignore and attributes baselines

the small set of git parameters every repository on these stations should agree on, plus the
common `.gitignore` and the `.gitattributes` that keeps Windows checkouts sane. installation
of git itself is in the setup half ([ubuntu](../00-ubuntu/40-git-cli.md),
[windows](../10-windows/40-git-cli.md)); forge authentication is in
[repo access](../80-tooling/10-repo-access.md). this page is what to set *after* git exists.

## recommended parameters

measured on the ubuntu station: none of these are set globally today — apply them per repo,
or globally once you want the convention everywhere.

| parameter | value | why |
| --- | --- | --- |
| `init.defaultBranch` | `main` | matches the forges and every page in this section; avoids the `master`/`main` mismatch on first push |
| `pull.rebase` | `true` (or keep the `--ff-only` habit) | no surprise merge commits on sync; the decision tree is in [sync, merge, rebase](30-sync-and-rebase.md) |
| `core.quotepath` | `false` | CJK filenames render readably in `status`/`log` instead of octal escapes |
| `core.autocrlf` | `input` on linux/macos | check in LF, check out as-is; on windows the system gitconfig sets `true` — the repo's `.gitattributes` wins over it (see below) |
| credential helpers | per forge host | scoped `credential.https://<host>.helper` entries, never `.netrc` duplication — [repo access](../80-tooling/10-repo-access.md) |

```bash
git config --global init.defaultBranch main
git config --global core.quotepath false
git config --global pull.rebase true
```

**agent-shell caveat:** `git commit` run through an agent's shell tool can get a
`Co-authored-by` trailer appended at the command layer — no repo hook, template or config
involved, and `--amend` re-adds it. When a brief requires unsigned commits, `git commit-tree`
plus `git update-ref` is the unaffected path; verify the message bytes afterwards, not the
command's exit code.

## common .gitignore baseline

the template repo's minimal cross-platform ignore set — build output, archives, virtualenvs,
python cache, and macos metadata:

```{literalinclude} ../../../src/common/gitignore
:language: text
```

`**/` prefixes match at any depth, so nested checkouts and monorepo subfolders inherit the
same rules. add project-specific entries below this baseline, never instead of it.

**symlink gotcha:** a symlink pointing at a directory is stored and reported by git as a
*file* — `name/` in `.gitignore` does not match it, and `git check-ignore name/` aborts with
`pathspec … is beyond a symbolic link`. write the **bare name** (no trailing slash) for
symlinked checkouts, and verify with `git check-ignore -v <name>`.

## .gitattributes for windows interop

```{literalinclude} ../../../src/common/gitattributes
:language: text
```

- `* text=auto` lets git detect text files and normalize them to LF **in the repository**,
  whatever the checkout platform — the check-in side is always normalized.
- `*.bat text eol=crlf` forces windows batch files to check out with CRLF, which `cmd.exe`
  needs.
- an explicit attribute **wins over `core.autocrlf`**, so this two-line file makes the
  windows system setting (`true`, machine-wide) irrelevant for repos that carry it. the
  measured interaction is documented in [windows git clis](../10-windows/40-git-cli.md).

ship both files in every new repo (the [creating a repo](10-new-repo.md) checklist is the
place to do it); for an existing repo, adding `.gitattributes` renormalizes on the next
checkout — commit the renormalization separately (`git add --renormalize .`) so the diff is
reviewable.

## inspect versions and paths

```bash
git config --list --show-origin | grep -iE 'autocrlf|quotepath|defaultbranch|pull\.|credential'
git check-ignore -v <path>          # which ignore rule matches, from which file
git ls-files --eol | head           # per-file index/checkout line endings
```
