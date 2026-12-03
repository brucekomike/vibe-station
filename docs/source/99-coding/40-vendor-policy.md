# vendored repos and site config

one checkout per tool, reached from every workspace's `vendor/` by symlink; site-specific data
lives in a hidden config tree **outside any repo**; the tool repos stay generic and publishable.
this page is the policy that keeps those three promises from breaking each other.

## the layout pattern

```text
<workspace>/
├── <category>/<tool>/        # the one real checkout (a git repo)
└── vendor/
    ├── <tool> -> ../../<category>/<tool>
    ├── <tool>.bak/           # retired checkout, kept until the owner says otherwise
    ├── .nodes/               # shared site tree: config, per-host confs, tool overlays
    ├── .zz-backups/          # snapshot store — never committed anywhere
    └── AGENTS.md             # subtree routines for agents
```

symlink safety rules, all measured the hard way:

- **checkout-level links are safe; script-level links are not.** a script that derives its root
  from `dirname "$0"` sees the link's directory, not the repo — expose scripts on `PATH` only
  after converting them to `readlink -f` resolution.
- a relative link resolves against **the link's own directory** — count the levels from there,
  not from the workspace root.
- **linked worktrees pin the main checkout by absolute path.** renaming a checkout breaks every
  attached worktree until `git worktree repair` rewrites the pins; never delete a `.bak` tree
  that still has live worktrees.
- retiring a checkout is a sequence, not an `rm`: move the store, repoint scheduled jobs at the
  surviving checkout, repair or remove the worktree pins, rename to `.bak` — only then consider
  deletion, and only with the owner's word.

## config, not code

site-specific facts never enter the tool repo:

| kind | where it lives |
| --- | --- |
| host configs / group definitions | `.nodes/<group>/<host>.conf` |
| runtime config (keys, proxies, users) | `.nodes/config.sh`, mode 600 |
| tool overlays (e.g. volume exclusions, benign-denial rules) | `.nodes/.<overlay>` files the tool reads at run time |
| ssh aliases / host lists | a private fleet-config repo |
| snapshots | `.zz-backups/` |
| operational reports / fleet records | private repos — never the public tool repo |

the tool ships **generic mechanisms** and applies the union of its shipped rules with the
conf-tree overlays. need a site behavior the tool does not express? add it to the config tree,
or propose a generic mechanism upstream with tests — never fork the code locally for one fleet.

a fresh clone bootstraps the site tree and the in-repo config symlink automatically; a legacy
real config file inside a checkout is migrated into the site tree (values preserved) and
replaced by the link. the repo tracks only the symlink pointer, never config contents.

## public-repo hygiene

- tool repos may be public: no hostnames, IPs, ssh aliases, key paths or account names —
  comments and examples use placeholders.
- before pushing: an identifier scan plus a sanitizer over **diff and history**, and the
  hermetic test suites green. a report that names real hosts belongs in a private repo even
  when the code around it is generic.

## subtree routines (AGENTS.md)

each vendor subtree documents its own rules in `AGENTS.md`: what belongs there, don't-touch
trees, config-vs-code constraints, scanner exclusions that are by design. agent skills read
these files before proposing actions — they **constrain proposals but never grant approval**.
workspace scanners skip `vendor/` deliberately (plain `find` does not follow symlinks), so a
symlinked repo's absence from an inventory is not a coverage gap; measure it directly with
`git -C` when needed.

## inspect and prove

```bash
readlink -f vendor/<tool>/conf            # must land in the site tree, not the checkout
git -C vendor/<tool> status --short       # git follows checkout-level symlinks fine
bash vendor/<tool>/tests/run.sh </dev/null  # hermetic suites; gate on the runner's exit code
```
