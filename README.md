<div align="center">

# Azure Cloud Lab 02 — Segmented Network & Least-Privilege Access

**Public bastion + private backend + SSH jump (ProxyJump) + NAT Gateway + strict NSGs + FinOps clean-up**

![Microsoft Azure](https://img.shields.io/badge/Microsoft-Azure-0078D4?logo=microsoftazure&logoColor=white)
![Network Security](https://img.shields.io/badge/Focus-Network%20Security-2E7D32)
![NAT Gateway](https://img.shields.io/badge/Azure-NAT%20Gateway-8A2BE2)
![SSH ProxyJump](https://img.shields.io/badge/SSH-ProxyJump-4A90D9)
![Learning Lab](https://img.shields.io/badge/Type-Learning%20Lab-F2A900)
![FinOps cleaned](https://img.shields.io/badge/FinOps-cleaned-brightgreen)

</div>

## Contents

1. [Overview](#1-overview)
2. [What I built](#2-what-i-built)
3. [Architecture](#3-architecture)
4. [Lab at a glance](#4-lab-at-a-glance)
5. [Prerequisites](#5-prerequisites)
6. [Step-by-step](#6-step-by-step)
7. [Validation (proof it works)](#7-validation-proof-it-works)
8. [Security notes](#8-security-notes)
9. [FinOps clean-up](#9-finops-clean-up)
10. [Lab 01 vs Lab 02](#10-lab-01-vs-lab-02)
11. [What I learned](#11-what-i-learned)
12. [Next steps](#12-next-steps)
13. [About the author](#13-about-the-author)

Also useful: [Commands cheatsheet](docs/commands-cheatsheet.md) · [Lessons learned](docs/lessons-learned.md) · [Glossary](docs/glossary.md) · [SSH config example](examples/ssh-config.example)

## 1. Overview

In Lab 01 I put one server on the internet. In Lab 02 I practice something closer to a real network design: a small public "entrance" (bastion) and a fully hidden private server (backend), with a safe way out to the internet.

This is a small learning lab. It is **not** a real company network. I built it to practice network segmentation, least-privilege access, and clean-up on a student budget.

> [!NOTE]
> **Building analogy**
> The **bastion** is the reception desk — the only door open to the street. The **backend** is a secure room behind it with no door to the street. To reach it, you must pass through reception. The **NAT Gateway** is a one-way window: people inside can look out (updates, packages), but nobody outside can look in.

## 2. What I built

1. **Network segmentation** — a VNet `vnet-lab02-core` (`10.0.0.0/16`) with two subnets:
   - Public subnet `snet-public-bastion` (`10.0.1.0/24`): a buffer zone, exposed only for administration.
   - Private subnet `snet-private-backend` (`10.0.2.0/24`): a zone fully isolated from the internet for internal servers.
2. **Total backend isolation + SSH jump:**
   - `vm-bastion` (`10.0.1.4`): the only machine with a public IP — the single entry point.
   - `vm-backend` (`10.0.2.4`): **no public IP**, reachable only by SSH jump (`ProxyJump`) from the bastion.
3. **Secure outbound access with Azure NAT Gateway:** `nat-lab02-private`, attached **only** to `snet-private-backend`, with its own public IP `pip-nat-lab02`. The backend can go out to the internet (updates, packages) but can never be reached from outside.
4. **Strict NSGs at subnet level:**
   - `nsg-public-bastion`: allows SSH (22/TCP) **only from my own public IP**.
   - `nsg-private-backend`: allows SSH (22/TCP) **only from the bastion subnet** `10.0.1.0/24`.
5. **FinOps:** I deleted the whole resource group `rg-lab02-netsec` at the end so nothing keeps costing money.

## 3. Architecture

![Azure architecture view of the lab: bastion VM in the public subnet, backend VM in the private subnet, and a NAT Gateway for outbound traffic](images/00-architecture-diagram.png)

*My architecture in the Azure portal — one public door, one hidden server, one outbound path.*

```mermaid
flowchart LR
    PC["My PC"] -->|SSH 22| B["vm-bastion<br/>public subnet<br/>NSG: SSH from my IP"]
    B -->|ProxyJump, SSH 22| K["vm-backend<br/>private subnet<br/>NSG: SSH from 10.0.1.0/24"]
    K -->|outbound only| N["NAT Gateway<br/>nat-lab02-private"]
    N --> I["Internet"]
```

My PC can reach `vm-bastion` because the bastion NSG allows my IP only. The bastion can reach `vm-backend` because the backend NSG allows the bastion subnet only. `vm-backend` goes out to the internet through the NAT Gateway, and nothing on the internet can start a connection to it.

## 4. Lab at a glance

| Item | Value |
|---|---|
| Cloud | Microsoft Azure (Azure for Students) |
| Region | Belgium Central |
| Resource group | `rg-lab02-netsec` |
| Virtual network | `vnet-lab02-core` — `10.0.0.0/16` |
| Public subnet | `snet-public-bastion` — `10.0.1.0/24` |
| Private subnet | `snet-private-backend` — `10.0.2.0/24` |
| Bastion VM | `vm-bastion` — `10.0.1.4` + public IP |
| Backend VM | `vm-backend` — `10.0.2.4`, no public IP |
| VM size | Standard B2ats v2 (both) |
| Admin user | `azureuser` (SSH key) |
| NAT Gateway | `nat-lab02-private` + `pip-nat-lab02` |
| Firewalls | `nsg-public-bastion`, `nsg-private-backend` |
| Date | 1 December 2026 |

## 5. Prerequisites

- An **Azure subscription** (I used Azure for Students).
- The **Azure CLI** or the **Azure Portal**.
- A terminal with the **`ssh`** command.
- An **SSH key pair** (for example `~/.ssh/id_ed25519` and its `.pub` file).
- **My own public IP** so I can limit SSH to myself. To find it, search the web for "what is my IP". I never write my real IP in this repo.

> [!TIP]
> You can create a key pair with `ssh-keygen -t ed25519 -C "lab02"`. Keep the private key on your computer and never commit it.

## 6. Step-by-step

### Step 1 — Create the VNet and subnets

I created `vnet-lab02-core` with the address space `10.0.0.0/16`. Inside it I added two subnets: `snet-public-bastion` (`10.0.1.0/24`) for the bastion and `snet-private-backend` (`10.0.2.0/24`) for the backend. Keeping the ranges separate makes the security rules easier to read later.

![VNet vnet-lab02-core with the public and private subnets](images/01-vnet-and-subnets.png)

*The VNet and its two subnets.*

> [!NOTE]
> **Fun fact:** each subnet shows **251** available IPs, not 256. Azure keeps 5 addresses in every subnet for itself. 256 − 5 = 251.

### Step 2 — Create the two VMs

I created `vm-bastion` in the public subnet with a public IP, and `vm-backend` in the private subnet with **no** public IP at all. Both use the size Standard B2ats v2 and the admin user `azureuser` with an SSH key.

![Both VMs running, only the bastion has a public IP](images/02-vms-running.png)

*Both VMs running — only the bastion has a public IP.*

> [!TIP]
> No public IP means no direct door from the internet. That is the main idea of this lab.

### Step 3 — Create the NSG rules

I added one inbound rule to each NSG: SSH (22/TCP) from `<MY_PUBLIC_IP>` for the bastion, and SSH (22/TCP) from `10.0.1.0/24` for the backend. Azure blocks other inbound traffic by default, so I add only the one rule each zone needs. This is **least privilege**.

| NSG | Rule name | Priority | Port | Protocol | Source | Destination | Action |
|---|---|---|---|---|---|---|---|
| `nsg-public-bastion` | `Allow-SSH-From-MyIP` | 100 | 22 | TCP | `<MY_PUBLIC_IP>` | `10.0.1.0/24` | Allow |
| `nsg-private-backend` | `Allow-SSH-From-Bastion` | 100 | 22 | TCP | `10.0.1.0/24` | `10.0.2.0/24` | Allow |

![Public bastion NSG inbound rule allowing SSH from my IP](images/03-nsg-public-bastion-rule.png)

*Public NSG — SSH only from my IP.*

![Private backend NSG inbound rule allowing SSH from the bastion subnet](images/04-nsg-private-backend-rule.png)

*Private NSG — SSH only from the bastion subnet.*

| Public rule details | Private rule details |
|---|---|
| ![Detailed view of the public bastion NSG rule](images/05-nsg-public-bastion-rule-details.png) | ![Detailed view of the private backend NSG rule](images/06-nsg-private-backend-rule-details.png) |
| SSH 22/TCP from `<MY_PUBLIC_IP>` | SSH 22/TCP from `10.0.1.0/24` |

### Step 4 — Associate the NSGs with their subnets

Each NSG must be **associated** with its subnet, otherwise it does nothing. I attached `nsg-public-bastion` to `snet-public-bastion` and `nsg-private-backend` to `snet-private-backend`.

![The two NSGs each associated with their subnet](images/07-nsg-subnet-association.png)

*Both NSGs attached to their matching subnet.*

> [!WARNING]
> An NSG that is not associated with a subnet or a network card protects nothing. Check the association after you create it.

### Step 5 — Add the NAT Gateway

I created `nat-lab02-private` with the public IP `pip-nat-lab02`, and attached it **only** to `snet-private-backend`. Now the backend can download updates and packages, but nobody on the internet can start a connection to it.

![Selecting only the private backend subnet for the NAT Gateway](images/08-nat-gateway-subnet-selection.png)

*The NAT Gateway is attached to the private subnet only.*

![NAT Gateway deployed with its own public IP](images/09-nat-gateway-deployment.png)

*The NAT Gateway and its public IP after deployment.*

> [!NOTE]
> A NAT Gateway handles **outbound** traffic only. It does not open any inbound port for the backend.

### Step 6 — Prove it with an SSH jump

I connected to the backend through the bastion with `ProxyJump`, then checked the hostname, the private IP, and the public IP seen on the internet. The expected NAT Gateway IP is printed first so I can compare.

```bash
BASTION_IP=$(az vm show -d -g rg-lab02-netsec -n vm-bastion --query publicIps -o tsv)
NAT_IP=$(az network public-ip show -g rg-lab02-netsec -n pip-nat-lab02 --query ipAddress -o tsv)

echo "Expected NAT Gateway IP: $NAT_IP"
ssh -o StrictHostKeyChecking=no -J azureuser@$BASTION_IP azureuser@10.0.2.4 \
    "hostname && hostname -I && curl -s ifconfig.me; echo ''"
```

![Terminal output of the SSH jump and the NAT Gateway proof](images/10-ssh-jump-and-nat-proof.png)

*The jump lands on the backend, and the internet sees the NAT IP.*

> [!WARNING]
> `StrictHostKeyChecking=no` skips the "do you trust this host?" question. It is OK for a short lab, but in real life I would keep it on to avoid fake servers.

## 7. Validation (proof it works)

| Output | Meaning | Why it proves success |
|---|---|---|
| `vm-backend` | machine name | I really landed on the private server |
| `10.0.2.4` | its private IP | it lives in the private subnet |
| the same IP as `$NAT_IP` (shown as `<NAT_PUBLIC_IP>`) | public IP seen by the internet | the backend goes out through the NAT Gateway, and it is **not** the bastion's IP |

Checklist:

- [x] ✅ **Single entry point** — only `vm-bastion` has a public IP.
- [x] ✅ **Backend hidden** — `vm-backend` has no public IP and no inbound path from the internet.
- [x] ✅ **Safe outbound** — the backend reaches the internet through `nat-lab02-private`.
- [x] ✅ **Least privilege on both NSGs** — SSH from my IP to the bastion, SSH from the bastion subnet to the backend.

**How I reproduced the lab (creation order):**

VNet → subnets → NSGs → associate NSGs to subnets → VMs → NAT Gateway → test with the SSH jump.

**Troubleshooting:**

| Problem | Check |
|---|---|
| SSH to the backend fails | The backend NSG source must be `10.0.1.0/24`, and you must use `-J` (ProxyJump) through the bastion. |
| The backend has no internet | The NAT Gateway must be attached to `snet-private-backend`. |
| An NSG rule seems ignored | The NSG must be associated with the correct subnet. |

## 8. Security notes

**What is good in this lab:**

- Only one machine is reachable from the internet.
- The backend has no public IP, so there is no direct attack path.
- Both NSGs allow only the smallest source needed (least privilege).
- Outbound traffic is controlled and visible through the NAT Gateway.
- Everything was deleted at the end, so nothing keeps costing money.

**Honest limits — this is a small lab:**

- It is a learning setup, not a real company network.
- Port 22 is still open on the bastion, but only to my IP.
- I did not add logging, alerts, or secret management.
- I used `StrictHostKeyChecking=no` for speed in the lab.

**What I would try next to improve it:**

- **Azure Bastion** (managed) so the bastion VM is not needed.
- **NSG flow logs** to see the traffic.
- **Key Vault** for secrets instead of keeping them on the machines.
- **Keeping host key checking on** in any real use.

## 9. FinOps clean-up

The NAT Gateway, public IPs, and VMs are billed while they exist. At the end I deleted the entire resource group, so no separate resource is left behind. This is the simplest and safest clean-up for a lab.

```bash
az group delete --name rg-lab02-netsec --yes --no-wait
```

I also added a small helper, [`scripts/cleanup.sh`](scripts/cleanup.sh), that shows the resource group name and asks you to type `yes` before it runs the same command.

> [!WARNING]
> This deletes **everything** in the resource group: VNet, subnets, NSGs, VMs, NAT Gateway, and public IPs. There is no undo.

## 10. Lab 01 vs Lab 02

| | Lab 01 | Lab 02 |
|---|---|---|
| Goal | One public web server | Segmented network |
| Servers | 1 VM, public IP | 2 VMs, only 1 public IP |
| SSH access | Source "Any" (with SSH key) | Only my IP / bastion subnet |
| Outbound internet | Direct from the VM | Through a NAT Gateway |
| Main idea | Deploy and protect | Isolate and control the paths |

See also: [Azure Cloud Lab 01](https://github.com/marwane5h/Azure-Cloud-Lab-01)

## 11. What I learned

- **Design the network first.** Choosing the VNet and subnet ranges made every later rule easier.
- **No public IP means no direct attack path.** The backend is safer because it is simply not reachable from outside.
- **Use one NSG per subnet with the smallest source.** Least privilege is easier when each zone has its own rule.
- **A NAT Gateway is outbound only.** It lets the backend get updates without opening a door to the internet.
- **Associate NSGs to subnets.** A rule on an unassociated NSG does nothing.
- **Always clean up.** Deleting the resource group keeps a student budget safe.

## 12. Next steps

These are ideas I want to try, not promises:

- **Azure Bastion** — a managed jump service instead of my own bastion VM.
- **NSG flow logs** — see and understand the traffic.
- **Key Vault** — store secrets in one safe place.
- **Terraform or Bicep** — rebuild the lab from code instead of clicking in the portal.

## 13. About the author

> **HAMOUYAT Marwane — Systems & Cloud Administration student (2026–2027), ENSET Mohammedia**
>
> I enjoy studying cloud computing and systems administration, and I have access to an Azure student environment where I practice hands-on.
>
> Networking is a foundation of cloud environments, and this kind of lab is how I practice it. Instead of only reading theory, I am building a series of small practical labs. This is how I test architectures, write down what I learn, and improve step by step. I am still a student, so feedback and corrections are very welcome.

---

<div align="center">

**Azure Cloud Lab 02 — Segmented Network & Least-Privilege Access**

A hands-on learning lab: built, tested, documented, and cleaned up.

![ENSET](https://img.shields.io/badge/ENSET-Mohammedia-0057B8)
![Cloud Student](https://img.shields.io/badge/Cloud%20Student-Learning-F2A900)
![Lab 02](https://img.shields.io/badge/Lab%2002-Made%20with-2E7D32)
![Azure CLI](https://img.shields.io/badge/Tool-Azure%20CLI-0078D4?logo=microsoftazure&logoColor=white)

</div>
