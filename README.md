# containerize

A GitHub Action that builds reproducible R/Python Docker images from package lock files.
Supports [`rv`](https://a2-ai.github.io/rv-docs/) (`rv.lock`) and [`pixi`](https://pixi.sh) (`pixi.lock`) — the lock file type is detected automatically.

## Usage

```yaml
- uses: robinsonlabuzh/containerize@main
  with:
    namespace: my-org
    image-name: my-image
```

### Inputs

| Input                | Required | Default  | Description                                                                                                                                                     |
| -------------------- | -------- | -------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `namespace`          | yes      |          | Image namespace, e.g. `my-org`                                                                                                                                  |
| `image-name`         | yes      |          | Image name, e.g. `my-image`                                                                                                                                     |
| `lock-file-dir`      | no       | `.`      | Directory containing the lock file                                                                                                                              |
| `lock-type`          | no       | auto     | `rv` or `pixi` — overrides auto-detection; required only if both lock files exist                                                                               |
| `image-tag`          | no       | `latest` | Image tag                                                                                                                                                       |
| `rv-version`         | no       | latest   | Pin rv version, e.g. `0.20.0`                                                                                                                                   |
| `rust-toolchain`     | no       |          | rv only: rustup toolchain, e.g. `1.91.0`, for locks with packages built from Rust sources (`rv sysdeps` does not report Rust). Builder-only, never in the image |
| `build-only-sysdeps` | no       |          | rv only: extra apt packages (space separated) to keep out of the runtime image                                                                                  |
| `pixi-version`       | no       | latest   | Pin pixi version, e.g. `0.41.4`                                                                                                                                 |

### Outputs

| Output  | Description                                                                 |
| ------- | --------------------------------------------------------------------------- |
| `image` | Image ref that was built, without a registry, e.g. `my-org/my-image:latest` |

The image is built without a registry prefix so it can be tagged and pushed to any registry (or several).

### Example: build and push on lock file change

```yaml
on:
  push:
    branches: [main]
    paths:
      - rv.lock
      - rproject.toml

jobs:
  build:
    runs-on: ubuntu-latest
    permissions:
      packages: write
    steps:
      - uses: actions/checkout@v6

      - uses: docker/login-action@v4
        with:
          registry: ghcr.io
          username: ${{ github.actor }}
          password: ${{ secrets.GITHUB_TOKEN }}

      - uses: robinsonlabuzh/containerize@main
        id: build
        with:
          namespace: my-org
          image-name: my-image
          image-tag: ${{ github.ref_name }}

      - run: |
          docker tag  ${{ steps.build.outputs.image }} ghcr.io/${{ steps.build.outputs.image }}
          docker push ghcr.io/${{ steps.build.outputs.image }}
```

---

## Backends

|              | [`rv`](https://github.com/A2-ai/rv) | [`pixi`](https://pixi.sh) |
| ------------ | ----------------------------------- | ------------------------- |
| Lock file    | `rv.lock`                           | `pixi.lock`               |
| Builder base | `rocker/r-ver`                      | `ghcr.io/prefix-dev/pixi` |
| Runtime base | `rocker/r-ver`                      | `debian:trixie-slim`      |

## Running locally

### rv

`rv.lock` and `rproject.toml` must be in the same directory.

```sh
./rv/build.sh --lock <path/to/rv.lock> --tag <registry/image:tag>
```

| Option         | Required | Default |
| -------------- | -------- | ------- |
| `--lock`       | yes      |         |
| `--tag`        | yes      |         |
| `--rv-version` | no       | latest  |

### pixi

`pixi.lock` and either `pixi.toml` or `pyproject.toml` must be in the same directory.

```sh
./pixi/build.sh --lock <path/to/pixi.lock> --tag <registry/image:tag>
```

| Option           | Required | Default |
| ---------------- | -------- | ------- |
| `--lock`         | yes      |         |
| `--tag`          | yes      |         |
| `--pixi-version` | no       | latest  |

Use `--` to forward extra arguments to `docker build`, e.g. `-- --no-cache`.

## Testing

```sh
bash rv/tests/test-build.sh
bash pixi/tests/test-build.sh
```
