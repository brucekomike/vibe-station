# Homebrew

Homebrew is the package manager for this native Apple Silicon toolchain. Formulae and casks live
under `/opt/homebrew`; use a small checked-in `Brewfile` as the reproducible baseline rather than
relying on a hand-maintained list in prose.

## baseline formulae

`src/macos/Brewfile` contains the CLI baseline used by this station:

````{literalinclude} ../../../src/macos/Brewfile
:language: ruby
````

It deliberately does not attempt to describe every GUI app, media package or transitive dependency
on the workstation. Add a formula here when it is a maintained part of the baseline; review the
change before applying it to a machine.

## check and apply

From the repository root, check for missing entries and install the declared baseline:

```bash
brew bundle check --file src/macos/Brewfile
brew bundle install --file src/macos/Brewfile
```

Review changes before upgrading the full package set:

```bash
brew update
brew outdated
brew upgrade --dry-run
brew upgrade
brew cleanup --dry-run
```

`brew bundle install` is repeatable. Avoid `brew bundle cleanup` as a routine update: it uninstalls
packages not declared in the Brewfile and can remove tools intentionally installed for another
workflow. If cleanup is needed, inspect its dry-run output first.

## inspect the installation

```bash
brew --version
brew --prefix
brew list --versions
brew leaves
brew doctor
```

Homebrew usually does not need `sudo` for formula installation. Do not change ownership recursively
under `/opt/homebrew` to silence a permissions error; inspect the specific path and fix only the
underlying ownership or access issue.
