---
title: Troubleshooting
description: Common problems and how to fix them.
---

# Troubleshooting

## Type "vector" does not exist

pgvector is installed in the image, but it has to be turned on in each database:

```sql
CREATE EXTENSION IF NOT EXISTS vector;
```

## The database files are incompatible with the server

The data was made by a different major version of Postgres. This happens when the tag changes, for example from `:17` to `:18`, or when `:latest` moves.

Go back to the old version and your data will open again. Then follow [the steps for a new major version](./upgrading.md#a-new-major-postgres-version).

## Postgres 18 or 19 does not start with a volume

These versions keep their data in a different place. Mount the volume at `/var/lib/postgresql`, not `/var/lib/postgresql/data`.

## pgvector still shows the old version

Pulling a new image does not update existing databases. Run `ALTER EXTENSION vector UPDATE;` in each one. See [Upgrade](./upgrading.md#a-new-pgvector-version).

## The newest pgvector is not here yet

A new version is published only after its images pass their tests. A new major version of pgvector, such as 2.0, also waits for the maintainer to approve it. The [latest release](https://github.com/jonathanmcohen/pgvector/releases/latest) shows what is available now, and the [publish runs](https://github.com/jonathanmcohen/pgvector/actions/workflows/build-and-publish.yml) show whether one is failing.

## Something else

[Open an issue](https://github.com/jonathanmcohen/pgvector/issues) with the image tag and the output of `docker logs`. Remove any passwords first.
