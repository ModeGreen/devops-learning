# SSH Remote Server Setup

[roadmap.sh project](https://roadmap.sh/projects/ssh-remote-server-setup): set up a remote Linux server and configure SSH access to it.

## What was done

- Rented a VPS with Ubuntu (1 vCPU, 2 GB RAM).
- Created two SSH key pairs on the local machine (WSL) and added both public keys to the server.
- Connected to the server with each key separately.
- Added a host alias to `~/.ssh/config`, so the connection is just `ssh <alias>`.
- Installed `fail2ban` against password brute force (stretch goal).
- Beyond the task: created a regular user with `sudo`, turned off root login and password login.

Values in `<angle brackets>` are placeholders. Private keys never leave the local machine and are not in this repository.

## Steps

### 1. Two key pairs (local machine)

```bash
ssh-keygen -t ed25519 -f ~/.ssh/key1
ssh-keygen -t ed25519 -f ~/.ssh/key2
```

`-f` sets the file name, so keys that already exist in `~/.ssh` are not overwritten.

### 2. Public keys on the server

Each public key (`.pub`) is one line in `~/.ssh/authorized_keys` on the server, for example:

```bash
ssh-copy-id -i ~/.ssh/key1.pub root@<server_ip>
ssh-copy-id -i ~/.ssh/key2.pub root@<server_ip>
```

### 3. Connect with each key

```bash
ssh -i ~/.ssh/key1 -o IdentitiesOnly=yes <user>@<server_ip>
ssh -i ~/.ssh/key2 -o IdentitiesOnly=yes <user>@<server_ip>
```

`IdentitiesOnly=yes` makes ssh try only the given key, so each key is really tested on its own.

### 4. Alias in `~/.ssh/config`

```
Host <alias>
    HostName <server_ip>
    User <user>
    IdentityFile ~/.ssh/key1
    IdentitiesOnly yes
```

`ssh -G <alias>` prints the settings ssh will actually use.

### 5. fail2ban

```bash
sudo apt install fail2ban
systemctl status fail2ban
sudo fail2ban-client status sshd
```

On Ubuntu the `sshd` jail is on right after install. Own settings go to `/etc/fail2ban/jail.local`, not `jail.conf` — a package update overwrites `jail.conf`.

### 6. Regular user and SSH hardening

As root on the server:

```bash
adduser <user>
usermod -aG sudo <user>
mkdir -p /home/<user>/.ssh
cp /root/.ssh/authorized_keys /home/<user>/.ssh/
chown -R <user>:<user> /home/<user>/.ssh
chmod 700 /home/<user>/.ssh
chmod 600 /home/<user>/.ssh/authorized_keys
```

The owner must be the user: a root-owned `authorized_keys` cannot be read by the user, and key login fails.

`/etc/ssh/sshd_config.d/10-hardening.conf`:

```
PasswordAuthentication no
KbdInteractiveAuthentication no
PermitRootLogin no
```

```bash
sudo sshd -t && sudo systemctl reload ssh
```

Why a separate file: the main `sshd_config` includes `sshd_config.d/*.conf` at the top, and sshd takes the first value it finds. Cloud images often ship `50-cloud-init.conf` with `PasswordAuthentication yes`; a file named `10-…` is read before it and wins.

The root session stays open until the new login works in a second terminal.

## Checks

| Command (local machine) | Expected |
|---|---|
| `ssh <alias>` | logged in as the regular user |
| `ssh root@<server_ip>` | `Permission denied (publickey)` |
| `ssh -o PubkeyAuthentication=no <alias>` | `Permission denied (publickey)` |
