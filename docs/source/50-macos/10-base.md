# base system

this section targets Apple Silicon, which reports `arm64` and uses Homebrew's native prefix
`/opt/homebrew`. Keep the Intel Homebrew prefix (`/usr/local`) and the legacy MacPorts prefix
(`/opt/local`) out of this toolchain.

## verify the machine

```bash
uname -m
sw_vers
xcode-select -p
xcodebuild -version
```

Expected architecture: `arm64`. Install Apple's command line tools if the developer directory is
missing:

```bash
xcode-select --install
```

The command line tools provide Apple Git, Clang and build utilities. Full Xcode is only needed for
workflows that require its IDE, simulator or platform SDKs.

## Homebrew shell setup

Install Homebrew using the instructions at <https://brew.sh/>. For a standard Apple Silicon install,
make sure its environment is loaded in login shells (`~/.zprofile`):

```bash
eval "$(/opt/homebrew/bin/brew shellenv)"
```

Verify that the native installation wins on `PATH`:

```bash
command -v brew
brew --prefix
```

```text
/opt/homebrew/bin/brew
/opt/homebrew
```

If the prefix is `/usr/local`, check for an Intel/Rosetta shell or a stale PATH entry before
installing more packages. Avoid installing the same developer tool through both Homebrew and
MacPorts; see the [legacy MacPorts section](../51-macos-legacy/index.md) for the separate Intel
machine.
