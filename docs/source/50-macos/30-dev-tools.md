# developer tools

versions observed on this workstation on **2026-11-28**:

| tool | version | source | use |
| --- | --- | --- | --- |
| Bash | 5.3.20 | Homebrew | scripts that need modern Bash features |
| CMake | 4.5.1 | Homebrew | native build configuration |
| Node.js | 26.13.1 | Homebrew | JavaScript / TypeScript runtime |
| Python 3.12 | 3.12.16 | Homebrew | broad-compatibility project environments |
| Python 3.15 | 3.15.2 | Homebrew | newer Python testing and development |
| ripgrep | 15.2.0 | Homebrew | fast source and text search |

These versions move with Homebrew; the [Brewfile](20-homebrew.md) is the baseline, not a version
pin. Select a runtime per project and record its supported version in that project's configuration.

## Python projects

Use a project virtual environment and install that project's locked dependencies; do not install
application libraries into Homebrew's managed Python environment:

```bash
python3.12 -m venv .venv
source .venv/bin/activate
python -m pip install -r requirements.txt
```

For projects targeting another supported interpreter, select it explicitly (for example,
`python3.15`) and run that project's full test suite before changing its supported version.

## Node projects

Commit the package-manager lockfile and use the matching reproducible install command in local work
and CI. For npm:

```bash
npm ci
npm test
```

Do not assume the workstation's newest Node release is the project's production runtime; honor the
version declared by the app or deployment environment.

## inspect versions and paths

```bash
brew list --versions bash cmake node python@3.12 python@3.15 ripgrep
command -v bash cmake node python3.12 python3.15 rg
```
