# Website in Docker

The static site from [website-with-nginx](../website-with-nginx/) packed into a Docker image and served by nginx inside a container.

## What was done

- `Dockerfile` based on the official `nginx` image.
- The site files from `site/` are copied into `/usr/share/nginx/html/` — the folder the official image serves by default, so no nginx config is needed.
- The container runs in the background with a published port; the site opens at `http://localhost:8080`.

## Files

| File | What it is |
|---|---|
| `Dockerfile` | the image: official nginx + the site files |
| `site/` | the site itself (copy of `website-with-nginx/site`) |

## How it works

```dockerfile
FROM nginx:latest
COPY site/ /usr/share/nginx/html/
```

- nginx is not installed on the host — it comes inside the image. The host only needs Docker.
- `COPY` sees only the build context (the folder `docker build` runs in), so `site/` is kept next to the `Dockerfile`.
- For a directory, `COPY` copies its contents, not the directory itself — with or without the trailing slash.

## Run

```bash
docker build -t website .
docker run -d --name website -p 8080:80 website
```

- `-d` runs the container in the background.
- `-p 8080:80` publishes the port: requests to port 8080 on the host go to port 80 in the container.

## Manage

```bash
docker ps               # running containers
docker logs website     # nginx output and access log
docker stop website     # stop the container
docker rm website       # remove it
```

In the logs, requests come from the Docker network gateway, not from the real client address, because they arrive through the published port.
