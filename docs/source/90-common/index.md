# common — cross-platform station notes

knowledge about the tools themselves, not about any one machine: auth flows, credential
helpers, cli quirks. how each tool *gets installed* stays in the platform sections
([ubuntu](../00-ubuntu/index.md), [macos legacy](../51-macos-legacy/index.md)); what the tool
does after that is identical everywhere, so it lives here once.

## at a glance

| topic | covers | page |
| --- | --- | --- |
| repo access | `gh` / `glab` setup, hosts, credential helpers, aliases | [repo access](10-repo-access.md) |
| development principles | foundational software development and project planning practices | [development principles](15-development-principles.md) |
| app delivery | practical development, CI/CD, releases, operations and real-user validation | [app delivery](20-app-delivery.md) |
| workflow skills | `workflow-read` and `workflow-doc` agent skills for querying and maintaining toolchains | [workflow skills](30-workflow-skills.md) |
| Qt development | cross-platform CMake, Qt 6 build/test and deployment workflow, using Kore as an example | [Qt development](40-qt-development.md) |

```{toctree}
:hidden:
:maxdepth: 2
10-repo-access
15-development-principles
20-app-delivery
30-workflow-skills
40-qt-development
```
