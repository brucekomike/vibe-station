# coding — keeping a repository healthy

the other sections describe how a machine gets built. this one is about what you put *on* it: a
git repository, from the moment it exists only in one directory to the moment its commits are
provably on a remote and published.

nothing here is platform-specific. every command below was run on the [ubuntu station](../00-ubuntu/index.md)
with `git` 2.55.0, `gh` 2.102.0 and `glab` 1.53.0, and none of them depends on a path unique to
that machine. how the two forge CLIs get installed is in
[ubuntu git clis](../00-ubuntu/40-git-cli.md); how they authenticate and pick a host is in
[repo access](../90-common/10-repo-access.md). what they do to a repository's lifecycle is here.

## at a glance

| question | page |
| --- | --- |
| which forge, and how do I end up with a remote that actually matches this directory? | [creating a repo](10-new-repo.md) |
| is my work actually pushed? | [is it pushed?](20-is-it-pushed.md) |
| upstream moved — merge or rebase, and may I rewrite what I already pushed? | [sync, merge, rebase](30-sync-and-rebase.md) |
| one tool, many workspaces — where does site config live, and what may enter the tool repo? | [vendored repos and site config](40-vendor-policy.md) |

```{toctree}
:hidden:
:maxdepth: 2
10-new-repo
20-is-it-pushed
30-sync-and-rebase
40-vendor-policy
```
