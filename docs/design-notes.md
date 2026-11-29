## Requirements
| # | Requirement | AWS feature that delivers it |
|---|---|---|
| R1 | Environments are isolated: a problem in dev can't reach prod | Separate **accounts**, grouped in an **AWS Organization** |
| R2 | Some things are forbidden everywhere, whatever an account's admins do | **Service control policies (SCPs)** |
| R3 | People sign in once, get short-lived access, no shared passwords or keys | **IAM Identity Center** (SSO) |
| R4 | Every API call in every account is logged where the audited can't delete it | **Organization CloudTrail** into a separate account |
| R5 | Threats and misconfigurations are detected centrally | **GuardDuty, Security Hub, Config**, run from a security account |
| R6 | Every account starts with safe defaults | An **account baseline**, applied to all accounts |
| R7 | Spend per account is visible and alerts before it's a problem | **Budgets** and **cost anomaly detection** |
| R8 | Changes go through review and automated checks, with no stored keys | **Terraform + GitHub Actions with OIDC + policy checks** |


## The Account Map

```
Management (your existing account)  ← runs the org; SCPs never apply here
├── OU Security   → lz-security   (logs + security tools)            R4, R5
├── OU Workloads
│   ├── OU Prod   → lz-prod                                          R1
│   └── OU NonProd→ lz-nonprod                                       R1
└── OU Sandbox    → lz-sandbox    (experiments, cost-capped)         R1, R7
```

### The Stacks
```
bootstrap ──► (state bucket exists)
   │
   ▼
organization ──► (accounts exist, with IDs)
   │                 │
   ▼                 ▼
security          identity   (needs Identity Center switched on by hand)
(needs account IDs to log in to each account)
```