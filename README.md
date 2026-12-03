<!-- start elevator-pitch -->
# vibe-station
the tool chains this station runs on — what is installed, where it lives, how it got there
and how to prove it still works.

two halves: **setups (00–49)** — one section per platform (**ubuntu**, **windows**, **apple
silicon macos / homebrew**, and the intel **macos 14 and 15 / macports** legacy station) — and
**workflows and guidance (50–99)** — development, delivery, agent-driven fleet work,
cross-platform tooling, and the principles and policies that constrain them all.
<!-- end elevator-pitch -->

## layout

setups (00–49):

- `docs/source/00-ubuntu/` — the ubuntu tool chain, one page per layer
- `docs/source/10-windows/` — the windows tool chain, one page per layer
- `docs/source/20-macos/` — Apple Silicon macOS and Homebrew
- `docs/source/21-macos-legacy/` — the macports tool chain, one page per layer

workflows and guidance (50–99):

- `docs/source/50-development/` — the repository lifecycle (creating a repo, proving a push
  landed, syncing a fork) and the native CMake/Qt development workflow
- `docs/source/60-delivery/` — CI/CD, releases, deployment and operations/SRE
- `docs/source/70-agent-dev/` — using all three stations at once, driven by agents, to build
  and test one native-per-platform product; includes the vibe-access run
- `docs/source/80-tooling/` — cross-platform tool workflows (repo access: gh, glab; workflow skills)
- `docs/source/90-guidance/` — development principles and the vendor repo policy
- `src/macos/Brewfile` — the reproducible baseline of Homebrew developer formulae
- `src/macos-legacy/` — the setup scripts the macos pages include with `{literalinclude}`;
  edit scripts here, never inside the markdown
- `src/windows/` — the windows helper scripts and the tool-chain verification pass
- `.agents/skills/` — `workflow-read` and `workflow-doc` agent skills for reading and authoring station toolchains
- `bin/install-skills.sh` / `install.sh` — manual installer for workstation agent skills
- `docs/source/conf.py` — sphinx configuration, edit inside the `## change required` blocks
- `bin/` — build, live-reload and packaging helpers inherited from the template
- `.github/workflows/build.yml` — builds and publishes to github pages on push to `main`

## build locally

```bash
python3 -m venv ~/.venv --system-site-packages   # once
source ~/.venv/bin/activate
pip install -r docs/requirements.txt             # once
make -C docs html                                # output in docs/build/html
```

or with live reload:

```bash
bin/live-docs.sh
```

## adding a platform section

```bash
bin/new-section.sh 01-gentoo
```

then wire `01-gentoo/index` into the `toctree` in `docs/source/index.md`. An unwired page is
reported as orphaned at build time.

## credits

built from [furo-embeded](https://github.com/brucekomike/furo-embeded), a sphinx template with
the furo theme and a github pages workflow.
