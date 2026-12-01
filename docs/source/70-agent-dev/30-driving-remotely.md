# driving a remote station

every command here was run against `<mac>` and `<windows-station>` on 2026-12-01, including the ones that
failed. the failure modes are the useful part: a remote terminal is silent when it is not working, which
is the worst possible interface for an agent.

## create needs a worktree, and only a server can say which one

```text
orca terminal create --environment <mac> --command "uname -s"
```

```text
{ "ok": false, "error": { "code": "invalid_argument",
  "message": "Remote terminal create requires --worktree because the client cwd cannot identify a
  server worktree." } }
```

the reason is in the message: locally, the CLI infers the worktree from the current directory. there is
no shared filesystem with the server, so the inference cannot be made and must be supplied. take both
halves from the list described in [the three stations](10-three-stations.md):

```text
orca terminal create --environment <mac> \
  --worktree 'id:<repo-uuid>::/Users/<user>/Workspace' \
  --title va-probe-mac --keep-open \
  --command 'uname -s -m; sw_vers -productVersion' --json
```

which returns the handle under `result.terminal.handle`. `--shell powershell` selects the shell on
windows; without it the terminal opens whatever that machine defaults to.

## a send without `--enter` looks exactly like a hang

this one cost the most time and produced no error:

```text
orca terminal send --environment <mac> --terminal <h> --text 'gh auth status'
```

the receipt says `accepted: true`, and `terminal read --screen` shows the command **echoed at the prompt
with no output underneath it, forever**. that is not the command running slowly — nothing was submitted.
typed text and Enter are separate inputs, so the flag is mandatory:

```text
orca terminal send --environment <mac> --terminal <h> --enter --json --text 'gh auth status'
```

````{caution}
`accepted: true` proves input acceptance, not a started turn. when the distinction matters, add
`--wait-submit <seconds>`; the guide's `terminal rules` name the `input_accepted` → `turn_started`
stages. a bare receipt that stops at `input_accepted` is *unproven*, which is a different claim from
*failed* — and here it was the difference between "the mac has no github egress" and "I forgot a flag".
````

to abandon a running foreground command, send the control character the same way:

```text
orca terminal send --environment <mac> --terminal <h> --text $'\x03'
```

## read the screen, not the stream

```text
orca terminal read --environment <mac> --terminal <h> --screen
```

`--screen` is the current frame; a plain read returns accumulated output with escape sequences stripped,
so anything that repaints arrives as stacked fragments and the cursor barely moves. on the mac the
stream cursor sat at `9` across several seconds of real output while `--screen` showed all of it.
`--screen` and `--cursor` are mutually exclusive.

## leave other people's terminals alone

`terminal list` on a paired server shows the panes already open there — on these two machines that was a
`Qwen - Workspace` chat, a `◇ Qoder CLI CN` session, and a shell whose scrollback contained someone
mid-task, having ssh'd into another host. `writable: true` does not mean *yours*. create a terminal with
a recognisable `--title`, keep its handle, and send only to that.

## make the build write a file

for anything longer than a few seconds, do not read the screen at all — have the remote write a log and
print a sentinel:

```text
cd ~/Workspace/vibe-access-client-swiftui && \
  { echo "== swift build"; swift build; echo "BUILD_RC=$?"; \
    echo "== swift test"; swift test; echo "TEST_RC=$?"; echo MAC_RUN_DONE; } \
  > ~/va-swift.log 2>&1
```

then poll `tail ~/va-swift.log` in a short separate send. two details that matter:

- redirect the **whole group**, and give each stage its own `RC=$?`. a pipeline's exit status is the
  last command's, so `swift build 2>&1 | tail -20` reports `tail`, not the compiler.
- putting `| tail -20` *inside* the braces also buffers: the log stays empty until the stage finishes,
  which makes a healthy long build indistinguishable from a stalled one.

## two platform assumptions that broke

| assumption | reality | fix |
| --- | --- | --- |
| `timeout 120 ssh …` bounds a remote call | `zsh: command not found: timeout` on macOS — it is a GNU coreutils binary | `ssh -o ConnectTimeout=15`, or MacPorts `coreutils` for `gtimeout` |
| github is reachable because `curl https://github.com` says 200 | `git clone` died with `OpenSSL SSL_read: error:0A000126:SSL routines::unexpected eof while reading` | `git -c http.version=HTTP/1.1 clone …` succeeded on the same machine seconds later |

the second row is the important one. an HTTPS 200 on the homepage proves nothing about the git smart
HTTP endpoint, and the failure is protocol-version-specific rather than host-specific. the same
station's `ssh -T git@github.com` returned `Permission denied (publickey)`, so a key that exists in
`~/.ssh` is not a key that github accepts — check `gh auth status` (the mac is logged in there with the
`repo` scope) before assuming either transport.
