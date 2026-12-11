# Website in Docker

The static site from [website-with-nginx](../website-with-nginx/) packed into a Docker image and served by nginx inside a container.

## What was done

- `Dockerfile` based on the official `nginx` image.
- The site files from `site/` are copied into `/usr/share/nginx/html/` — the folder the official image serves by default, so no nginx config is needed.
- The container runs in the background with a published port; the site opens at `http://localhost:8080`.
- On the VPS the container runs with Docker Compose behind nginx on the host, which keeps HTTPS (Let's Encrypt).

## Files

| File | What it is |
|---|---|
| `Dockerfile` | the image: official nginx + the site files |
| `site/` | the site itself (copy of `website-with-nginx/site`) |
| `docker-compose.yaml` | how the container runs on the VPS: build, port, restart policy |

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

## On the VPS with Docker Compose

```
browser → VPS :443 (nginx on the host, HTTPS) → 127.0.0.1:<port> → container :80 (nginx with the site)
```

```yaml
services:
  website:
    image: website_image
    restart: unless-stopped
    build: .
    ports:
      - "127.0.0.1:<port>:80"
```

- The port is published on `127.0.0.1` only. Docker opens published ports bypassing `ufw`, so a plain `<port>:80` would make the container reachable from the internet, past HTTPS.
- `restart: unless-stopped` brings the container back after a crash or a server reboot, but not after a manual `docker compose stop`.
- Docker Engine is installed from Docker's official apt repository.

### Deploy

```bash
rsync -avz ./ <alias>:~/website-in-docker/   # local machine
docker compose up -d --build                 # on the VPS, in ~/website-in-docker
```

`--build` is needed only when the `Dockerfile` or the site files change; after a change to the compose file `docker compose up -d` recreates the container.

### nginx on the host

The HTTPS server block sends requests to the container instead of serving files from `/var/www`:

```nginx
location / {
    proxy_pass http://127.0.0.1:<port>;
}
```

Port 80 stays only in the redirect block that certbot created. Two server blocks with the same `server_name` on the same port make `nginx -t` warn `conflicting server name`, and the second block is ignored.

Values in `<angle brackets>` are placeholders.
