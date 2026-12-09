# DevOps Learning Log

My hands-on journey to becoming a DevOps engineer, following the [roadmap.sh DevOps path](https://roadmap.sh/devops).

Every exercise, script and small project from my learning lives here, committed as I go.

## Environment

- Windows 11 + WSL2 (Ubuntu)
- Python 3
- Git
- VS Code with the WSL extension

## Structure

| Folder | Topic |
|---|---|
| `day1/` | Linux terminal basics: navigation, files and directories, output redirection |
| `day2/` | Python basics: variables, types, user input, f-strings, conditionals |
| `day3/` | Python loops and collections: checking multiple servers, Nagios exit codes (tasks 4–5) |
| `day4/` | Python functions with tests, reading server lists from files, writing a report log (tasks 6–7) |
| `day5/` | Python modules: real disk usage via `shutil`, thresholds from environment variables, `pathlib`, `subprocess` (task 8) |
| `day6/` | Python error handling with `try/except`; web server access log analysis (tasks 9–10) |
| `day7/` | Linux: managing files and directories, viewing logs with `cat`, `less`, `head`, `tail` (tasks 11–12) |
| `day8/` | Editing configs in `nano`; Python `venv`, `pip` and YAML config validation (tasks 13–14) |
| `day9/` | Linux file permissions with `chmod` (task 15) |
| `day10/` | Python and the GitHub REST API: `requests`, JSON (task 16) |
| `day11/` | Linux users, groups, `sudo`, `chown`: a system user for a service (task 17) |
| `day12/` | Searching files and logs with `grep` and `find` (task 18) |
| `day13/` | Git branches, merges and conflict resolution; debugging a buggy Python script (tasks 19–20) |
| `day14/` | Output redirection and pipes: log reports with `cut`, `sort`, `uniq` (task 21) |
| `day15/` | Linux processes: `ps`, `pgrep`, `top`, `kill` and signals (task 22) |
| `day16/` | Linux package management with `apt`: updating the system, installing and purging packages (task 24) |
| `day18/` | `disk_alert.py` on real disks: `findmnt` JSON output via `subprocess`, filtering real devices, error handling (task 25) |
| `day19/` | Linux services with `systemd`: `systemctl` status, start/stop, enable, troubleshooting with `journalctl` (task 26) |
| `day20/` | `disk_alert.py` with a YAML config: per-disk thresholds, ignore list, config validation, `venv` + PyYAML (task 27) |
| `day21/` | Bash scripting basics: variables, script arguments, exit codes, `if` conditions — a Nagios-style health check for a service, run on a home Ubuntu Server (task 28) |
| `day22/` | `disk_alert.py` on a home Ubuntu Server: venv from `requirements.txt`, checking which mounts are real disks, a run history log (`history.log`) with time, host and status, cron-style runs via the venv Python (task 29) |
| `day23/` | Bash loops and arithmetic: a test runner for `disk_v3.py` (`for` over test files, counters with `$(( ))`, PASS/FAIL report and an exit code for CI) and `wait_ready.sh` — a `while` loop that waits for a service ready file with a timeout (task 30) |
| `day24/` | Server resources on a home Ubuntu Server: memory from `free` and `/proc/meminfo` (available vs free, swap), CPU load average vs `nproc`, CPU temperature from `/sys/class/thermal`; `temps.sh` prints every sensor in °C (task 31) |
| `day25/` | Ports and HTTP checks on a home Ubuntu Server: who listens where (`ss -tlnp`, port mapping in `docker ps`), status codes and redirects with `curl -i`; `check_http.sh` checks a URL by its HTTP status code, with a timeout and curl exit codes for "no response" (task 33) |
| `day26/` | Networking basics on a home Ubuntu Server: interfaces (`ip -br addr`), the routing table and the default gateway (`ip route`, `ip route get`), `ping` and `tracepath`; `net_diag.sh` finds where the network breaks — the gateway, the internet by IP or DNS (task 41) |
| `day27/` | IPv4 addressing on a home Ubuntu Server: prefixes and subnet masks, private, shared (CGNAT, Tailscale) and public ranges, NAT and the public address; `addr_report.py` parses `ip -j addr` and shows each IPv4 address with its network and kind using Python's `ipaddress` (task 42) |
| `day28/` | DNS on a home Ubuntu Server: how a name becomes an address (`/etc/hosts`, `systemd-resolved` and `resolvectl`, Tailscale MagicDNS and split DNS), `A` and `CNAME` records, TTL and caching, reading `dig` output; `dns_check.sh` asks several public resolvers whether a name points to the expected address — the check to run after changing a DNS record (task 44) |
| `day29/` | HTTPS and TLS: what TLS protects, certificates and the chain of trust, the three checks a client makes (chain, name, date), SNI; reading `curl -v` output; `cert_check.sh` tells whether a site's certificate can be trusted and, if not, why: expired, self-signed or issued for another name (task 46) |

## roadmap.sh projects

| Folder | Project |
|---|---|
| `projects/ssh-remote-server-setup/` | [SSH Remote Server Setup](https://roadmap.sh/projects/ssh-remote-server-setup): a VPS with two SSH key pairs, a host alias, `fail2ban`, a regular `sudo` user, root and password login turned off |

## Highlights

### `day2/disk_v2.py` — disk usage checker

A small CLI script that reports disk usage for a server and assigns a status:

- **OK** — below 75%
- **WARNING** — 75% and above
- **CRITICAL** — 90% and above

It validates input (capacity must be positive, used space must be within capacity) and exits with code `1` on invalid data, so it can be used in automation.

```bash
python3 day2/disk_v2.py
```

## Progress

- [x] Development environment (WSL2, VS Code, Git)
- [x] Linux terminal basics
- [x] Python: variables, types, conditionals
- [x] Python: loops, functions, files, error handling
- [x] Python: virtual environments, YAML configs, REST APIs
- [x] Linux: permissions, users and groups, search, pipes, processes, packages, services
- [x] Git & GitHub workflow: branches, merges, conflicts, pull requests
- [x] Bash scripting
- [ ] Networking, SSH, Nginx
- [ ] Docker
- [ ] CI/CD (GitHub Actions)
- [ ] Cloud & Infrastructure as Code (Terraform, Ansible)
- [ ] Monitoring (Prometheus, Grafana)
