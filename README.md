# Azure L2/L3 Enterprise Cloud Engineering Portfolio

Hands-on 30-day Azure administration, networking, zero-trust security, backup/recovery, KQL monitoring, and Terraform (AVM) automation labs built on a strict FinOps deploy-and-destroy budget.

## Project Roadmap
| # | Project | Focus Areas | Status |
| :--- | :--- | :--- | :--- |
| 01 | [Governance, FinOps & Guardrails](./01-governance-finops-guardrails/) | Azure Policy, RBAC, Key Vault Expiry Audit, Defensive PowerShell | In Progress |
| 02 | [Zero-Trust Networking, DNS & Firewall](./02-zero-trust-networking-dns-firewall/) | Private Endpoints, Central Private DNS, Two-Tier Firewall, Bastion | Planned |
| 03 | [Containers, ACR & Secretless Auth](./03-containers-acr-secretless-auth/) | ACR, Container Apps, Managed Identity, EasyAuth/JWT | Planned |
| 04 | [Enterprise Backup & Recovery](./04-enterprise-backup-ade-fslogix-hns/) | RSV Disk Swap (ADE), Azure Files ACLs/Restore, HNS-ADF Pipeline | Planned |
| 05 | [Patching, AMA & KQL Alerting](./05-patching-ama-kql-monitoring/) | Azure Update Manager, AMA/DCR, Hung Services, Cross-LAW KQL | Planned |
| 06 | [L3 Terraform AVM & OIDC CI/CD](./06-terraform-avm-oidc-cicd/) | Azure Verified Modules, tflint, OIDC Federation, Live Shift Drill | Planned |

## Architecture Overview
```mermaid
flowchart TB
    subgraph GOV["Governance & FinOps"]
        POL[Azure Policy & Budgets]
        KV[Key Vault + RBAC]
        LAW[Central Log Analytics + KQL]
    end
    subgraph HUB["Hub / Connectivity"]
        FW[Azure Firewall + DNS Proxy]
        DNS[Central Private DNS Zones]
        BAS[Azure Bastion]
    end
    subgraph SPOKE["Workload Spoke"]
        PE[Private Endpoints Subnet]
        ACA[Container Apps + ACR]
        VM[Windows/Linux VMs + RSV Backup]
    end
    HUB <--> SPOKE
    SPOKE --> LAW
    GOV -.-> HUB
    GOV -.-> SPOKE
```

## Incident & Break-Fix Tracker
All simulated outages, real deployment errors, diagnostic commands, and root-cause analyses are documented in [INCIDENT-LOG.md](./incident-logs/INCIDENT-LOG.md).
