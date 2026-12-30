## INC-001 - Unauthorized Key Vault Secret Access on RBAC Vault
- Scope: kv-np-eus-lab (rg-np-eus-lab-core, Azure subscription 1)
- Symptom: Subscription Owner saw an unauthorized/RBAC warning on Key Vault objects.
- Root Cause: Control-plane Owner role does not grant data-plane secret access.
- Resolution: Assigned Key Vault Secrets Officer to abin.mu@soteria365.com and verified test-expiring-secret.
- Prevention: Assign data-plane roles during vault setup and verify az account show before CLI checks.
