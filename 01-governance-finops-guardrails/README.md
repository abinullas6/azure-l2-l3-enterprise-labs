# Project 01: Governance, FinOps Guardrails & RBAC Key Vault

## Architecture Flow
    flowchart LR
        A[Azure subscription 1] --> B[MyBUDGET /mo]
        A --> C[rg-np-eus-lab-core]
        C --> D[Deny Public IP on NIC]
        C --> E[kv-np-eus-lab]
        E --> F[Key Vault Secrets Officer]

## What Was Built & Verified
- FinOps Budget: MyBUDGET set to .00/month USD with actual-cost alerts.
- Resource Group: rg-np-eus-lab-core in eastus (Environment=np, Owner=abin, CostCenter=lab).
- Policy: Network interfaces should not have public IPs (Deny) on rg-np-eus-lab-core.
- Key Vault: kv-np-eus-lab with RBAC enabled, INC-001 resolved, and test-expiring-secret verified.
