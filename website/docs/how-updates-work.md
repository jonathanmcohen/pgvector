---
title: How updates work
description: How a new version becomes a published image.
---

# How updates work

New versions of Postgres, Alpine Linux and pgvector are picked up automatically.

1. **Check.** Once a day, a job looks for a new pgvector version or a new official Postgres image.
2. **Test.** If there is one, the job builds the `amd64` images and runs a real vector search on each.
3. **Merge.** If the tests pass, the version change is merged.
4. **Build.** Every Postgres version is built and tested on both `amd64` and `arm64`, then scanned for known security flaws.
5. **Publish.** If everything passes, the tags move to the new images, and the images are signed.
6. **Release.** A [GitHub release](https://github.com/jonathanmcohen/pgvector/releases) records the versions.

If a build fails, the tags stay on the last good images. `main` can therefore be ahead of what is published.
