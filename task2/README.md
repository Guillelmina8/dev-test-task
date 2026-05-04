# Task 2 — Ghost Blog on Hetzner VPS via Cloudflare Tunnel

Deploys a [Ghost](https://ghost.org/) blog on a Hetzner Cloud VPS. Ghost and cloudflared are installed automatically on first boot via cloud-init. All traffic goes through a [Cloudflare Tunnel](https://developers.cloudflare.com/cloudflare-one/connections/connect-networks/) — no public SSH access.

## Architecture

```
Your machine
    │
    │  hcloud API (HTTPS)
    ▼
Hetzner VPS
    ├── UFW firewall: only ports 80 & 443 open
    ├── Ghost (Docker) — listens on localhost:2368
    └── cloudflared — outbound tunnel to Cloudflare
            │
            │  encrypted outbound connection
            ▼
        Cloudflare Edge
            ├── ghost.<domain>  →  Ghost blog (public)
            └── ssh.<domain>    →  SSH (private, via Cloudflare Access)
```

Port 22 is blocked by UFW. SSH is only reachable through the Cloudflare Tunnel.

## Prerequisites

| Tool | Purpose | Install |
|------|---------|---------|
| `hcloud` CLI | Create Hetzner VPS | [hetznercloud/cli](https://github.com/hetznercloud/cli/releases) |
| Hetzner account | VPS hosting | [console.hetzner.cloud](https://console.hetzner.cloud/) |
| Cloudflare account | Tunnel + DNS | [dash.cloudflare.com](https://dash.cloudflare.com/) — free plan is sufficient |
| A domain on Cloudflare | Public hostname for Ghost and SSH | Add it in Cloudflare dashboard |

## Step 1 — Get a Hetzner API Token

1. Go to [Hetzner Cloud Console](https://console.hetzner.cloud/) → your project → **Security → API Tokens**
2. Create a token with **Read & Write** permissions

## Step 2 — Create a Cloudflare Tunnel

1. Go to [Cloudflare Zero Trust](https://one.dash.cloudflare.com/) → **Networks → Tunnels**
2. Click **Create a tunnel** → choose **Cloudflared**
3. Give it a name (e.g. `ghost-blog`) and save
4. Copy the tunnel token — this is your `CF_TUNNEL_TOKEN`
5. Copy the tunnel UUID — this is your `CF_TUNNEL_ID` (shown in the tunnel list)

## Step 3 — Deploy

```bash
cd task2
cp .env.example .env
```

Edit `.env` and fill in your credentials. For full one-click deployment (Cloudflare hostnames configured automatically), also fill in the optional variables.

Then run:

```bash
bash deploy.sh
```

Cloud-init installs Ghost and cloudflared on the VPS automatically (~2 min). If the optional Cloudflare API vars are set, public hostnames are configured automatically too.

## Step 4 — Connect

### Ghost blog

Open `https://ghost.<your-domain>` in the browser.
Set up your blog at `https://ghost.<your-domain>/ghost`.

### SSH via Cloudflare Tunnel

Install `cloudflared` locally:

```bash
# macOS
brew install cloudflared

# Linux
curl -fsSL https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-amd64 \
  -o /usr/local/bin/cloudflared && chmod +x /usr/local/bin/cloudflared
```

Add to `~/.ssh/config`:

```
Host ssh.<your-domain>
    ProxyCommand cloudflared access ssh --hostname %h
    User root
```

Connect:

```bash
ssh ssh.<your-domain>
```

## Cleanup

```bash
HCLOUD_TOKEN="${HETZNER_API_TOKEN}" hcloud server delete ghost-blog
```
