# git CLIs

Apple's command line tools provide Git; Homebrew provides the GitHub and GitLab clients. Authentication
and host-selection guidance is cross-platform and lives in [repo access](../80-tooling/10-repo-access.md).

| tool | version observed 2026-11-28 | source | check |
| --- | --- | --- | --- |
| `git` | 2.54.0 (Apple Git-157) | Xcode command line tools | `git --version` |
| `gh` | 2.103.3 | Homebrew | `gh --version` |
| `glab` | 1.126.0 | Homebrew | `glab --version` |

```bash
xcode-select -p
command -v git gh glab
git --version
gh --version | head -1
glab --version | head -1
```

Keep the Homebrew clients updated through the [Brewfile workflow](20-homebrew.md). Do not install a
second Git unless a project specifically needs a different version; if you do, verify `command -v
git` so the shell is using the intended binary.
