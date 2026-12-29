---
title: Choose a tag
description: What each image tag gives you, and which one to use.
---

# Choose a tag

**For real data, use a tag that names both versions, such as `:17-0.8.7`.** It keeps you on one Postgres version and one pgvector version.

| Tag | Example | What you get |
|---|---|---|
| Postgres and pgvector | `:17-0.8.7` | That pgvector on the newest Postgres 17 |
| Exact Postgres and pgvector | `:17.12-0.8.7` | That pgvector on that exact Postgres |
| Postgres only | `:17` | The newest pgvector on the newest Postgres 17 |
| Latest | `:latest` | The same as `:18` |

See every tag on the [package page](https://github.com/jonathanmcohen/pgvector/pkgs/container/pgvector).

:::warning

Avoid `:latest` for a database you want to keep. When it moves to a new Postgres version, that version cannot open your existing data.

:::

## Pinned tags still get rebuilt

A pinned tag keeps its version numbers, but the image behind it can change. It is rebuilt when Postgres or Alpine Linux is updated, and that is how security fixes reach it.

This stops when a newer pgvector is published. From then on only the newer tags are rebuilt, so [plan to upgrade](./upgrading.md).

To get the same image every time, pin its digest:

```text
ghcr.io/jonathanmcohen/pgvector@sha256:<digest>
```

Old digests are cleaned up from time to time, so keep your own copy of an image you must always be able to pull.
