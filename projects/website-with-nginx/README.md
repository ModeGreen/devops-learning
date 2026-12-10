# Static Site Server

[roadmap.sh project](https://roadmap.sh/projects/static-site-server): serve a static site with nginx on a VPS and deploy it with rsync.

Live: https://devops-learning.com

## What was done

- A simple static page (HTML, CSS, SVG image) in `site/`.
- nginx on the VPS (Ubuntu) serves it from its own folder in `/var/www/`.
- `deploy.sh` syncs `site/` to the server with rsync — one command to update the site.
- Own domain: `A` records for the domain and `www` point to the server (roadmap.sh project Basic DNS Setup).
- HTTPS with a Let's Encrypt certificate (certbot), HTTP redirects to HTTPS.

Values in `<angle brackets>` are placeholders.

## Files

| File | What it is |
|---|---|
| `site/` | the site itself — only this folder goes to the server |
| `deploy.sh` | rsync of `site/` to the server |
| `nginx.conf` | copy of `/etc/nginx/sites-available/website` from the server (with certbot's HTTPS lines) |

## Steps

### 1. nginx and the site folder (server)

```bash
sudo apt install nginx
sudo mkdir -p /var/www/first_website
sudo chown $USER:$USER /var/www/first_website
```

The folder belongs to the deploy user, so rsync works without `sudo`. nginx reads the files as `www-data`; the usual `644` / `755` permissions are enough.

### 2. Site config (server)

The config goes to `/etc/nginx/sites-available/website` and is turned on with a symlink — nginx reads only `sites-enabled/`:

```bash
sudo ln -s /etc/nginx/sites-available/website /etc/nginx/sites-enabled/
sudo rm /etc/nginx/sites-enabled/default
sudo nginx -t && sudo systemctl reload nginx
```

`rm` removes only the link to the default site; the file stays in `sites-available`. `nginx -t` checks the config before the reload.

### 3. Deploy (local machine)

```bash
rsync -avz --delete site/ <alias>:/var/www/first_website/
```

- The trailing slash in `site/` copies the folder's contents, not the folder itself.
- `--delete` removes files on the server that are gone locally — the server is an exact copy of `site/`.
- `-n` (dry run) shows what would change without changing anything. Worth running first, especially with `--delete`.
- `<alias>` is the host from `~/.ssh/config`, so the server address is not in the script.

### 4. Domain

At the registrar, two `A` records point to the server: `@` (the domain itself) and `www`.

```bash
dig +short devops-learning.com @<registrar_ns>   # the registrar's DNS answers at once
dig +short devops-learning.com                    # the usual resolver may keep the old answer until its TTL runs out
curl -I --resolve devops-learning.com:80:<server_ip> http://devops-learning.com   # test nginx before DNS updates
```

### 5. HTTPS (server)

```bash
sudo snap install --classic certbot
sudo ln -s /snap/bin/certbot /usr/bin/certbot
sudo certbot --nginx -d devops-learning.com -d www.devops-learning.com
```

certbot gets the certificate, adds the `listen 443 ssl` lines to the site config and a redirect from HTTP. Let's Encrypt checks that the domain points to this server, so certbot runs only after DNS shows the server's IP. Renewal runs by itself on a timer.

## Checks

| Command | Expected |
|---|---|
| `curl -I https://devops-learning.com` | `200 OK`, `Server: nginx` |
| `curl -I http://devops-learning.com` | `301`, `Location: https://…` |
| `sudo certbot renew --dry-run` (server) | `Congratulations, all simulated renewals succeeded` |
| change a file in `site/`, run `./deploy.sh` | the change is on the site |
