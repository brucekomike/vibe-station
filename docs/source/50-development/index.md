# development — software development workflows

the setup half of this site describes how a machine gets built. this half is about what you do
*on* it: a git repository from the moment it exists only in one directory to the moment its
commits are provably on a remote, and a native project from source to a tested binary.

nothing here is platform-specific. every command below was run on the [ubuntu station](../00-ubuntu/index.md)
with `git` 2.55.0, `gh` 2.102.0 and `glab` 1.53.0, and none of them depends on a path unique to
that machine. how the two forge CLIs get installed is in
[ubuntu git clis](../00-ubuntu/40-git-cli.md); how they authenticate and pick a host is in
[repo access](../80-tooling/10-repo-access.md). what they do to a repository's lifecycle is here.

## at a glance

| question | page |
| --- | --- |
| which forge, and how do I end up with a remote that actually matches this directory? | [creating a repo](10-new-repo.md) |
| is my work actually pushed? | [is it pushed?](20-is-it-pushed.md) |
| upstream moved — merge or rebase, and may I rewrite what I already pushed? | [sync, merge, rebase](30-sync-and-rebase.md) |
| how does a native CMake/Qt project build, test and deploy across the stations? | [Qt development](40-qt-development.md) |
| which git parameters, ignore rules and line-ending attributes should every repo carry? | [git parameters](50-git-parameters.md) |
| how does a Ruby on Rails 8 app get created, run, tested and deployed? | [Rails development](60-rails-development.md) |
| how does a JUCE C++20 audio plugin (and Kontakt port) build and export assets? | [JUCE development](70-juce-development.md) |
| how does a Python/PySide6 desktop app get developed, tested, and packaged across macOS, Windows, and Linux? | [PySide6 development](80-pyside-development.md) |
| how does a pure Win32 C/C++ app cross-compile with `mingw-w64` on macOS/Linux (and MSVC on Windows)? | [MinGW-w64 Win32 development](90-mingw-development.md) |
| how do PyTorch audio ML models (stem separation & high-res MIDI transcription) train and run on Apple Silicon MPS? | [Audio ML & MIDI transcription](95-audio-ml-development.md) |
| how does a native iOS/iPadOS SwiftUI + PencilKit app build and test with Xcode & `simctl`? | [iOS & iPadOS development](96-ios-ipados-development.md) |
| how does a pure-stdlib Python 3.15 + Tcl/Tk 9.0 desktop app (`qq-daddy-slim`) handle dark chrome, Lib Viewer, and Session Workbench? | [QQ Daddy Slim Tk UI](97-qq-daddy-slim-tk.md) |
| how do I test the multi-repo Qing Audio stack (Python 3.15, pytest/ruff venv, sibling PYTHONPATH, scan CLI) without live DAWs? | [Qing Audio stack testing](98-qing-audio-stack-testing.md) |

```{toctree}
:hidden:
:maxdepth: 2
10-new-repo
20-is-it-pushed
30-sync-and-rebase
40-qt-development
50-git-parameters
60-rails-development
70-juce-development
80-pyside-development
90-mingw-development
95-audio-ml-development
96-ios-ipados-development
97-qq-daddy-slim-tk
98-qing-audio-stack-testing
```