# Azure L2/L3 Production Lab — Linux VM Access Failure & Out-of-Band Triage

**Date:** December 30, 2026\
**Roadmap Phase:** Phase 1 — Governance, Core VMs & Storage (Incident #2)\
**Target Certification Alignment:** Microsoft AZ-104 (Azure Administrator Associate)\
**Environment:** `Azure subscription 1` (`East US`) | Ubuntu Server 24.04.5 LTS (`Standard_F1als_v7`)

## 1. Project Overview and Objectives

Unreachable Virtual Machines ("I can't SSH/RDP into the server") are among the most frequent L2/L3 cloud operations tickets. In production, engineers cannot blindly reboot or redeploy a server—they must systematically isolate whether the fault lies in the Azure control plane, OS boot sequence, Azure network layer (NSG), guest OS firewall (`ufw`), or guest OS service (`ssh.socket` / `ssh.service`).

**Lab Objectives:**

1. Deploy a low-cost Ubuntu 24.04 LTS VM in `East US` with Boot Diagnostics (managed storage) and password authentication enabled so Azure Serial Console works out-of-band.
2. Inject two blind access failures across separate rounds using an auto-alternating script via Azure **Run Command**:
   * **Round 1:** Guest OS firewall (`ufw`) blocking inbound TCP `22`.
   * **Round 2:** Stopped SSH socket-activation listener (`ssh.socket`) and daemon (`ssh.service`).
3. Execute a structured 9-step triage workflow from top (Azure platform) to bottom (in-guest services and firewall), capturing verbatim errors and distinguishing **`Connection timed out`** from **`Connection refused`**.
4. Restore access using least-privilege fixes, document both incidents for `incident-logs/INCIDENT-LOG.md`, and tear down all chargeable resources cleanly.

## 2. Architecture and Resource Details

### Traffic & Diagnostic Flow

`SSH Client (Azure Cloud Shell)` → `Standard Public IPv4 (<VM_PUBLIC_IP>)` → `Azure NSG (Allow TCP 22 from <CLOUD_SHELL_IP>/32)` → `NIC (172.16.0.4)` → `Ubuntu OS Firewall (ufw)` → `SSH Listener (ssh.socket / ssh.service)`

*Out-of-Band Recovery Path (bypasses NIC, NSG, Public IP, and TCP/IP stack):*\
`Azure Portal` → `Azure Serial Console (ttyS0 via Hyper-V)` → `Ubuntu Local Login (azureuser)`

### Deployed Resources

| Resource Name | Resource Type | Region | Configuration | Billing Status |
| :--- | :--- | :--- | :--- | :--- |
| `rg-vm-acess-lab` | Resource Group | East US | Dedicated lab container for single-step teardown | Free |
| `vnet-eastus-1` / `snet-eastus-1` | Virtual Network & Subnet | East US | Private VNet/subnet (`172.16.0.0/24`) | Free |
| `vm-linux-access-lab-nsg` | Network Security Group | East US | Inbound Priority `300`: Allow TCP `22` from `<CLOUD_SHELL_IP>/32` | Free |
| `vm-linux-access-lab50` | Network Interface (NIC) | East US | Private IP `172.16.0.4`, Accelerated Networking On, Delete with VM | Free |
| `vm-linux-access-lab-ip` | Standard Public IPv4 | East US | Static public IP (`<VM_PUBLIC_IP>`), Delete with VM | Chargeable (\$0.005/hr) |
| `vm-linux-access-lab` | Virtual Machine | East US | `Standard_F1als_v7` (1 vCPU, 2 GiB RAM), On-Demand, Trusted Launch, Ubuntu 24.04.5 LTS | Chargeable (\$0.0605/hr) |
| `vm-linux-access-lab_OsDisk_1_*` | Managed Disk (OS) | East US | 30 GiB `StandardSSD_LRS`, NVMe controller, Delete with VM | Chargeable (\~\$0.003/hr) |
| Boot Diagnostics (Managed) | Diagnostics Storage | East US | Azure-managed storage for screenshots & serial log | Negligible (< \$0.01) |
| Azure Cloud Shell (Ephemeral) | Browser Bash Shell | N/A | Ephemeral session ("No storage account required") | Free (\$0.00) |

## 3. Technologies and Tools Used

* **Azure Portal:** GUI-first VM deployment, quota inspection, NSG rule management, Boot Diagnostics (Screenshot & Serial Log), Run Command (`RunShellScript`), and Azure Serial Console.
* **Azure Cloud Shell (Ephemeral Bash):** Browser-based HTTPS terminal used as the SSH client (bypassing local corporate firewall restrictions on outbound TCP 22) and for Azure CLI teardown.
* **OpenSSH (`ssh -v`):** Client-side verbose TCP connection diagnostics (`Connection timed out` vs. `Connection refused`).
* **Linux System Administration Tools:** `systemctl` (systemd unit control for `ssh.socket` and `ssh.service`), `ss` (socket statistics to verify listening ports), and `ufw` (Uncomplicated Firewall).
* **PowerShell & Git CLI:** Local repository management and GitHub commit/push workflow.

## 4. Complete Implementation Steps

### Step 1: GUI-First Deployment (Azure Portal)

1. Navigated to **Virtual machines → Create → Azure virtual machine** under `Azure subscription 1`.
2. Created Resource Group `rg-vm-acess-lab` in `East US`, named VM `vm-linux-access-lab`, and selected **Ubuntu Server 24.04 LTS - x64 Gen2** with **Trusted launch virtual machines**.
3. Encountered regional family vCPU quota restrictions (`Insufficient quota - family limit`) on older B-series SKUs (`B1s`, `B1ms`, `B2ats_v2`) in `East US`; cleared filters, sorted deployable 1–2 vCPU SKUs by cost, and selected **`Standard_F1als_v7`** (1 vCPU, 2 GiB RAM, On-Demand, Azure Spot unchecked).
4. Set **Authentication type = Password** (`azureuser`) so local authentication works over Serial Console.
5. On **Disks**, changed OS disk from default Premium SSD to **`StandardSSD_LRS`** and verified **Delete with VM** was checked.
6. On **Networking**, verified **Delete public IP and NIC when VM is deleted** was checked.
7. On **Management**, enabled **Auto-shutdown** as a FinOps safety net.
8. On **Monitoring**, verified **Boot diagnostics = Enable with managed storage account**.
9. Reviewed summary and deployed until `Status: Running` and `Agent status: Ready`.

### Step 2: Baseline Verification & Real-World Network Discovery

1. Locked NSG inbound TCP `22` rule (`Priority 300`) from `Any` to local workstation IP (`<CORPORATE_EGRESS_IP>`).
2. Tested SSH from local Windows PowerShell; hit `Connection timed out`. Verified via `curl.exe -4 ifconfig.me` that the NSG IP matched, then used **Azure Serial Console** to confirm `ssh.socket` was `active` and `ufw` was `Status: inactive`—proving the local corporate network/VPN was blocking outbound TCP `22`.
3. Launched an **ephemeral Azure Cloud Shell (Bash)** session (\$0.00), retrieved its outbound IP (`<CLOUD_SHELL_IP>`) via `curl -4 ifconfig.me`, updated the NSG `SSH` rule to `<CLOUD_SHELL_IP>/32`, and confirmed clean baseline SSH login.
4. Verified **Azure Serial Console** password login (`azureuser`) before injecting any fault.

### Step 3: Round 1 — Blind Fault Injection & 9-Step Triage

1. Exited baseline SSH session in Cloud Shell.
2. Ran the alternating blind-fault script via **VM → Operations → Run command → RunShellScript**.
3. Executed the 9-step triage: reproduced `Connection timed out` → verified VM `Running` / Agent `Ready` → verified Boot Diagnostics Serial Log reached `login:` → verified NSG allowed `<CLOUD_SHELL_IP>/32` → logged into Serial Console → verified `ssh.socket`, `ssh.service`, and `ss -tulpn | grep :22` were healthy → identified `ufw` `22/tcp DENY IN Anywhere` → fixed with `sudo ufw allow 22/tcp` → confirmed SSH recovery from Cloud Shell.

### Step 4: Round 2 — Second Blind Fault & Side-by-Side Comparison

1. Exited SSH session in Cloud Shell and re-ran the exact same script via **Run command** (auto-flipped via `/root/.lab_round` to the opposite fault).
2. Executed the 9-step triage: reproduced immediate `Connection refused` → verified VM `Running` and NSG intact → logged into Serial Console → confirmed `ufw` allowed `22/tcp` → identified `ssh.socket` and `ssh.service` both `inactive (dead)` and `ss -tulpn | grep :22` empty → fixed with `sudo systemctl start ssh.socket ssh.service` → verified `sshd` listening on `0.0.0.0:22` and `[::]:22` → confirmed SSH recovery from Cloud Shell.

## 5. Commands and Scripts Reference

### Auto-Alternating Blind Fault-Injector Script (Run Command → RunShellScript)

```bash
#!/bin/bash
f=/root/.lab_round
if [ -f $f ]; then n=$((1 - $(cat $f))); else n=$(shuf -i 0-1 -n 1); fi
echo $n > $f
if [ $n -eq 0 ]; then
  systemctl stop ssh.socket ssh.service
else
  ufw deny 22/tcp >/dev/null
  ufw --force enable >/dev/null
fi
echo "Fault injected."
```

### Core Diagnostic & Remediation Commands

| Purpose | Command | Windows Server Equivalent |
| :--- | :--- | :--- |
| Find outbound public IPv4 (Windows) | `curl.exe -4 ifconfig.me` | Browser / IP lookup |
| Find outbound public IPv4 (Cloud Shell) | `curl -4 ifconfig.me` | Browser / IP lookup |
| Verbose SSH connectivity test | `ssh -v azureuser@<VM_PUBLIC_IP>` | `Test-NetConnection -Port 3389` |
| Check SSH socket & daemon status | `systemctl status ssh.socket ssh.service --no-pager` | `Get-Service TermService` |
| Check listening process on TCP 22 | `sudo ss -tulpn \| grep :22` | `netstat -ano \| findstr :3389` |
| Check Ubuntu OS firewall rules | `sudo ufw status verbose` | `Get-NetFirewallRule` |
| Fix OS firewall block (least privilege) | `sudo ufw allow 22/tcp` | Enable inbound Windows Firewall rule |
| Fix stopped SSH service (Ubuntu 24.04) | `sudo systemctl start ssh.socket ssh.service` | `Start-Service TermService` |
| Verify active Azure subscription | `az account show --output table` | N/A |
| Delete entire lab resource group | `az group delete --name rg-vm-acess-lab --yes --no-wait` | Remove-AzResourceGroup |

## 6. Configuration Details

* **OS & Kernel:** Ubuntu 24.04.5 LTS (`Linux 7.0.0-1027-azure x86_64`), Hyper-V Gen2 UEFI with Trusted Launch (Secure Boot + vTPM enabled).
* **Socket Activation Note (Ubuntu 24.04):** `ssh.socket` is `enabled` and listens on `0.0.0.0:22` and `[::]:22`, dynamically starting `ssh.service` on incoming connection. Stopping only `ssh.service` is insufficient because `ssh.socket` immediately restarts it on the next connection.
* **NSG Configuration (`vm-linux-access-lab-nsg`):** Priority `300`, Direction `Inbound`, Action `Allow`, Protocol `TCP`, Destination Port `22`, Source `<CLOUD_SHELL_IP>/32`.

## 7. Troubleshooting Scenarios & Incident Log Entries (`incident-logs/INCIDENT-LOG.md`)

### Bonus Real-World Incident: Corporate Network Blocking Outbound TCP 22

* **Symptom:** `ssh azureuser@<VM_PUBLIC_IP>` from local Windows workstation returned `Connection timed out` despite NSG allowing `<CORPORATE_EGRESS_IP>`.
* **Checks:** Verified PowerShell egress IP matched NSG (`curl.exe -4 ifconfig.me`). Verified via Azure Serial Console that `ssh.socket` was `active` and `ufw` was `Status: inactive`.
* **Root Cause:** Local corporate network/VPN firewall silently dropped outbound TCP `22` traffic before it reached Azure.
* **Resolution:** Switched SSH client to ephemeral Azure Cloud Shell (browser HTTPS/443) and restricted NSG port `22` to `<CLOUD_SHELL_IP>/32`.

### INC-002A: Unreachable Linux VM over SSH — Guest OS Firewall Block (Round 1)

* **Symptom:** `ssh -v azureuser@<VM_PUBLIC_IP>` from Cloud Shell hung and failed with verbatim error: `ssh: connect to host <VM_PUBLIC_IP> port 22: Connection timed out`
* **Checks:**
  1. **VM Power State:** `Running`; Azure VM Agent `Ready` (`2.16.0.2`).
  2. **Boot Diagnostics:** Serial log confirmed clean boot to `vm-linux-access-lab login:`, `eth0` obtained `172.16.0.4`, `ssh.socket` started at boot, and `walinuxagent` finished provisioning.
  3. **NSG Rules:** `vm-linux-access-lab-nsg` Priority `300` allowed inbound TCP `22` from `<CLOUD_SHELL_IP>/32` with no conflicting `Deny` rule.
  4. **In-Guest Service & OS Firewall (Serial Console):** `ssh.socket` and `ssh.service` were both `active (running)`; `sudo ss -tulpn | grep :22` showed `sshd` (PID `1466`) listening on `0.0.0.0:22` and `[::]:22`; `sudo ufw status verbose` showed `Status: active` with `22/tcp DENY IN Anywhere` and `22/tcp (v6) DENY IN Anywhere (v6)`.
* **Root Cause:** Guest OS firewall (`ufw`) was enabled with an explicit `DENY IN` rule on `22/tcp`, silently dropping incoming SSH packets after they passed the Azure NSG.
* **Fix & Prevention:** Ran `sudo ufw allow 22/tcp` (least-privilege fix; kept host firewall active rather than disabling `ufw`), verified `22/tcp` updated to `ALLOW IN`, and confirmed SSH login succeeded. **Prevention:** Enforce change control and peer review on host firewall changes, always allow management ports before enabling `ufw`, maintain Boot Diagnostics + out-of-band Serial Console / Bastion access, and use configuration management (Ansible/Cloud-Init) to prevent firewall drift.

### INC-002B: Unreachable Linux VM over SSH — Stopped SSH Socket & Service (Round 2)

* **Symptom:** `ssh -v azureuser@<VM_PUBLIC_IP>` from Cloud Shell failed immediately with verbatim error: `ssh: connect to host <VM_PUBLIC_IP> port 22: Connection refused`
* **Checks:**
  1. **VM Power State:** `Running`; Azure VM Agent `Ready`.
  2. **Boot Diagnostics:** OS booted cleanly and healthy.
  3. **NSG Rules:** `vm-linux-access-lab-nsg` Priority `300` still allowed inbound TCP `22` from `<CLOUD_SHELL_IP>/32`.
  4. **In-Guest Service & OS Firewall (Serial Console):** `sudo ufw status verbose` showed `22/tcp ALLOW IN Anywhere`; `systemctl status ssh.socket ssh.service --no-pager` showed both `ssh.socket` and `ssh.service` as `Active: inactive (dead)` (`Received signal 15; terminating`); `sudo ss -tulpn | grep :22` returned empty output.
* **Root Cause:** Both Ubuntu 24.04's SSH socket unit (`ssh.socket`) and daemon (`ssh.service`) were stopped, leaving no process listening on TCP port `22`, so the Linux kernel immediately rejected incoming connections with TCP `RST`.
* **Fix & Prevention:** Ran `sudo systemctl start ssh.socket ssh.service`, verified `sudo ss -tulpn | grep :22` showed `sshd` (PID `2039`) listening on `0.0.0.0:22` and `[::]:22`, and confirmed SSH login succeeded from Cloud Shell. **Prevention:** Ensure `ssh.socket` remains `enabled` on boot, configure Azure Monitor / AMA alerts for critical daemon stops, restrict `sudo` access on production VMs, and test `sshd -t` before reloading SSH configurations.

### Side-by-Side Error Signature Comparison

| Attribute | Round 1 (`ufw` OS Firewall Block) | Round 2 (Stopped `ssh.socket` / `ssh.service`) |
| :--- | :--- | :--- |
| **SSH Client Error** | `Connection timed out` (hangs before failing) | `Connection refused` (fails immediately) |
| **Network Packet Behavior** | Silently dropped (`DROP`) by `ufw` | Kernel replies immediately with TCP `RST` |
| **Looks Similar To** | Azure NSG `Deny` or corporate firewall block | Service crash or wrong port |
| **`ss -tulpn \| grep :22`** | `sshd` listening on `0.0.0.0:22` | Empty (nothing listening) |
| **`ufw status verbose`** | `22/tcp DENY IN` | `22/tcp ALLOW IN` |
| **Least-Privilege Fix** | `sudo ufw allow 22/tcp` | `sudo systemctl start ssh.socket ssh.service` |

## 8. Security and Cost Considerations

### Cost Management & Actual Spend (East US)

* **VM Compute (`Standard_F1als_v7`, On-Demand):** \$0.0605/hr (\~1.5 hours ≈ \$0.09).
* **OS Managed Disk (`StandardSSD_LRS`, 30 GiB):** \~\$0.003/hr (\~1.5 hours < \$0.01). Switched away from Azure's default Premium SSD (\$4.81/mo) to cut disk cost roughly in half.
* **Standard Public IPv4:** \$0.005/hr (\~1.5 hours ≈ \$0.01).
* **Cloud Shell (Ephemeral) + VNet + NSG + NIC + Serial Console + Run Command:** \$0.00 (Free).
* **Total Lab Cost:** **\~\$0.11 USD** (well under the \$20.00/month FinOps cap).
* **FinOps Safeguards Applied:** Avoided Azure Spot to prevent random 30-second evictions during active troubleshooting, enabled Auto-shutdown, enabled "Delete with VM" on disk/NIC/Public IP, and deleted the entire `rg-vm-acess-lab` resource group immediately after Round 2 (deallocating alone does not stop Managed Disk or Public IP charges).

### Lab vs. Production Security Differences

* **Public IP & Port 22:** Used in this short lab (restricted to a single `/32` IP) to test SSH without paying for Azure Bastion. In **production**, VMs use private IPs only, accessed through **Azure Bastion**, VPN, or **Microsoft Defender for Cloud Just-In-Time (JIT) VM Access**.
* **Password Authentication:** Enabled in this lab so local password login works in Serial Console. In **production**, network SSH uses **SSH key pairs** or **Microsoft Entra ID SSH login** with `PasswordAuthentication no` in `sshd_config`.

## 9. Validation and Testing Results

* **Baseline Verification:** Passed — `ssh azureuser@<VM_PUBLIC_IP>` from Cloud Shell connected cleanly; Serial Console local password login verified before fault injection.
* **Round 1 Validation:** Passed — `sudo ufw allow 22/tcp` updated rules to `ALLOW IN` (IPv4 and IPv6), and SSH login from Cloud Shell succeeded.
* **Round 2 Validation:** Passed — `sudo systemctl start ssh.socket ssh.service` restored `sshd` listener (`PID 2039`) on `0.0.0.0:22` and `[::]:22`, and SSH login from Cloud Shell succeeded.

## 10. Cleanup Instructions

Run from Azure Cloud Shell immediately after validating Round 2:

```bash
# 1. Always verify active subscription before destructive actions
az account show --output table

# 2. Delete the entire lab resource group (VM, OS disk, NIC, NSG, VNet, Public IP)
az group delete --name rg-vm-acess-lab --yes --no-wait
```

**Post-Deletion Verification:**

1. Wait 2–3 minutes, refresh **Resource groups** in the Azure Portal, and confirm `rg-vm-acess-lab` is gone.
2. Check **Disks** and **Public IP addresses** across `Azure subscription 1` to confirm zero orphaned chargeable resources remain.

## 11. GitHub Push Instructions (PowerShell / Git CLI)

Save this file in your local portfolio repository (for example, `C:\Users\AbinMU\OneDrive - Soteria, LLC\Azure\labs\inc-002-vm-access-failure.md`) and append the two `INC-002A` / `INC-002B` entries to `incident-logs/INCIDENT-LOG.md`. Before committing, double-check that no passwords, real Public IPs, or Subscription IDs appear in your diff.

```powershell
# 1. Navigate to your local Azure portfolio Git repository
cd "C:\Users\AbinMU\OneDrive - Soteria, LLC\Azure"

# 2. Check repository status and review changes (verify zero secrets/IPs)
git status
git diff

# 3. Stage the new lab report and updated incident log
git add labs/inc-002-vm-access-failure.md incident-logs/INCIDENT-LOG.md

# 4. Commit with a clear operational message
git commit -m "Add INC-002 Linux VM access failure lab (ufw block vs stopped ssh.socket/ssh.service)"

# 5. Push to GitHub
git push origin main
```

## 12. Key Technical Concepts Learned

1. **Bottom-Up Serial Log Reading:** Check the bottom of Boot Diagnostics Serial Log first (`login:` prompt, `eth0` IP, `ssh.socket`, `walinuxagent`, `multi-user.target`) and ignore harmless early Trusted Launch GRUB notices.
2. **Ubuntu 24.04 Socket Activation:** `ssh.socket` listens on port 22 and wakes `ssh.service` on demand; troubleshooting or stopping SSH requires managing both units.
3. **Network Error Signatures:** `Connection timed out` = silent packet drop (corporate firewall, Azure NSG, or guest OS `ufw`); `Connection refused` = packet reached the OS, but no process is listening on TCP `22`.
4. **Regional vCPU Quotas & SKU Lifecycle:** Newer subscriptions often have zero quota for older/retiring B-series SKUs in `East US`; filtering deployable SKUs by vCPU and cost (`Standard_F1als_v7`) unblocks deployment cleanly.
5. **Deallocate vs. Delete FinOps Rule:** Deallocating a VM stops compute billing only; Managed Disks and Standard Public IPs continue billing until deleted.

## 13. Real-World Applications & AZ-104 Alignment

* **AZ-104 Exam Domains Covered:** Deploy and manage Azure compute resources (VM sizes, quotas, Trusted Launch, Boot Diagnostics, Serial Console, Run Command) and configure/manage virtual networking (NSG priority evaluation, inbound filtering, Public vs. Private IP traffic paths).
* **Production L2/L3 Operations:** Directly mirrors real-world escalation workflows for unreachable Linux/Windows workloads—isolating client-side corporate firewall blocks, Azure NSG misconfigurations, host firewall locks, and crashed system daemons without destructive reboots or rebuilds.