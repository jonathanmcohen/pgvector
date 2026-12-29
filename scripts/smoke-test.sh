#!/usr/bin/env bash
# smoke-test.sh <image> [expected-pgvector-version] [previous-image]
# Start the image and use pgvector for real. Non-zero exit = FAIL (no publish).
#
# Checks:
#   - the installed pgvector version is the expected one (default: the version
#     in the image's own label)
#   - distances for vector, halfvec, bit and sparsevec
#   - HNSW and IVFFlat indexes are built, used, and find the right row
#   - distance queries still work when Postgres JIT-compiles them
#   - with a previous image: a database made by it opens in the new image, and
#     ALTER EXTENSION vector UPDATE works. Skipped if that image does not exist.
#
# Usage: scripts/smoke-test.sh pgvector-test:18 1.0.0 ghcr.io/jonathanmcohen/pgvector:18
set -euo pipefail

IMAGE="${1:?usage: smoke-test.sh <image> [expected-version] [previous-image]}"
EXPECTED="${2:-$(docker image inspect "$IMAGE" --format '{{index .Config.Labels "com.jonco.pgvector.version"}}')}"
PREVIOUS="${3:-}"
NAME="pgvector-smoke-$$"
PASSWORD="smoke_$$_secret"

cleanup() {
  docker rm -fv "${NAME}" "${NAME}-old" "${NAME}-new" >/dev/null 2>&1 || true
}
trap cleanup EXIT

fail() { echo "FAIL: $*" >&2; exit 1; }

# start <container> <image> [docker run options...]
start() {
  local container="$1" image="$2"
  shift 2
  echo ">> starting ${image}"
  docker run -d --name "$container" \
    -e POSTGRES_PASSWORD="$PASSWORD" -e POSTGRES_DB=smoke "$@" "$image" >/dev/null

  # Gate on a real TCP query, NOT pg_isready over the socket: the entrypoint
  # first runs a temporary SOCKET-ONLY server for init scripts, then restarts.
  # Only the real server listens on TCP.
  for _ in $(seq 1 90); do
    if docker exec -e PGPASSWORD="$PASSWORD" "$container" \
        psql -h 127.0.0.1 -U postgres -d smoke -tAc 'SELECT 1' >/dev/null 2>&1; then
      return 0
    fi
    sleep 1
  done
  docker logs "$container" >&2 || true
  fail "${image} did not accept TCP connections in 90s"
}

# sql <container>: run the SQL on stdin; any error fails the script.
sql() {
  docker exec -i -e PGPASSWORD="$PASSWORD" "$1" \
    psql -h 127.0.0.1 -v ON_ERROR_STOP=1 -U postgres -d smoke -qAt
}

check_version() {
  local got
  got="$(sql "$1" <<<"SELECT extversion FROM pg_extension WHERE extname = 'vector';")"
  [ "$got" = "$EXPECTED" ] || fail "expected pgvector ${EXPECTED}, got '${got}'"
  echo ">> pgvector ${got}"
}

start "$NAME" "$IMAGE"
sql "$NAME" <<<"CREATE EXTENSION vector;"
check_version "$NAME"

echo ">> distances, indexes and JIT"
sql "$NAME" <<'SQL' || fail "the vector checks failed"
CREATE TABLE items (id serial PRIMARY KEY, embedding vector(3));
INSERT INTO items (embedding) VALUES ('[1,2,3]'), ('[4,5,6]');

-- Wide enough for the SIMD code paths.
CREATE TABLE wide AS
SELECT id, (SELECT array_agg(sin(id * i)) FROM generate_series(1, 128) i)::vector(128) AS v
FROM generate_series(1, 2000) id;

CREATE FUNCTION near(got float8, want float8, tolerance float8, what text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF got IS NULL OR abs(got - want) > tolerance THEN
    RAISE EXCEPTION '%: got %, expected %', what, got, want;
  END IF;
END $$;

DO $$
BEGIN
  IF (SELECT array_agg(id ORDER BY embedding <-> '[3,1,2]') FROM items) <> '{1,2}' THEN
    RAISE EXCEPTION 'wrong order from the L2 query';
  END IF;
  PERFORM near('[1,2,3]'::vector  <-> '[4,5,6]'::vector,  sqrt(27), 0.001, 'vector L2');
  PERFORM near('[1,2,3]'::halfvec <-> '[4,5,6]'::halfvec, sqrt(27), 0.001, 'halfvec L2');
  PERFORM near('{1:1,3:2}/3'::sparsevec <-> '{1:4}/3'::sparsevec, sqrt(13), 0.001, 'sparsevec L2');
  PERFORM near(B'1010' <~> B'1001', 2, 0, 'bit Hamming');

  -- vector and halfvec use different code, so they check each other.
  PERFORM near(max(abs((a.v <-> b.v) - (a.v::halfvec(128) <-> b.v::halfvec(128)))), 0, 0.1, 'halfvec vs vector, L2'),
          near(max(abs((a.v <#> b.v) - (a.v::halfvec(128) <#> b.v::halfvec(128)))), 0, 0.1, 'halfvec vs vector, inner product'),
          near(max(abs((a.v <=> b.v) - (a.v::halfvec(128) <=> b.v::halfvec(128)))), 0, 0.1, 'halfvec vs vector, cosine'),
          near(max(abs((a.v <+> b.v) - (a.v::halfvec(128) <+> b.v::halfvec(128)))), 0, 0.1, 'halfvec vs vector, L1')
  FROM wide a, wide b WHERE b.id = 1;
END $$;

-- Build one index at a time; it must be used, and must find row 42 from itself.
CREATE FUNCTION check_index(definition text, distance text) RETURNS void
LANGUAGE plpgsql AS $$
DECLARE
  query text := format('SELECT id FROM wide ORDER BY %s LIMIT 1', distance);
  line text;
  used boolean := false;
  found_id int;
BEGIN
  EXECUTE 'CREATE INDEX smoke_idx ON wide USING ' || definition;
  FOR line IN EXECUTE 'EXPLAIN ' || query LOOP
    used := used OR line LIKE '%smoke_idx%';
  END LOOP;
  IF NOT used THEN RAISE EXCEPTION 'index not used: %', definition; END IF;
  EXECUTE query INTO found_id;
  IF found_id IS DISTINCT FROM 42 THEN
    RAISE EXCEPTION 'index % found row %, expected 42', definition, found_id;
  END IF;
  DROP INDEX smoke_idx;
END $$;

SET enable_seqscan = off;
SELECT check_index('hnsw (v vector_l2_ops)',
  format('v <-> %L::vector(128)', (SELECT v FROM wide WHERE id = 42)));
SELECT check_index('ivfflat (v vector_l2_ops) WITH (lists = 10)',
  format('v <-> %L::vector(128)', (SELECT v FROM wide WHERE id = 42)));
SELECT check_index('hnsw ((v::halfvec(128)) halfvec_l2_ops)',
  format('v::halfvec(128) <-> %L::halfvec(128)', (SELECT v::halfvec(128) FROM wide WHERE id = 42)));
RESET enable_seqscan;

-- pgvector 1.0.0 on Alpine ended the session here (pgvector issue 1106).
SET jit = on;
SET jit_above_cost = 0;
SET jit_inline_above_cost = 0;
SET jit_optimize_above_cost = 0;
DO $$ BEGIN
  IF NOT pg_jit_available() THEN RAISE EXCEPTION 'JIT is not available, so it was not tested'; END IF;
END $$;
SELECT sum(v <-> (SELECT v FROM wide WHERE id = 1)) IS NOT NULL,
       sum(v <=> (SELECT v FROM wide WHERE id = 1)) IS NOT NULL,
       sum(v <#> (SELECT v FROM wide WHERE id = 1)) IS NOT NULL,
       sum(v <+> (SELECT v FROM wide WHERE id = 1)) IS NOT NULL
FROM wide;
SQL

if [ -n "$PREVIOUS" ]; then
  if ! reason="$(docker manifest inspect "$PREVIOUS" 2>&1 >/dev/null)"; then
    grep -qiE 'manifest unknown|no such manifest|not found' <<<"$reason" \
      || fail "could not look up ${PREVIOUS}: ${reason}"
    echo ">> no ${PREVIOUS} yet, so there is no upgrade to test"
  else
    start "${NAME}-old" "$PREVIOUS"
    sql "${NAME}-old" <<'SQL' || fail "could not prepare the old database"
CREATE EXTENSION vector;
CREATE TABLE items (id serial PRIMARY KEY, embedding vector(3));
INSERT INTO items (embedding) SELECT ARRAY[i, i + 1, i + 2]::vector(3) FROM generate_series(1, 500) i;
CREATE INDEX items_idx ON items USING hnsw (embedding vector_l2_ops);
SQL
    old="$(sql "${NAME}-old" <<<"SELECT extversion FROM pg_extension WHERE extname = 'vector';")"
    echo ">> upgrading a database from pgvector ${old}"
    docker stop "${NAME}-old" >/dev/null
    # --volumes-from: the new container opens the old container's data folder.
    start "${NAME}-new" "$IMAGE" --volumes-from "${NAME}-old"
    sql "${NAME}-new" <<<"ALTER EXTENSION vector UPDATE;"
    check_version "${NAME}-new"
    found="$(sql "${NAME}-new" <<'SQL'
SET enable_seqscan = off;
SELECT id FROM items ORDER BY embedding <-> '[42,43,44]' LIMIT 1;
SQL
)"
    [ "$found" = "42" ] || fail "after the upgrade the index found row '${found}', expected 42"
  fi
fi

echo "PASS: ${IMAGE}"
