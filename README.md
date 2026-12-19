# Trigger rescue: from bulk failure to bulk-safe

An Opportunity trigger keeps two totals on Account: open pipeline and number of open
opportunities. The original works for one record but fails on a 200-record import.
This project shows the original, the fix, and one test class that runs against both.

| | Before | After |
|---|---|---|
| Queries for 200 records | 2 per record, so it fails at 101 | 2 in total |
| Account updates | 1 per record | 1 in total |
| Delete, undelete, move to another account | Totals go stale | Totals stay correct |
| Unrelated edits | Recalculates anyway | Does nothing |

## Results

Both versions were run in a Developer Edition org with `scripts/bulk-demo.apex` and the same test class.

| | Before | After |
|---|---|---|
| 200-record insert | `Too many SOQL queries: 101` | Completed with 2 queries |
| Tests passed | 4 of 9 | 9 of 9 |
| Coverage of trigger and handler | Not measured | 100% |

This is a demo project. It contains no client or employer code or data.

## Run it

Use a personal Developer Edition org, never an employer's or a client's. You need the
Salesforce CLI (`sf`). Run everything from this folder.

Sign in, then deploy the fields, tests and permission set:

```bash
sf org login web --alias trigger-demo
```

```bash
sf project deploy start --source-dir shared --target-org trigger-demo
```

```bash
sf org assign permset --name Trigger_Rescue_Demo --target-org trigger-demo
```

### 1. Show the failure

```bash
sf project deploy start --source-dir before --target-org trigger-demo
```

```bash
sf apex run --file scripts/bulk-demo.apex --target-org trigger-demo
```

```bash
sf apex run test --class-names OpportunityPipelineTriggerTest --result-format human --wait 10 --target-org trigger-demo
```

Expected: the script stops with `Too many SOQL queries: 101`. The two bulk tests, the
move test, the delete test and the unrelated-change test fail.

### 2. Deploy the fix

This replaces the trigger, because both versions have the same name.

```bash
sf project deploy start --source-dir after --target-org trigger-demo
```

```bash
sf apex run --file scripts/bulk-demo.apex --target-org trigger-demo
```

```bash
sf apex run test --class-names OpportunityPipelineTriggerTest --code-coverage --result-format human --wait 10 --target-org trigger-demo
```

Expected: the script prints an open pipeline of 20000 and a count of 200, and all 9 tests pass.

## Known limits

- Accounts that existed before the trigger need a one-time recalculation.
- Salesforce does not fire Opportunity triggers when accounts are merged, so a merged
  account's totals refresh the next time one of its opportunities changes.
- Totals assume a single-currency org.
