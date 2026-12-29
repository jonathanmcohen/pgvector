---
title: Verify an image
description: Check that an image was built by this repository.
---

# Verify an image

Every image is signed when it is published. You can check that it came from this repository, and see what is inside it. You need [cosign](https://docs.sigstore.dev/cosign/system_config/installation/).

## Check the signature

```bash
cosign verify ghcr.io/jonathanmcohen/pgvector:18 \
  --certificate-identity "https://github.com/jonathanmcohen/pgvector/.github/workflows/build-and-publish.yml@refs/heads/main" \
  --certificate-oidc-issuer "https://token.actions.githubusercontent.com"
```

An error means the signature is missing or does not match. Do not use that image.

## See what is inside

Each image has a software list (an SBOM), signed the same way:

```bash
cosign verify-attestation ghcr.io/jonathanmcohen/pgvector:18 \
  --type spdxjson \
  --certificate-identity "https://github.com/jonathanmcohen/pgvector/.github/workflows/build-and-publish.yml@refs/heads/main" \
  --certificate-oidc-issuer "https://token.actions.githubusercontent.com" \
  | jq -r '.payload' | base64 -d | jq '.predicate'
```

## Security checks

An image is not published if it has a serious flaw in its Alpine packages that already has a fix.

Scanners may also report flaws in `gosu`, a small tool that comes with the official Postgres image. Those do not block publishing, because this project does not build `gosu`.
