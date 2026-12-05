# developer tools

versions observed on this workstation on **2026-11-28**:

| tool | version | source | use |
| --- | --- | --- | --- |
| Bash | 5.3.20 | Homebrew | scripts that need modern Bash features |
| CMake | 4.5.1 | Homebrew | native build configuration |
| Ninja | 1.12.x | Homebrew | fast small build generator |
| Node.js | 26.13.1 | Homebrew | JavaScript / TypeScript runtime |
| Python 3.12 | 3.12.16 | Homebrew | broad-compatibility project environments |
| Python 3.15 | 3.15.2 | Homebrew | newer Python testing and development |
| Qt 6 (`qtbase`) | 6.x | Homebrew | C++ GUI / desktop application framework |
| ripgrep | 15.2.0 | Homebrew | fast source and text search |
| Ruby | 4.0.10 | Homebrew | Ruby runtime (keg-only; for Rails and scripts) |
| Rails | 8.1.4.1 | RubyGems | Ruby on Rails web framework |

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

## Qt 6 / C++ projects (CMake)

Homebrew provides Qt 6 via `qtbase` (minimal GUI/Widgets and Test modules) or `qt` (full suite).
Because Qt is installed as keg-only to avoid shadowing macOS system libraries, provide its prefix
to CMake explicitly:

```bash
brew install qtbase cmake ninja
```

For building with CMake, pass the prefix path or set `CMAKE_PREFIX_PATH`:

```bash
# Per-build configuration
cmake -B build -S . -DCMAKE_PREFIX_PATH="$(brew --prefix qtbase)"
cmake --build build

# Or export in shell environment (~/.zshrc)
export CMAKE_PREFIX_PATH="$(brew --prefix qtbase):$CMAKE_PREFIX_PATH"
export PATH="$(brew --prefix qtbase)/bin:$PATH"
```

Kore requires Qt 6 Widgets and Test, so `qtbase` is sufficient for local build/test. Its macOS
release workflow installs the full `qt` package because it uses `macdeployqt` to bundle frameworks.
See the [cross-platform Qt workflow](../50-development/40-qt-development.md).

## Ruby and Rails projects

Homebrew installs `ruby` as keg-only so it does not shadow `/usr/bin/ruby`. Add both
`/opt/homebrew/opt/ruby/bin` and the RubyGems `bin` directory ahead of `/usr/bin` in `~/.zshrc`,
then install `rails`:

```bash
brew install ruby
export PATH="/opt/homebrew/opt/ruby/bin:$PATH"
export PATH="$(gem env gemdir)/bin:$PATH"
gem install rails --no-document
```

See the [cross-platform Rails workflow](../50-development/60-rails-development.md).

## inspect versions and paths

```bash
brew list --versions bash cmake ninja node python@3.12 python@3.15 qtbase ripgrep ruby
command -v bash cmake ninja node python3.12 python3.15 rg ruby bundle rails
```
