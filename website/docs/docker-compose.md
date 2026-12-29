---
title: Docker Compose
description: Run the images with Docker Compose.
---

# Docker Compose

```yaml title="docker-compose.yml"
services:
  db:
    image: ghcr.io/jonathanmcohen/pgvector:18
    restart: unless-stopped
    environment:
      POSTGRES_PASSWORD: change_me
      POSTGRES_DB: app
    ports:
      - "5432:5432"
    volumes:
      - pgdata:/var/lib/postgresql
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U postgres -d app"]
      interval: 10s
      timeout: 5s
      retries: 5

volumes:
  pgdata:
```

Start it, then turn on pgvector:

```bash
docker compose up -d
docker compose exec db psql -U postgres -d app -c "CREATE EXTENSION IF NOT EXISTS vector;"
```

Change the password first. For real data, use a [pinned tag](./tags.md).

## Where the data goes

| Postgres | Mount the volume at |
|---|---|
| 18, 19 | `/var/lib/postgresql` |
| 15, 16, 17 | `/var/lib/postgresql/data` |

Postgres 18 moved the data folder. Versions 18 and 19 will not start if you mount a volume at the old place.

## More examples

The repository has two files you can copy:

- [One database](https://github.com/jonathanmcohen/pgvector/blob/main/examples/docker-compose.yml)
- [Every Postgres version side by side](https://github.com/jonathanmcohen/pgvector/blob/main/examples/docker-compose.all-majors.yml), on ports 5415 to 5419
