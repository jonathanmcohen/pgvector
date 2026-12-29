---
title: How updates work
description: How a new version becomes a published image.
---

# How updates work

New versions of Postgres, Alpine Linux and pgvector are picked up automatically.

1. **Check.** Once a day, a job looks for a new pgvector version or a new official Postgres image.
2. **Test.** It builds every image for `amd64` and `arm64` and tests each one.
3. **Merge.** If all the tests pass, the version change is merged.
4. **Publish.** The images are built and tested again, the tags move to them, and they are signed.
5. **Release.** A [GitHub release](https://github.com/jonathanmcohen/pgvector/releases) records the new versions.

## What is tested

- pgvector is the right version, and gives correct results for every vector type.
- Both index types, HNSW and IVFFlat, are built and used.
- A database made by the last published image still opens, and pgvector upgrades in it.
- There is no serious security flaw in the Alpine packages that already has a fix.

## Security fixes

The images are rebuilt at least once a week with the current Alpine packages, even when there is no new version.

## Major pgvector versions

A new major version, such as 2.0, can change how searches behave. It waits for the maintainer to read the upgrade notes and approve it. Until then, you keep getting updates for the current version.

## When something fails

The tags stay on the last good images. If only one Postgres version fails, the others are still published. The job tries again the next day.
