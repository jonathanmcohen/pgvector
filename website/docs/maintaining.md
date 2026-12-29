---
title: Maintain the project
description: Notes for working on this repository.
---

# Maintain the project

## What is where

| Path | What it is |
|---|---|
| `manifest.json` | The versions: Postgres, pgvector, base image digests, and where `:latest` points |
| `Dockerfile.template` | The Dockerfile every version is made from |
| `variants/` | The generated Dockerfiles. Do not edit them |
| `scripts/render-dockerfiles.sh` | Makes `variants/` from the two files above |
| `scripts/check-upstream.sh` | Looks for new versions |
| `scripts/smoke-test.sh` | Tests an image |
| `scripts/prune-ghcr.sh` | Deletes old, untagged images. Run by hand |
| `website/` | This site |

## Change an image

1. Edit `Dockerfile.template` or `manifest.json`.
2. Run `scripts/render-dockerfiles.sh`. It needs `jq`.
3. Build and test one version:

   ```bash
   docker build -f variants/18/Dockerfile -t pgvector-test:18 .
   scripts/smoke-test.sh pgvector-test:18
   ```

4. Open a pull request with the generated files included.

## Merging to main publishes images

A merge to `main` rebuilds and publishes every image, unless it only changes:

- Markdown files, `LICENSE` or `examples/`
- this site or its workflow
- the Dependabot settings

For any other change that should not publish, such as a script fix, put `[skip ci]` in the squash commit title. This also skips the update of this site.

## Update GitHub Actions

Dependabot opens one pull request a week for actions, with `[skip ci]` in the title. Check that it is still there when you merge. The new versions are used in the next publish.

**Two actions are updated by hand:** `sigstore/cosign-installer` and `anchore/sbom-action`. They run after the tags have moved, so a broken version would leave images unsigned.

1. Update one of them in its own pull request.
2. Merge it without `[skip ci]` anywhere in the commit message.
3. Watch the publish. The signing and SBOM steps must pass for every Postgres version.

Version 4 of `cosign-installer` stores signatures in a new format. Check it with the commands in [Verify an image](./verify.md).

## Delete old images

`scripts/prune-ghcr.sh` lists the images that no tag uses. Add `--apply` to delete them.

Do not use GitHub's own "delete untagged versions" button. It also deletes parts of images that are still in use. The notes at the top of the script explain what to check first.

## Work on this site

```bash
cd website
npm ci
npm start
```

Pull requests that change the site build it as a check. Merging publishes it.
