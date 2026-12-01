# the vibe-access run

what was actually executed on 2026-12-01 across the three stations, with the exit status of the build or
test itself rather than the status of the pipeline that wrapped it. **not run** means not run: no cell
below that says it was tested has been tested.

| component | station | branch | command | result |
| --- | --- | --- | --- | --- |
| `vibe-access-manager` | ubuntu | `main` | `go vet ./...` / `go test ./...` | **pass** — `internal/brand`, `internal/index` ok; `cmd`, `config`, `storage` report `[no test files]` |
| `vibe-access-manager` | ubuntu | `brucekomike/bt-manager` | `go test ./...` | **pass** — adds `internal/torrent` ok and `cmd/vibe-manager` ok |
| `vibe-access-client-gtk` | ubuntu | `main` | `cargo test` | **pass** — `25 passed; 0 failed` |
| `vibe-access-client-gtk` | ubuntu | `brucekomike/bt-gtk` | `cargo test` | **pass** — `55 passed; 0 failed` |
| `vibe-access-client-gtk` | ubuntu | `main` | `cargo test --features gui` | **pass** (re-measured after `apt install`) — exit 0, `25 passed; 0 failed`, and it really did compile `gtk4-sys v0.9.6` |
| `vibe-access-client-swiftui` | macOS `mac-station` | `main` | `swift build` / `swift test` | **pass** — `Executed 31 tests, with 0 failures` |
| `vibe-access-client-qt` | ubuntu | `main` | `cmake -G Ninja` / `cmake --build` / `ctest` | **pass** — `100% tests passed, 0 failed out of 6` (semver, brand, catalog, ed25519, oss, installer), after one include-order bug |
| `vibe-access-client-winui3` | windows | `brucekomike/bt-winui` | `dotnet test` | **not run** — SDK installed, but the repository could not be cloned (see below) |
| `vibe-access-docs` | any | — | — | prose only, nothing to execute |

## the two passes that are narrower than they look

**the rust client's 55 tests do not touch GTK.** `Cargo.toml` declares

```toml
gtk = { package = "gtk4", version = "0.9", features = ["v4_12"], optional = true }

[features]
default = []
gui = ["dep:gtk", "dep:libadwaita", "dep:async-channel"]
```

so a plain `cargo test` compiles `core::` only — `ls target/debug/build | grep -c gtk4-sys` returns
**0**, and the suite runs on a machine with no GTK at all. that is why this pass is real but partial:
the UI layer is untested until the `gui` feature builds. asking it to build gives the exact boundary:

```text
error: failed to run custom build command for `graphene-sys v0.20.10`
  pkg-config exited with status code 1
  > PKG_CONFIG_ALLOW_SYSTEM_CFLAGS=1 pkg-config --libs --cflags graphene-gobject-1.0 'graphene-gobject-1.0 >= 1.10'
```

which is the honest definition of "needs the system GTK stack", and the reason the apt line below exists.

**the go pass on `main` nearly hid the interesting code.** `main` reports `[no test files]` for
`cmd/vibe-manager`, and there is no `internal/torrent` package at all — both arrive on
`brucekomike/bt-manager`. testing only `main` would have exercised the bencode codec and torrent
generator not at all.

## what the mac run proved about the network

the clone failed first and the reason was not authentication:

```text
fatal: unable to access 'https://github.com/brucekomike/vibe-access-client-swiftui.git/':
OpenSSL SSL_read: OpenSSL/3.6.5: error:0A000126:SSL routines::unexpected eof while reading, errno 0
```

`curl -o /dev/null -w '%{http_code}' https://github.com` on that same machine returned **200** seconds
earlier, and `ssh -T git@github.com` returned `Permission denied (publickey)` despite
`~/.ssh/github(.pub)` being present. `git -c http.version=HTTP/1.1 clone` then succeeded immediately.
see [driving a remote station](30-driving-remotely.md) for both halves of that lesson.

## what still needs a person

the two remaining cells are elevation-gated, not knowledge-gated.

on the windows station, nothing is needed — the SDK **is** installed:

```text
PS> dotnet --list-sdks
8.0.428 [C:\Program Files\dotnet\sdk]
```

````{warning}
An earlier read of that terminal showed `You cancelled the installation. / Installer failed with exit
code: 1602`, and I recorded the install as failed. It had in fact completed. **A winget screen is a
transcript of one moment; `dotnet --list-sdks` is the state.** Read the state before writing the
conclusion, and never trust a scrolled-back frame of a terminal you are polling.
````

what *is* blocking the windows lane is the repository, not the toolchain. `Invoke-WebRequest
https://github.com` returns **200** there, yet git's smart-HTTP endpoint is reset:

```text
fatal: unable to access 'https://github.com/brucekomike/vibe-access-client-winui3.git/':
Recv failure: Connection was reset
```

`-c http.version=HTTP/1.1` (which rescued the mac) and a `--depth 1` retry did not change it. So on this
box the honest statement is the one already in [40-windows](../40-windows/index.md): it has no github
access worth scripting. Getting code onto it means either a proxy the box can reach, an SSH remote that
survives the reset, or a LAN transfer from another station — and a first `dotnet test` on `main` is
worthless anyway, because `tests/` exists only on `brucekomike/bt-winui`:

```text
MSBUILD : error MSB1009: Project file does not exist.
  Switch: tests\VibeAccess.Core.Tests
```

that failure arrived before any compile error, which is how the branch question got caught.

the apt line I handed over — `cmake ninja-build qt6-base-dev libgtk-4-dev libadwaita-1-dev` — was run by
the owner and **was incomplete**. Verified afterwards: `cmake 4.3.4`, `ninja 1.13.2`, Qt 6.11.2
(`Qt6Core`/`Qt6Widgets`), `gtk4 4.24.1`, `libadwaita-1 1.10.0`, `graphene-gobject-1.0 1.10.8`,
`libssl-dev 4.0.3`. That is what turned the rust `gui` feature from blocked to passing.

`client-qt` still cannot configure, and the cause is one package. `CMakeLists.txt:9` asks for

```cmake
find_package(Qt6 6.5 REQUIRED COMPONENTS Core Gui Network Quick QuickControls2 Test)
```

and measuring the cmake config dirs shows `Qt6TestConfig.cmake` present while **Quick and QuickControls2
are missing** — they come from `qt6-declarative-dev`, which is not installed, even though the *runtime*
QML module `qml6-module-qtquick-controls` already is. So the remaining ask is narrow:

```bash
sudo apt install -y qt6-declarative-dev
```

## the qt bug: a Qt macro eating a glib field name

After `qt6-declarative-dev` and `libsecret-1-dev` landed, configure passed but the build died with a
message that names neither cause nor culprit:

```text
/usr/include/glib-2.0/gio/gdbusintrospection.h:157:25: error: expected unqualified-id before 'public'
```

Line 157 there is `GDBusSignalInfo **signals;`. `qtmetamacros.h:44` defines
`#define signals Q_SIGNALS`, and `Q_SIGNALS` expands to `public:` — so Qt's keyword macro rewrote a
glib struct field mid-declaration. `secretstore.cpp` includes its own header, which pulls Qt, before
`<libsecret/secret.h>`, which pulls gio; the order is the whole bug.

Proved with three minimal translation units rather than by reasoning: Qt-then-libsecret **fails**,
libsecret-then-Qt **compiles**, and wrapping the libsecret include in
`#pragma push_macro("signals") / #undef signals / … / #pragma pop_macro("signals")` **compiles**.
The fix is that wrapper (branch `brucekomike/qt-include-order` in the client repo), because reordering
includes would silently rot the next time someone adds a Qt header.

This is the general shape of a Qt-plus-C-library collision: the error points at a system header, and
the responsible definition lives in a macro you never wrote.

````{caution}
The run reported `CTEST_RC=0` after that failure, and it meant nothing: with no `build.ninja` there were
no tests, and `ctest` prints `No tests were found!!!` while still exiting **0**. A test runner's exit
code is only evidence when it is paired with a test **count**.
````

This is the second time in one session that an exit status reported success for work that did not
happen — the first was `timeout 600 docker run …` finishing a *pull* and never reaching `go test`, which
`GO_RC=124` did expose. `0` and "did the thing" are different claims.
