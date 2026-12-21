# VM Setup (Ubuntu 22.04/24.04)

## 1. Create the VM
Any provider (AWS EC2, Azure, GCP, DigitalOcean). Minimum 1 vCPU / 2 GB RAM / 20 GB disk.
Open inbound ports in the cloud firewall: **22** (SSH), **5000** (app), **3000** (Grafana), **9090** (Prometheus). Restrict 22 to your IP if possible.

## 2. Install Docker + Compose
```bash
sudo apt update && sudo apt -y upgrade
sudo apt -y install ca-certificates curl git ufw
curl -fsSL https://get.docker.com | sudo sh
sudo systemctl enable --now docker
docker compose version
```

## 3. Create a dedicated deploy user
```bash
sudo adduser --disabled-password --gecos "" deploy
sudo usermod -aG docker deploy
sudo mkdir -p /opt/releaseguard && sudo chown -R deploy:deploy /opt/releaseguard
```

## 4. Secure SSH (key-only)
On your **local machine** generate a key dedicated to CI:
```bash
ssh-keygen -t ed25519 -f releaseguard_deploy -C "github-actions-deploy" -N ""
```
On the VM:
```bash
sudo mkdir -p /home/deploy/.ssh
sudo tee -a /home/deploy/.ssh/authorized_keys < releaseguard_deploy.pub
sudo chown -R deploy:deploy /home/deploy/.ssh
sudo chmod 700 /home/deploy/.ssh && sudo chmod 600 /home/deploy/.ssh/authorized_keys
```
Harden `/etc/ssh/sshd_config` (**test the key login in a second terminal before restarting sshd**):
```
PasswordAuthentication no
PermitRootLogin no
PubkeyAuthentication yes
```
```bash
sudo systemctl restart ssh
sudo ufw allow OpenSSH && sudo ufw allow 5000/tcp && sudo ufw allow 3000/tcp && sudo ufw allow 9090/tcp
sudo ufw --force enable
```

## 5. Put the project on the VM
```bash
sudo -iu deploy
cd /opt/releaseguard
git clone https://github.com/f2024-0283-ui/ReleaseGuard.git .
cp .env.example .env
chmod +x scripts/*.sh
```
`.env` must contain at least:
```
GHCR_OWNER=f2024-0283-ui
IMAGE_TAG=latest
```
`compose.yaml` (Member 2) must reference the image as
`ghcr.io/${GHCR_OWNER}/releaseguard:${IMAGE_TAG}` and use the service name set in `APP_SERVICE` (default `web`).

## 6. GitHub secrets (Member 3 adds these)
| Secret | Value |
|---|---|
| `VM_HOST` | VM public IP |
| `VM_USER` | `deploy` |
| `VM_SSH_KEY` | contents of `releaseguard_deploy` (private key) |
| `VM_KNOWN_HOSTS` | output of `ssh-keyscan -H <VM_IP>` |
