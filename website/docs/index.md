---
slug: /
title: Get started
description: Run Postgres with pgvector already installed.
---

# Postgres with pgvector, ready to run

These are Docker images of Postgres with the [pgvector](https://github.com/pgvector/pgvector) extension already installed. pgvector lets Postgres store vectors, such as AI embeddings, and find the closest ones.

- Postgres 15, 16, 17, 18 and 19
- Intel and AMD (`amd64`) and Arm (`arm64`)
- Built on the official Postgres Alpine images
- Signed, with a list of the software inside

## Start a database

```bash
docker run --name pg -d \
  -e POSTGRES_PASSWORD=change_me \
  -p 5432:5432 \
  -v pgdata:/var/lib/postgresql \
  ghcr.io/jonathanmcohen/pgvector:18
```

Your data is kept in the `pgdata` volume. For Postgres 15, 16 or 17 the volume goes [in a different place](./docker-compose.md#where-the-data-goes).

## Turn on pgvector

Do this once in each database that needs it:

```bash
docker exec pg psql -U postgres -c "CREATE EXTENSION IF NOT EXISTS vector;"
```

## Try it

Open a prompt with `docker exec -it pg psql -U postgres`, then run:

```sql
CREATE TABLE items (id serial PRIMARY KEY, embedding vector(3));
INSERT INTO items (embedding) VALUES ('[1,2,3]'), ('[4,5,6]');

SELECT id, embedding <-> '[3,1,2]' AS distance
FROM items
ORDER BY distance
LIMIT 5;
```

You get both rows, closest first.

## Next

- [Use Docker Compose](./docker-compose.md)
- [Choose a tag](./tags.md) before you use this for real data
- [The pgvector guide](https://github.com/pgvector/pgvector#readme) covers indexes, distance types and tuning

The images work like the [official Postgres image](https://hub.docker.com/_/postgres), with the same settings.
