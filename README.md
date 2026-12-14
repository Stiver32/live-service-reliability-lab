# Live Service Reliability Lab

Homelab built to practice running live service game

The "live service" is an [AzerothCore](https://www.azerothcore.org/) World of Warcraft 3.3.5a server, plus another Docker host for other game servers. Currently, everything runs on a single Proxmox VE node with a separate NAS for backups.

> This is just a personal lab, so do note that the incident write-ups are just problems I hit while building it.

---

## Architecture

```mermaid
flowchart LR
    Internet((Internet)) -->|3724, 8085, 16261-16262| Router[Home router<br/>10.0.0.1]

    subgraph Home["Home LAN · 10.0.0.0/24"]
        Router
        PC[Admin PC<br/>10.0.0.18]
        NAS[(UGREEN NAS<br/>10.0.0.26<br/>RAID 1)]
        Host[Proxmox host<br/>vmbr0 - 10.0.0.201]
    end

    subgraph Lab["Lab network - vmbr1 - 10.20.30.0/24 (NAT)"]
        Docker[docker-vm<br/>10.20.30.10<br/>game servers]
        Az[azcore<br/>10.20.30.11<br/>auth - world - MySQL]
        App[app-vm<br/>10.20.30.20<br/>C# monitor API]
        Mon[monitoring-vm<br/>10.20.30.22<br/>Prometheus - Grafana]
    end

    Router --> Host
    Host -->|DNAT + FORWARD rules| Docker
    Host -->|DNAT + FORWARD rules| Az
    App -->|TCP checks + SQL| Az
    Mon -->|scrapes| App
    Mon -->|scrapes| Docker
    Host -->|weekly VM backups · NFS| NAS
    NAS -->|nightly copy - read-only NFS| Host
```

- **Two networks** 
    -  `vmbr0` is the home LAN, and `vmbr1` is an isolated bridge with no physical port. 
    The Proxmox host routes and NATs between the two.
- **VMs can't reach home network.** 
    - `FORWARD` rules drop lab -> home traffic, except DNS -> router, and replies to connections the home side started.
- **Game ports are exposed** 
    - The host DNATs the specified game ports to the proper VM; SSH into azcore is only allowed from the admin PC.

### Address map

| Machine | IP | Role |
| --- | --- | --- |
| Home router | `10.0.0.1` | Gateway and DNS |
| Admin PC | `10.0.0.18` | DHCP-reserved; the only SSH source allowed into azcore |
| NAS | `10.0.0.26` | DHCP-reserved; backup target and home file storage |
| Proxmox host (`vmbr0`) | `10.0.0.201` | Home-network side of the host |
| Proxmox host (`vmbr1`) | `10.20.30.1` | Default gateway for lab VMs |
| docker-vm | `10.20.30.10` | Game server containers; node-exporter `9100`, cAdvisor `8080` |
| azcore | `10.20.30.11` | AzerothCore authserver `3724`, worldserver `8085`, MySQL `3306` |
| app-vm | `10.20.30.20` | C# monitor API on `5039` |
| monitoring-vm | `10.20.30.22` | Prometheus `9090` and Grafana |

---

## Repo Contents

| Folder | What it is |
| --- | --- |
| [`terraform/`](terraform/) | Proxmox VMs defined as code ([bpg/proxmox](https://registry.terraform.io/providers/bpg/proxmox/latest) provider), cloned from a cloud-init template with static IPs |
| [`monitor-api/`](monitor-api/) | ASP.NET Core API that checks AzerothCore and exposes Prometheus-style metrics, plus its systemd unit |
| [`monitoring/`](monitoring/) | Prometheus scrape config |
| [`backups/`](backups/) | Backup scripts and their systemd services and timers |
| [`network/`](network/) | Proxmox `/etc/network/interfaces`: bridges, NAT, port forwards, firewall rules |
| [`docs/incidents/`](docs/incidents/) | Incident write-ups (WIP) |
| [`docs/runbooks/`](docs/runbooks/) | Step-by-step recovery procedures (WIP) |

---

## Monitoring

The monitor API (`GET /azerothcorestatus`) returns:

```
auth_online 1
world_online 1
sql_database 1
players_online 3
```

Each check has its own `try`/`catch`, so database failures don't hide whether servers are up.
Prometheus scrapes it every 15 seconds alongside node-exporter and cAdvisor on the Docker host.

The DB password is loaded via systemd from a root-only `EnvironmentFile` (mode `400`), and the app reads it from the environment. The MySQL account it uses can only connect from app-vm.

---

## Backups and recovery

| When | Job | What it protects | Lands on |
| --- | --- | --- | --- |
| Nightly 02:30 | [`home-copy`](backups/home-copy.sh) | Home files on NAS | ZFS mirror in Proxmox host, 14 nightly snapshots |
| Nightly 03:00 | [`db-dump`](backups/db-dump.sh) | All three AzerothCore databases | azcore disk, kept 7 days, then carried to the NAS by the VM backup |
| Nightly 03:30 | [`host-config-backup`](backups/host-config-backup.sh) | Proxmox network, firewall, VM and storage config | NAS |
| Weekly | Proxmox `vzdump` | Every VM | NAS, keep last 3 |


- All the important bits are on the Proxmox host and the NAS - losing either one loses nothing.
- Mirror for drive failure, snapshots plus an off-box copy for deletions and/or ransomware.
- Proxmox mounts the home share read-only

---

## Incidents

Real problems hit while building this, incident report writeups still WIP

| # | Incident | Takeaway |
| --- | --- | --- |
| 1 | MySQL crash-looped on the restored VM during a restore test | MySQL's `bind-address` depends on the VM's IP existing; the test setup itself caused the failure |
| 2 | Nightly DB dump reported OK at 33 KB | Missing privilege aborted the dump early without a failing exit code |
| 3 | Terraform hung forever when creating VMs | Was waiting for a guest agent the template didn't have |
| 4 | Game reported down when only MySQL failed | Error checking was under a shared try, fixed by isolating checks |
| 5 | Terraform plan would have cut docker-vm from 12 GB to 4 GB RAM | Changes made in the UI drift from the code; read every plan |
| 6 | NAS refused NFS connections | "Connection refused" vs. timeout: the NFS service was never switched on |
| 7 | Firewall DNS rule never loaded | A typo and a wrong subnet hid in a rule that failed silently |


---

## Deploying

**VMs (Terraform):**

```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars   # add your Proxmox API token
terraform init
terraform plan    # read it: stop on any "destroy" or "must be replaced"
terraform apply
```

**Monitor API (on app-vm):**

```bash
dotnet publish -c Release -o ~/AzerothMonitor/publish
sudo cp azerothmonitor.service /etc/systemd/system/
# create /etc/azerothmonitor/azmonitorpassword.env with AZ_PASSWORD=..., mode 400
sudo systemctl daemon-reload
sudo systemctl enable --now azerothmonitor
curl http://localhost:5039/azerothcorestatus
```

**Backups:** copy each script to `/usr/local/bin/`, each `.service` and `.timer` to `/etc/systemd/system/`, then `systemctl enable --now <name>.timer`. Run each service once by hand and check `journalctl` for `finished OK`.

---

## Known limitations/WIP

- The Proxmox host is a single point of failure for every VM.
- Prometheus collects metrics, but nothing pages anyone when something goes down.
- Azcore was built by hand before the rest, so it's not in Terraform; the other VMs are code-managed.
- The VM template still need a guest agent so new VM's won't hang.
- No cloud copies yet
- The backup share relies on its NFS rule. Files end up world-readable on the NAS; access is restricted by allowing only the Proxmox host to mount the share.
- The azcore IP is in the code rather than in config, as of now.
- Nothing is using TLS internally

## Roadmap

- [ ] Grafana dashboards and Alertmanager alerts for auth, world and DB
- [ ] Planned failure drills: stop the worldserver, kill MySQL, fill a disk, push a bad config
- [ ] Bring a cloud-hosted game server (AWS EC2) into the same monitoring
- [ ] Add the guest agent to the VM template; bring azcore under Terraform
- [ ] Restore drills for single files and database dumps
- [ ] `deployctl`: a Python CLI for deploys with health checks and rollback
