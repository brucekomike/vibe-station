# infra and network

containers, one hashicorp binary, the proxy wrapper the rest of the chain depends on, and the ssh
setup used to reach every other host.

## docker

ubuntu's own package, **not** `docker-ce` from a vendor repository:

```bash
sudo apt install docker.io docker-compose-v2
sudo usermod -aG docker "$USER"
```

| component | version | package |
| --- | --- | --- |
| `docker` | 29.7.2 | `docker.io` (`29.7.2-0ubuntu1`) |
| `docker compose` | 2.40.3 | plugin, `2.40.3+ds2-0ubuntu2` |

there is no legacy `docker-compose` binary — the subcommand form is the only one.

`docker` group membership is what removes the `sudo` from every docker call; it applies at the next
login, or immediately with `newgrp docker`. verify:

```bash
docker --version; docker compose version; id -nG | tr ' ' '\n' | grep -x docker
```

### daemon proxy

image pulls go through the local proxy via a systemd drop-in. the file is root-owned, so stage it in
the user tree and hand the install over as one command — see
[base system](10-base.md) on interactive sudo.

`/etc/systemd/system/docker.service.d/proxy.conf`:

```ini
[Service]
Environment="HTTP_PROXY=http://127.0.0.1:7897/"
Environment="HTTPS_PROXY=http://127.0.0.1:7897/"
Environment="NO_PROXY=localhost,127.0.0.1,.example.com"
```

```bash
sudo systemctl daemon-reload && sudo systemctl restart docker
docker info | grep -i proxy
```

```text
 HTTP Proxy: http://127.0.0.1:7897/
 HTTPS Proxy: http://127.0.0.1:7897/
 No Proxy: localhost,127.0.0.1,.example.com
```

````{note}
`.example.com` in `NO_PROXY` is a placeholder. replace it with the internal registry and LAN domains
that must be reached directly, otherwise the daemon sends LAN traffic to the proxy too. this drop-in
configures the **daemon** — pulls. what a running container sees comes from the client's environment
or `~/.docker/config.json`, not from here.
````

the proxy endpoint is the local mihomo listener:

```bash
ss -ltnp | grep 7897
```

```text
LISTEN 0 4096 *:7897 *:* users:(("verge-mihomo",pid=8481,fd=8))
```

if that line is empty, mihomo is not running and every proxied command — docker pulls included —
will time out rather than fail fast.

### offline proofs: `--internal` networks

to prove "works offline", `docker network create --internal` is the mechanism: it removes the
bridge's default route and masquerade, leaving a link route only. unprivileged user namespaces
(`unshare -rn`) may be blocked (`write failed /proc/self/uid_map: Operation not permitted`), so the
netns trick is not a fallback.

- a proxy env var is a *request* not to leave; a missing route is a *fact*. assert egress failure
  positively in every test run.
- useful asymmetry: a container on an internal network **can still reach the bridge gateway IP**
  (the host) — it is on-link. run real mirror services on the host and point isolated clients at
  `172.x.0.1:PORT`.
- `-p` publishing silently does nothing for a container whose only network is internal (no mapping
  in `docker ps`); the host reaches the container IP directly.
- docker's auto pool (172.17–172.31) can be crowded; a collision surfaces as
  `Pool overlaps with other one on this address space` — pick outside it.

## apt-cacher-ng

the cache layout makes "is this cache warm?" answerable:

- stored paths are relative to the **Remap target's root**, not the mirror host:
  `http://<mirror>/debian/pool/main/a/adduser/…` lands at `<CacheDir>/<remap-name>/pool/main/a/adduser/…`
  — the `/debian` segment is not repeated. matching on "everything after the host" reports every
  object missing from a complete cache.
- archive filenames are **percent-escaped in the index, decoded on disk**:
  `curl_8.14.1-2%2bdeb13u7_amd64.deb` in `Packages` vs `curl_8.14.1-2+deb13u7_amd64.deb` cached
  (`+` and `~` are the usual ones).
- anchor comparisons on the `pool/<section>/<src>/<file>` suffix, percent-decode first, and exclude
  `*.head`, `_xstore/`, `Partial/` when counting payload bytes. the check is one-directional
  (`cache ⊇ closure`); extra subtrees are not an error.

## distro packaging traps

- **`debian:trixie` (and `-slim`) and `ubuntu:24.04` base images ship no `ca-certificates` and no
  `/etc/ssl/certs`.** apt over
  HTTPS dies at `apt-get update` with `certificate verify failed`, then the install reports
  `Unable to locate package` — an exit 100 that looks like a missing package. bootstrap over plain
  HTTP, install `ca-certificates`, then switch back. (HTTPS wheel/index fetches from the same
  container can still work — the gap is apt's own transport.) re-check per image build; it is a
  property of the image, not of Debian.
- **`packages.debian.org` / `packages.ubuntu.com` answer HTTP 200 for a missing package** — the
  body's `<title>` says "Error". gate availability probes on the title (a real hit reads
  `Details of package <name> in <suite>`, ~13–18 kB; a miss is an ~1.8 kB "Error" page), never
  on the status code, and record the suite/arch it was true for. prefer a real archive query
  (`apt-cache show`, the Packages index) when the machine has one.
- **Debian trixie renames and splits packages relative to ubuntu noble.** `docker-compose`
  (2.26.1, `pool/main`) *is* Go Compose v2 installed as the CLI plugin — the package name
  `docker-compose-v2` does not exist there, and no vendoring is needed. `docker.io` ships only
  `dockerd`: the client is a separate `docker-cli` package, so installing only `docker.io` leaves
  **no `docker` command at all**. `openjdk-17-jdk-headless` is absent (trixie offers 21/25, and the
  21 candidate resolves through `debian-security`, making that pocket load-bearing); python3 is
  3.13, silently invalidating wheel URLs pinned to cp310–cp312. a name being absent proves nothing
  about the capability being absent — verify by installing and running in a container of the
  target release, not by checking names against the old distro's list.
- **PGDG's systemd unit is `postgresql@<version>-<cluster>`**, e.g. `postgresql@17-main.service`:
  `AssertPathExists=/etc/postgresql/%I/postgresql.conf` expands `%I` to `17/main`.
  `systemctl start postgresql@17` aborts with "Starting requested but asserts failed" while
  `pg_lsclusters` reports the cluster **online** — the debian wrappers talk to `pg_ctlcluster`, not
  systemd, so the two tools appear to contradict. diagnose with
  `grep -riE 'assert|condition' /usr/lib/systemd/system/postgresql@.service`. related:
  `logging_collector = on` moves the log off the path the packaging expects and also surfaces as a
  start failure — the wrapper already redirects server output, so it buys nothing here.

## cargo mirrors

cargo resolves a **platform-independent** dependency graph: producing a lockfile reads the index
entry for every dependency in the union graph (windows, macos, wasm included) and only then
declines to download inapplicable tarballs. so a vendored registry needs two different filters:
**index = whole graph, never target-pruned; `.crate` files = target-applicable closure only.**
pruning index entries yields `no matching package named <macOS-crate> found` even when every cached
file is checksum-valid.

if you write cfg/semver logic for the pruning: never grep a cfg expression
(`cfg(not(all(target_arch = "wasm32", …)))` is TRUE on linux/amd64 — evaluate against the build
triple, keep anything undecidable); the sparse protocol splits feature lists into a `features2`
map; and `^1`, `~2`, `=1.2` are legal bare-major bounds (1.0.0 / 2.0.0 / 1.2.0). unit-test negative
cfgs, bare majors and `features2` before trusting a green run.

## terraform

version **1.16.6**, installed as a standalone binary; no package owns it:

```bash
dpkg -S ~/.local/bin/terraform
```

```text
dpkg-query: no path found matching pattern /home/brucekomike/.local/bin/terraform
```

| | |
| --- | --- |
| path | `~/.local/bin/terraform` |
| size | 115 MB |
| source | upstream release archive from `releases.hashicorp.com` |

upgrade by downloading the new archive and replacing the binary in place — `~/.local/bin` is already
on `PATH`, so nothing else changes:

```bash
terraform --version
```

```text
Terraform v1.16.6
on linux_amd64
```

## proxy.sh

a four-line wrapper that exports proxy variables for **one command** and then execs it. it lives at
`/usr/local/bin/proxy.sh`, mode `755`, owner `root:root` — so installing or editing it needs sudo.

```bash
#!/bin/bash
PROXYSH_PORT=${TEMP_PORT:-7897}  # Use TEMP_PORT if provided, otherwise default to 7897
export ProIP="http://127.0.0.1:$PROXYSH_PORT"
export http_proxy="$ProIP"
export https_proxy="$ProIP"
export NO_PROXY="localhost,127.0.0.1,192.168.*"

# Execute the command passed as arguments
"$@"
```

prefix any network command with it:

```bash
proxy.sh gh api user --jq .login
proxy.sh git push -u origin main
proxy.sh pip install -r docs/requirements.txt
TEMP_PORT=7890 proxy.sh curl -sS https://example.com
```

what the child process actually sees:

```bash
proxy.sh env | grep -iE '^(http_proxy|https_proxy|NO_PROXY|ProIP)='
```

```text
https_proxy=http://127.0.0.1:7897
NO_PROXY=localhost,127.0.0.1,192.168.*
http_proxy=http://127.0.0.1:7897
ProIP=http://127.0.0.1:7897
```

````{note}
two consequences of the `"$@"` shape. the exports die with the child, so `proxy.sh export FOO=bar`
changes nothing in your shell — and a command that spawns its own children (make, pip, npm) passes
the proxy down correctly, which is exactly why the wrapper is used instead of exporting once.
`NO_PROXY` covers `192.168.*`, so LAN hosts and self-hosted gitlab instances inside that range stay
direct.
````

## ssh and rsync

`openssh-client` and `rsync` from apt. rsync is the upload half of `bin/build-docs.sh`, see
[docs build chain](50-docs-build.md).

### config layout

| path | contents |
| --- | --- |
| `~/.ssh/config` | `Include ~/.ssh/config.d/*` plus the `Host *` and LAN defaults below |
| `~/.ssh/config.d/` | `appleinsky`, `devices`, `lifclub`, `mainland`, `mine`, `nas`, `NI`, `probe`, `tjut`, `yaogal` |
| `~/.ssh/keys/` | key groups: `com`, `mine`, `probe`, `tjaicc`, `tjut` |
| `/etc/ssh/ssh_config.d/` | system-wide aliases: `20-systemd-ssh-proxy.conf`, `50-509.conf` |

config file names and key groups do **not** line up — `config.d/nas` and `config.d/probe` point at
keys under `keys/mine/`.

````{warning}
`~/.ssh/config.d` is not the whole picture: `/etc/ssh/ssh_config` includes
`/etc/ssh/ssh_config.d/*.conf`, and those define real aliases that appear nowhere in the user
directory. `50-509.conf` carries `Host lif-ct-*` → `User root`, `IdentityFile /opt/keys/lif`, with
per-host `Hostname` lines. grepping only the user directory and concluding an alias does not exist is
the easy mistake. resolve first:

```bash
ssh -G lif-ct-gentoo | grep -iE '^(hostname|user|identityfile) '
```

```text
user root
hostname 192.168.24.50
identityfile /opt/keys/lif
```
````

### the Host * defaults

```text
Host *
  RemoteForward 12321 127.0.0.1:7890
  ServerAliveInterval 120
  TCPKeepAlive yes
  ServerAliveCountMax 3
  IdentitiesOnly yes
  AddKeysToAgent yes
```

````{warning}
`RemoteForward 12321 127.0.0.1:7890` applies to **every** connection, so a loopback `:12321`
listener found on any host you ssh into is this laptop's tunnel, not a service running there. check
this file before naming an unexplained listener.
````

and the LAN block:

```text
Host 192.168.*.* 100.64.*.* 10.*.*.*
  StrictHostKeyChecking no
  UserKnownHostsFile /dev/null
```

LAN connections never verify a host key, so a successful login there is not evidence of pinning. both
blocks vanish under `ssh -F <profile>`, which skips the user config entirely — the way to test
behaviour an alias never exercises.

### when several hosts time out at once

````{warning}
the group keys are passphrase-protected, so with an empty agent every `ProxyJump` alias prompts and
then dies with `Connection timed out during banner exchange` or
`Connection to UNKNOWN port 65535 timed out`. four hosts failing simultaneously reads like a
cluster-wide outage and is usually client-side auth:

```bash
ssh-add -l
```

```text
The agent has no identities
```

run that **before** concluding anything about the remote machines. `ssh -G` resolves fully with an
empty agent — it proves config, never reachability.
````

## node and npm

| | version | from |
| --- | --- | --- |
| `node` | v24.19.0 | apt `nodejs` |
| `npm` | 11.16.0 | with `nodejs` |

````{note}
qwen-code does **not** use this node — it runs on the v22.23.4 bundled inside
`~/.local/lib/qwen-code/node/`. a global `npm install -g` into the distro node therefore has no
effect on the `qwen` binary. see [agent clis](20-agent-cli.md).
````
