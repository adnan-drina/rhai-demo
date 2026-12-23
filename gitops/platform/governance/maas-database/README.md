# MaaS database

## Product alignment

**OpenShift AI 3.6** · Documentation reviewed 2026-12-23 · [Release and evidence status](../../../../platform/README.md#review-status)

Keep persistent data independent of gateway policies. MaaS owns the application connection binding. [platform-maas-database ownership](../../../../platform/ARCHITECTURE.md#mandatory-components) · [ADR 0012](../../../../docs/decisions/0012-modular-component-and-deployment-contract.md)

| Setting | Red Hat section | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| PostgreSQL | [Infrastructure requirements](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-assembly_prerequisites_mass) | This release calls for separately provisioned PostgreSQL 14 or newer for API keys. Provider and supported update path remain open. | Verify service connectivity and database version. Exercise backup and recovery before migration. | Pending |
| Namespace | [Database Secret](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-assembly_prerequisites_mass) | From 3.5 onward resolve the infrastructure namespace from the tenant status before binding `maas-db-config`. Check for a legacy location on upgrade. | Verify namespace, reference and connectivity without printing credentials. | Pending |
