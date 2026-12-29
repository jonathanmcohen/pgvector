---
title: Upgrade
description: Move to a new pgvector or Postgres version.
---

# Upgrade

Back up your database first:

```bash
docker exec pg pg_dumpall -U postgres > backup.sql
```

## A new pgvector version

A new image brings the new pgvector files, but each existing database stays on the old version until you update it.

1. Pull the new image and recreate the container.
2. Run this in every database that uses pgvector:

   ```sql
   ALTER EXTENSION vector UPDATE;
   ```

3. Check the version:

   ```sql
   SELECT extversion FROM pg_extension WHERE extname = 'vector';
   ```

### Moving to pgvector 1.0

pgvector 1.0 changes two defaults, which can change the speed and results of your searches:

- **HNSW indexes** now keep scanning until they find enough rows. Queries that filter by distance can get slower.
- **IVFFlat indexes** now search more lists by default. Results are more complete, but searches can take longer.

To keep the old behavior:

```sql
ALTER DATABASE app SET hnsw.iterative_scan = off;
ALTER DATABASE app SET ivfflat.probes = 1;
```

Read the [pgvector upgrade notes](https://github.com/pgvector/pgvector#upgrade-notes) before you upgrade.

## A new minor Postgres version

For example, 17.11 to 17.12. Pull the new image and recreate the container. Your data stays as it is.

## A new major Postgres version

For example, 17 to 18. The new version cannot open the old data folder, so you copy the data across:

1. Back up with the command at the top of this page.
2. Stop the old container. Keep its volume.
3. Start the new version with a **new, empty volume**, mounted at [the right place](./docker-compose.md#where-the-data-goes).
4. Load the backup:

   ```bash
   docker exec -i pg psql -U postgres < backup.sql
   ```

   An error that the `postgres` role already exists is expected.

5. Check your data, then delete the old volume when you are sure.
