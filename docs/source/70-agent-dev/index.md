# agent-dev — building one product on three stations from one place

the other sections describe a single machine: what is installed on it, where it lives, how to prove
it still works. this section is about using several machines **at the same time**, driven by agents,
to build and test one product family whose parts are native to each of them.

the worked example is [vibe-access](https://github.com/brucekomike/vibe-access-docs), which is five
repositories: a Go manager, a Rust/GTK 4 client, a Qt 6 C++ client, a SwiftUI client and a WinUI 3
client. none of the four native clients can be compiled and tested on the machine the others live on,
so "did it work" is only answerable by asking three machines. the fleet is paired through Orca, so the
answer arrives here as terminal output rather than as a round trip through a person.

## at a glance

| question | page |
| --- | --- |
| which machines are in the fleet, and how do I find out what a paired machine actually *is*? | [the three stations](10-three-stations.md) |
| what builds and tests each component, and where does that toolchain come from? | [the build matrix](20-build-matrix.md) |
| how do I drive a paired machine without wrecking the terminals already open on it? | [driving a remote station](30-driving-remotely.md) |
| did it work, and what broke? | [the vibe-access run](40-vibe-access-run.md) |
| how do I run a multi-repo mission with parallel Orca workers, a task DAG, merging, and a local board? | [Orca mission kickoff](50-orca-mission-kickoff.md) |

```{toctree}
:hidden:
:maxdepth: 2
10-three-stations
20-build-matrix
30-driving-remotely
40-vibe-access-run
50-orca-mission-kickoff
```

## the method, in four sentences

pick the station that owns the platform, not a cross-compiler. pair it once with `orca serve` and
`orca environment add`, then treat it as a terminal you can read. give each station's toolchain to its
own package manager — `apt` on ubuntu, MacPorts on the mac, `winget` on windows — so the provenance in
[00-ubuntu](../00-ubuntu/index.md), [21-macos-legacy](../21-macos-legacy/index.md) and
[10-windows](../10-windows/index.md) stays true. then run the build, capture a log **file** on the
remote, and read the file instead of scrolling a screen.

two rules come out of this and both are enforced by measurement rather than taste. a platform section
that has not been built against is marked as such, see
[is it pushed?](../50-development/20-is-it-pushed.md) for the same argument about commits. and an agent that
needs a package manager which requires elevation hands the command to a person instead of guessing at
credentials — [repo access](../80-tooling/10-repo-access.md) covers the auth side of that.
