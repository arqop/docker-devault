# ARQOP DeVault Core image

[![Image build](https://github.com/arqop/docker-devault/actions/workflows/publish.yml/badge.svg)](https://github.com/arqop/docker-devault/actions/workflows/publish.yml)

Builds DeVault Core v1.2.1 from the pinned upstream `devault-legacy` commit `c41fda5fbd141871eec81ced1db8ea7ee3bcd2d5`. The image targets `linux/amd64`, runs as UID/GID `10001:10001`, and invokes `devaultd` directly.

- Upstream source for this deployed version: https://github.com/devaultcrypto/devault-legacy
- ARQOP source fork: https://github.com/arqop/devault-legacy
- Image recipe: https://github.com/arqop/docker-devault
- Image: `ghcr.io/arqop/devault:v1.2.1`
- P2P: TCP 33039; RPC TCP 3339 is not published
- Data directory: `/home/devault/.devault`

## Build on Elias

```sh
docker build --platform linux/amd64 -t ghcr.io/arqop/devault:v1.2.1 .
docker run --rm ghcr.io/arqop/devault:v1.2.1 --version
```

Pushing tag `v1.2.1` runs the image build and smoke check, then publishes the versioned image and `latest` to GHCR.

## Configuration

This image does not generate RPC credentials or rewrite node configuration. Create `devault.conf` in the mounted data directory before first startup. Include `server=1`, a unique `rpcuser` and `rpcpassword`, `rpcport=3339`, and `port=33039`. Bind RPC only as needed inside the Compose network; do not publish RPC on the host.

## Existing data

Stop the old daemon cleanly before copying the complete datadir, including wallet files, block data, indexes, config, and rewards. Preserve a verified rollback copy and set the copied files to UID/GID 10001. This image packages the same v1.2.1 commit as the existing Elias daemon; it does not upgrade DeVault's consensus or wallet software. The default command includes `-bypasspassword`, which is required for the existing wallet created with DeVault's blank default passphrase. Keep this setting with that wallet.

The Docker recipe is MIT licensed. The upstream license notice is in `licenses/upstream-COPYING`.
