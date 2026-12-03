# docs build chain

the docs stack **does** build on this machine, and it builds with the interpreter that is already on
`PATH` — no venv is needed here, which is the main difference from the
[ubuntu station](../00-ubuntu/50-docs-build.md). the second difference is the entry point: there is
no `make`, so `docs/make.bat` is the documented way in.

```bash
command -v sphinx-build; command -v make; echo "make rc=$?"
```

```text
/c/Users/brucekomike/AppData/Local/Programs/Python/Python312/Scripts/sphinx-build
/usr/bin/bash: line 1: make: command not found
make rc=127
```

## python layer

| | | |
| --- | --- | --- |
| interpreter | 3.12.10 | winget `Python.Python.3.12`, `%LOCALAPPDATA%\Programs\Python\Python312\python.exe` |
| launcher | `py -3` | installed machine-wide next to it |
| pip | 25.0.1 | bundled with that interpreter |

```bash
python --version; py -3 --version; python -m pip --version
```

```text
Python 3.12.10
Python 3.12.10
pip 25.0.1 from C:\Users\brucekomike\AppData\Local\Programs\Python\Python312\Lib\site-packages\pip (python 3.12)
```

````{warning}
`python3` is **not** this interpreter — it is the Microsoft Store app-execution alias, and calling it
prints `Python was not found`. see [package acquisition](30-winget.md). every script in this repo
that shells out to `python3` therefore fails here on the first line, before it reaches anything
windows-specific.
````

## what is already importable

`docs/requirements.txt` is ten unpinned names, and this machine already carries all of them
globally — installed for the JUCE-side docs work, not for this repo:

```bash
python -m pip list | grep -iE 'sphinx|furo|myst'
```

```text
furo                          2025.12.19
myst-parser                   5.2.0
Sphinx                        9.1.1
sphinx-autobuild              2025.8.25
sphinx-basic-ng               1.0.0b2
sphinx-copybutton             0.5.2
sphinx_design                 0.8.0
sphinx_inline_tabs            2025.12.21.14
sphinxcontrib-applehelp       2.0.0
sphinxcontrib-devhelp         2.0.0
sphinxcontrib-htmlhelp        2.1.0
sphinxcontrib-jsmath          2.0.0
sphinxcontrib-mermaid         2.1.1
sphinxcontrib-qthelp          2.0.0
sphinxcontrib-serializinghtml 2.0.0
sphinxext-opengraph           0.13.0
```

the last six are Sphinx's own dependencies, not entries in `requirements.txt`.

````{note}
This is **ahead** of the versions recorded on the ubuntu station (`myst-parser` 5.1.0,
`sphinx-design` 0.7.0). Nothing in `conf.py` is version-gated, and the pages built identically from
both, but the requirement file is unpinned, so a fresh `pip install` on any machine resolves whatever
is current and the two hosts will keep drifting. `-W` is what stops that drift turning into a silent
content change — a renamed directive fails the build instead of rendering wrong.
````

## venv

A venv is created and used here for one reason: to prove the isolated path works, since the repo's
own CI and `bin/venv.sh` assume it.

```bash
python -m venv .venv && ls .venv/
```

```text
Include/  Lib/  Scripts/  pyvenv.cfg
```

```bash
./.venv/Scripts/python.exe -m pip install -r docs/requirements.txt
```

The venv then reports the **same** versions as the global install, plus its own newer pip (`26.3`),
and `.venv` is covered by the repo's `**/.venv` ignore rule — so nothing here is gitignored by
accident, and nothing outside the repo is touched.

````{warning}
There is **no** `.venv/bin` and no `bin/activate`:

```bash
ls -d .venv/bin
```

```text
ls: cannot access '.venv/bin': No such file or directory
```

That single layout difference is why `bin/venv.sh` cannot be used from this station. Read literally,
its three steps are:

```bash
VENV_NAME="$HOME/.venv"
python3 -m venv "$VENV_NAME" --system-site-packages
bash --rcfile <(echo "source /etc/profile;\
source $HOME/.bashrc;\
source $VENV_NAME/bin/activate")
```

`python3` is the Store stub, `/etc/profile` does not exist, and `bin/activate` is `Scripts\activate`
here (with `Activate.ps1` and `activate.bat` beside it). The script was **not** executed — it writes
to `$HOME/.venv`, and all three failures are already visible from the commands above.
````

## build

From the repo root, the batch file Sphinx ships is the supported entry point. It has to be started
through `cmd`, and from Git Bash that means the doubled slash so `git`'s argument munging leaves
`/c` alone:

```bash
cmd //c "docs\\make.bat html"
```

```text
Running Sphinx v9.1.1
...
build succeeded.

The HTML pages are in build\html.
```

`make.bat` `pushd`s its own directory, so `SOURCEDIR=source` and `BUILDDIR=build` are relative to
`docs/` regardless of where it is called from, and `%SPHINXBUILD%` (unset here) falls back to
`sphinx-build` — which resolves to the global copy on `PATH`. Equivalent, and what an agent should
prefer because it keeps bash quoting out of the picture:

```bash
sphinx-build -M html docs/source docs/build
python -m sphinx -M html docs/source docs/build     # same binary, no PATH dependency
```

Force a from-scratch rebuild, and turn warnings into failures — the two options worth knowing because
`-M html` alone will happily report success next to an orphaned page or a dead link:

```bash
sphinx-build -M html docs/source docs/build -aE -W --keep-going
```

The verified state of this section at the time of writing: a from-scratch run of

```bash
sphinx-build -M html docs/source docs/build -aE -W --keep-going
```

prints **`build succeeded`** and exits `0` with **no warning at all** — six pages under
`10-windows/`, 23 HTML files for the whole site. Getting there took the `toctree` wiring, because the
same command before it printed eleven `toc.not_included` orphans plus one `myst.xref_missing`, and
nothing about those failures shows up in the rendered output.

````{note}
Warnings are the only real signal here. `sphinx-inline-tabs`, `sphinx-design`, `sphinxext-opengraph`
and MyST's `colon_fence`/`substitution`/`linkify` extensions all load from the lists in `conf.py`, and
a package missing from the interpreter that runs the build is a `WARNING: unknown directive` at build
time rather than a Python error you would notice — so an install that looks complete can still render
the pages wrong. (`sphinxcontrib-mermaid` is installed on this box but its `extensions` line in
`conf.py` is commented out, so no `mermaid` directive is live in this site.)
````

## live preview

`sphinx-autobuild` 2025.8.25 is installed next to `sphinx-build`, so the useful half of
`bin/live-docs.sh` runs directly:

```bash
sphinx-autobuild docs/source docs/build/html --port 8000
```

`bin/live-docs.sh` itself is only partly usable: its plain path calls `sphinx-autobuild`, but the
branch that offers a purge rebuild calls `make -C docs html` — `make` is absent, so answering that
prompt yes dies with `make: command not found`.

## the `bin/` scripts from a windows shell

| script | from here | why |
| --- | --- | --- |
| `bin/venv.sh` | broken | `python3` stub, `/etc/profile`, `$VENV/bin/activate` |
| `bin/live-docs.sh` | partly works | `sphinx-autobuild` is on `PATH`; its `make` fallback is not |
| `bin/build-docs.sh` | build only | needs `make` and `rsync`; the deploy half cannot run — see [repo access](40-git-cli.md) |
| `bin/archive.sh` | not run | `git archive HEAD -o archives/$1.tar.gz` — no `tar` in the pipeline, so nothing here says it must fail |
| `bin/new-section.sh` | needs fixing | the index heredoc is unquoted, so the `toctree` block is eaten by command substitution |

````{warning}
The `new-section.sh` problem is not windows-specific and was hit for real while writing this section.
`bin/new-section.sh 10-windows` scaffolds `NN-slug.md` stubs **and** an `index.md` whose body is
written with an unquoted here-document; markdown fences inside that heredoc are backtick runs, so the
shell tries to execute them:

```text
bin/new-section.sh: line 50: 50: command not found
```

…the resulting `index.md` contains the title and nothing else — no `toctree` — and every page in the
new directory then builds as an orphan. Fix the heredoc (`<<'EOF'`) upstream, and until then treat
the scaffold as file names only: write the index by hand and delete the stubs you do not use. This
section's `index.md` was authored manually for exactly that reason.
````

## pypi reachability

`pip install` of `docs/requirements.txt` **did** complete here, but not quietly — the first pass spent
its time in retries against both PyPI hosts:

```text
WARNING: Retrying (Retry(total=4, connect=None, read=None, redirect=None, status=None)) after connection broken by 'ReadTimeoutError("HTTPSConnectionPool(host='pypi.org', port=443): Read timeout
ed. (read timeout=15)")': /simple/babel/
WARNING: Retrying (Retry(total=4, connect=None, read=None, redirect=None, status=None)) after connection broken by 'ReadTimeoutError("HTTPSConnectionPool(host='files.pythonhosted.org', port=4
43): Read timed out. (read timeout=15)")': /packages/…/sphinx_inline_tabs-2025.12.21.14-py3-none-any.whl
```

those are warnings, not errors: pip's own retries carried the install past them and the command
exited `0`. The install above ran **without** the proxy, which is the default state of a bash shell
on this box; `source src/windows/proxy.sh` before pip if the direct route degenerates to failures
rather than retries — see [repo access](40-git-cli.md) for what that does and does not fix.

## publishing stays on the linux side

Neither CI file is reachable from this station, and both assume the commands that break here:
`.gitlab-ci.yml` runs on a self-hosted runner ("ubuntu 24.04 LXC in PVE") and does
`python3 -m venv .venv` → `source .venv/bin/activate` → `make html`, and `.github/workflows/build.yml`
is the github mirror of the same idea. So the value of building here is a **local** check before
pushing through the hub:

```bash
sphinx-build -M html docs/source docs/build -aE -W --keep-going
git push origin main        # origin == https://gitlab.motewiki.cn/brucekomike/vibe-station.git
```

The Pages deployment itself, and the rsync-based remote publish, belong to
[ubuntu's infra page](../00-ubuntu/60-infra-net.md).
