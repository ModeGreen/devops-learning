# Basic Dockerfile

[roadmap.sh project](https://roadmap.sh/projects/basic-dockerfile): build a Docker image from `alpine:latest` that prints a greeting and exits.

## What was done

- `Dockerfile` based on Alpine Linux (`FROM alpine` — the `latest` tag is used by default).
- `CMD` prints `Hello, Captain!` and the container exits.
- Stretch goal: the name comes from the `PC_NAME` environment variable (`Captain` by default) and can be changed at run time.

## Files

| File | What it is |
|---|---|
| `Dockerfile` | the image: base image, default name, command to run |

## How it works

```dockerfile
FROM alpine
ENV PC_NAME="Captain"
CMD ["sh", "-c", "echo \"Hello, $PC_NAME!\""]
```

- A container runs one command and stops when that command ends. Here the command is `echo`.
- `CMD` in the exec form (`["..."]`) does not start a shell, so `$PC_NAME` would not be replaced. `sh -c` runs the command through a shell to expand the variable. Alpine has `sh`, not `bash`.
- `ENV` sets the default name inside the image; `docker run -e` overrides it.

## Run

```bash
docker build -t basic-dockerfile .
docker run --rm basic-dockerfile
# Hello, Captain!
docker run --rm -e PC_NAME=Artemio basic-dockerfile
# Hello, Artemio!
```

`--rm` removes the container after it exits.
