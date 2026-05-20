# Tugas Kelompok #1 — Wazuh SIEM + DDoS PoC di Azure

Panduan lengkap deploy arsitektur Wazuh (1 Manager + 2 Agent) di Azure Student Free Tier, lalu melakukan simulasi DDoS untuk menguji kemampuan deteksi SIEM.

---

## 🎯 Ringkasan Tugas

| # | Tahap | Output |
|---|-------|--------|
| 1 | Perencanaan & Desain Arsitektur | Diagram arsitektur |
| 2 | Deployment Azure Infrastructure | 3 VM aktif (1 Manager, 2 Agent) |
| 3 | Instalasi & Integrasi Wazuh | Dashboard menampilkan semua agent `Active` |
| 4 | Setup Target Service & Logging | Nginx + log diteruskan ke Wazuh |
| 5 | Simulasi DDoS (PoC) | Trafik flooding dari attacker VM |
| 6 | Detection & Alert Analysis | Screenshot alert + analisis |

---

## 🏗️ Arsitektur Sistem

```
                     ┌──────────────────────────┐
                     │   Wazuh Manager + Dash   │
                     │   (VM-1, Ubuntu 22.04)   │
                     │   Port: 1514, 1515, 443  │
                     └────────────┬─────────────┘
                                  │
                ┌─────────────────┼─────────────────┐
                │                                   │
        ┌───────▼────────┐                  ┌───────▼────────┐
        │ Wazuh Agent 1  │                  │ Wazuh Agent 2  │
        │ (VM-2, Nginx)  │                  │ (VM-3, Nginx)  │
        │ Target service │                  │ Target service │
        └───────▲────────┘                  └───────▲────────┘
                │                                   │
                └──────────────┬────────────────────┘
                               │
                       ┌───────▼────────┐
                       │  Attacker VM   │
                       │ (hping3/locust)│
                       └────────────────┘
```

**Spesifikasi VM (Free Tier friendly):**

| VM | Role | Size | OS | Disk |
|----|------|------|----|------|
| `wazuh-manager` | Manager + Indexer + Dashboard | Standard_B2s (2 vCPU, 4GB) | Ubuntu 22.04 LTS | 30 GB |
| `wazuh-agent-1` | Target Nginx | Standard_B1s (1 vCPU, 1GB) | Ubuntu 22.04 LTS | 30 GB |
| `wazuh-agent-2` | Target Nginx | Standard_B1s (1 vCPU, 1GB) | Ubuntu 22.04 LTS | 30 GB |
| `attacker` *(opsional, bisa dari laptop)* | Penyerang DDoS | Standard_B1s | Ubuntu 22.04 LTS | 30 GB |

> **Note:** Wazuh Manager butuh ≥ 4GB RAM. Kalau credit terbatas, jalankan VM hanya saat dipakai dan **stop (deallocate)** setelahnya.

---

## ✅ Prasyarat

- Akun Azure for Students aktif (https://azure.microsoft.com/free/students)
- Azure CLI ter-install lokal: `az --version`
- SSH key: `~/.ssh/id_rsa.pub` (kalau belum ada: `ssh-keygen -t rsa -b 4096`)
- Bash / WSL / Git Bash (untuk menjalankan script `.sh`)

---

## 🚀 Langkah Pengerjaan

### Step 1 — Login & Setup Azure

```bash
az login
az account show --query "{name:name, id:id}"
```

### Step 2 — Deploy Infrastruktur

```bash
chmod +x scripts/*.sh
./scripts/01-azure-deploy.sh
```

Script akan:
- Membuat Resource Group `rg-wazuh-poc`
- Membuat VNet + Subnet + NSG
- Provision 3 VM (manager + 2 agent)
- Membuka port: 22 (SSH), 80/443 (HTTP), 1514–1515 (Wazuh), 9200, 55000

Output akhir berupa file `inventory.txt` berisi public IP semua VM.

### Step 3 — Install Wazuh Manager

```bash
# SSH ke VM manager
ssh azureuser@20.212.106.11

# Di dalam VM, jalankan:
curl -sO https://raw.githubusercontent.com/yourrepo/scripts/02-install-wazuh-manager.sh
# atau copy script lokal:
scp scripts/02-install-wazuh-manager.sh azureuser@20.212.106.11:~
ssh azureuser@20.212.106.11 'sudo bash 02-install-wazuh-manager.sh'
```

Setelah selesai, akses dashboard:
```
https://20.212.106.11
user: admin
pass: (dicetak di akhir script)
```

### Step 4 — Install Wazuh Agent di VM Target

> **Catatan:** `MANAGER_IP` di sini adalah **private IP** dari VM manager (misalnya `10.0.0.4`), bukan public IP. Agent berkomunikasi dengan manager melalui VNet internal (port 1514/1515), sehingga gunakan private IP agar koneksi lebih stabil dan tidak bergantung pada NSG public.
```bash
# Ambil enrollment IP & password dari manager
MANAGER_IP=10.10.1.4

# Untuk tiap agent VM:
scp scripts/03-install-wazuh-agent.sh azureuser@20.212.25.217:~
ssh azureuser@20.212.25.217 "sudo MANAGER_IP=$MANAGER_IP AGENT_NAME=agent-01 bash 03-install-wazuh-agent.sh"
```
```bash
# Ambil enrollment IP & password dari manager
MANAGER_IP=10.10.1.4

# Untuk tiap agent VM:
scp scripts/03-install-wazuh-agent.sh azureuser@4.194.3.48:~
ssh azureuser@4.194.3.48 "sudo MANAGER_IP=$MANAGER_IP AGENT_NAME=agent-02 bash 03-install-wazuh-agent.sh"
```

Verifikasi di dashboard Wazuh → **Agents** → status harus `Active`.

### Step 5 — Setup Target Service (Nginx) & Logging

# Jalankan di KEDUA agent (agent-1 dan agent-2), karena keduanya jadi target Nginx

# Agent 1:
scp scripts/04-setup-target-service.sh azureuser@20.212.25.217:~

ssh azureuser@20.212.25.217 'sudo bash 04-setup-target-service.sh'

# Agent 2:
scp scripts/04-setup-target-service.sh azureuser@4.194.3.48:~

ssh azureuser@4.194.3.48 'sudo bash 04-setup-target-service.sh'
```

Script ini:
- Install Nginx
- Aktifkan log akses (`/var/log/nginx/access.log`)
- Tambahkan blok `<localfile>` ke `ossec.conf` agent supaya log Nginx ikut dikirim
- Restart agent

### Step 6 — Tambahkan Custom Rules DDoS di Manager

```bash
scp wazuh/local_rules.xml azureuser@20.212.106.11:~
ssh azureuser@20.212.106.11 'sudo cp ~/local_rules.xml /var/ossec/etc/rules/local_rules.xml && sudo systemctl restart wazuh-manager'
```

### Step 7 — Jalankan Simulasi DDoS (PoC)

```bash
# Dari attacker VM atau laptop:
TARGET=20.212.25.217 ./scripts/05-ddos-simulation.sh

TARGET=4.194.3.48  ./scripts/05-ddos-simulation.sh
```

Script menyediakan tiga mode:
1. **HTTP Flood** (`hping3` / `ab`)
2. **SYN Flood** (`hping3 --flood -S`)
3. **Slowloris** (`slowhttptest`)

### Step 8 — Analisis Detection & Alert

```bash
ssh azureuser@20.212.106.11 'sudo bash' < scripts/06-analyze-alerts.sh
```

Atau manual di dashboard:
- **Modules → Security events** → filter `rule.groups: web|attack|ddos`
- **Discover** → query: `data.srcip: "<ATTACKER_IP>"`

---

## 📁 Struktur Repo

```
.
├── README.md
├── scripts/
│   ├── 01-azure-deploy.sh        # Provision VM via Azure CLI
│   ├── 02-install-wazuh-manager.sh
│   ├── 03-install-wazuh-agent.sh
│   ├── 04-setup-target-service.sh
│   ├── 05-ddos-simulation.sh
│   └── 06-analyze-alerts.sh
├── wazuh/
│   └── local_rules.xml           # Custom rules DDoS
└── docs/
    └── architecture.md           # Detail desain
```

---

## 📝 Format Laporan

| Bagian | Isi |
|--------|-----|
| **Arsitektur Sistem** | Diagram + tabel komponen |
| **Deployment Azure** | Screenshot portal + output `01-azure-deploy.sh` |
| **Konfigurasi Wazuh** | Screenshot dashboard semua agent `Active` |
| **Simulasi DDoS** | Command + output traffic generator |
| **Analisis Detection** | Screenshot alert + interpretasi rule |
| **Kendala & Solusi** | Misal: kuota CPU, port firewall, dsb. |
| **Kesimpulan** | Efektivitas Wazuh dalam deteksi DDoS |

---

## ⚠️ Catatan Logging Density & Distribution

- Wazuh agent default mengirim log via **TCP/UDP 1514**. Pastikan tidak terblokir NSG.
- Untuk lalu lintas tinggi (saat DDoS), gunakan opsi `<protocol>tcp</protocol>` di `ossec.conf`.
- Aktifkan **archives** (`<logall>yes</logall>`) di manager hanya saat PoC, lalu non-aktifkan untuk hemat disk.
- Distribusi log: setiap agent menulis lokal di `/var/ossec/logs/ossec.log`, manager agregat di `/var/ossec/logs/archives/`.

---

## 🧹 Cleanup (hemat credit)

```bash
./scripts/99-cleanup.sh   # hapus seluruh resource group
```

---

## 📚 Referensi

- Wazuh Docs: https://documentation.wazuh.com/current/installation-guide/
- Azure CLI: https://learn.microsoft.com/cli/azure/
- hping3 manual: `man hping3`
