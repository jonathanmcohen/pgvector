# pgvector on Alpine

[![build-and-publish](https://github.com/jonathanmcohen/pgvector/actions/workflows/build-and-publish.yml/badge.svg)](https://github.com/jonathanmcohen/pgvector/actions/workflows/build-and-publish.yml)
[![latest release](https://img.shields.io/github/v/release/jonathanmcohen/pgvector?label=release&sort=date)](https://github.com/jonathanmcohen/pgvector/releases/latest)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](./LICENSE)

Postgres Docker images with [pgvector](https://github.com/pgvector/pgvector) already installed, so you can store vectors and search them right away.

- Postgres 15, 16, 17, 18 and 19
- `amd64` and `arm64`
- Built on the official Postgres Alpine images
- Checked every day for new versions

**[Read the docs](https://pgvector.jonco.dev/)**

## Quick start

```bash
docker run --name pg -d \
  -e POSTGRES_PASSWORD=change_me \
  -p 5432:5432 \
  -v pgdata:/var/lib/postgresql \
  ghcr.io/jonathanmcohen/pgvector:18

docker exec pg psql -U postgres -c "CREATE EXTENSION IF NOT EXISTS vector;"
```

For Postgres 15, 16 or 17, mount the volume at `/var/lib/postgresql/data` instead.

There are also [Docker Compose examples](./examples).

## Which tag to use

| Tag | What you get |
|---|---|
| `:18-1.0.0` | Postgres 18 with that pgvector version. **Best for real data** |
| `:18.7-1.0.0` | One exact Postgres version with one exact pgvector version |
| `:18` | The newest pgvector on Postgres 18 |
| `:latest` | The same as `:18` |

A new major version of Postgres cannot open data from an older one, so do not use `:latest` for a database you want to keep. More in [Choose a tag](https://pgvector.jonco.dev/tags).

## Upgrading

A new image does not update pgvector in your existing databases. After you pull one, run this in each database:

```sql
ALTER EXTENSION vector UPDATE;
```

Read [Upgrade](https://pgvector.jonco.dev/upgrading) first, above all for pgvector 1.0 or a new major version of Postgres.

## Help and development

- [Troubleshooting](https://pgvector.jonco.dev/troubleshooting)
- [How updates work](https://pgvector.jonco.dev/how-updates-work)
- [Maintain the project](https://pgvector.jonco.dev/maintaining)
- [Report a problem](https://github.com/jonathanmcohen/pgvector/issues)

## License

[MIT](./LICENSE). Postgres and pgvector have their own licenses. This project is not part of either.
