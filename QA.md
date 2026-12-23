# Recording plan · Terraform on AWS

Shared course standard v1.3. Each lecture's README row supplies the action and learner task. Use this shot list with those rows. Record real baseline and final views for every practical sequence. Keep one terminal in the active Terraform root, one in the repository root and the AWS console in us-east-1. Confirm credentials privately in both shells. Mask identifiers, session details, IP addresses, bucket names and state contents. Do not record sign-in secrets.

## Repeat this sequence for each command demonstration

1. **Before** — Announce the question. Show the scoped live view, active directory and relevant CLI check. Read the baseline aloud, including zero results. Retain filters and the same camera framing.
2. **Predict** — Invite the learner to name the expected change. Show the code diff and the Terraform plan. Read additions, changes, replacements and deletions aloud. For read-only commands explain why the state should stay unchanged.
3. **Execute** — Show the command and real completion. Pause long enough to read errors. If waiting for AWS, label any cut and show elapsed time.
4. **After** — Refresh the same view, rerun the same check and compare the precise before and after values. Show the user-facing behavior. Repeat the plan when a clean result is expected. For failed changes, prove what stayed unchanged and demonstrate the fix.
5. **Review** — Verify playback shows both checks, the relevant output and synchronized captions. Repeat the take if the baseline or result is unreadable. Keep the following table as expected outcomes only, never substitute it for observed AWS output.

| Lectures | Before shot | Execution | Matching after shot |
|---|---|---|---|
| 02–05 | Versions, profile status, budgets and filtered AWS inventory | Setup and preflight | Repeat versions, budget list, matched identity and unchanged resource counts |
| 06–08 | Folder, provider list and VPC search | Init, validate and plan | Installed provider and no new VPC |
| 09 | No tagged network in this clean account | Apply reviewed network plan | One VPC, two subnets, one gateway, no instances and clean plan |
| 10–13 | Valid /32, zone map and current AWS routes | Reject unsafe input and inspect expressions | Same rules and routes, no mutation |
| 14–17 | No server, disabled URL | Enable compute and apply | One running server, disk, reachable page and release text |
| 18–20 | Local resource addresses, S3 search | Create backend resources | Exact bucket, versioning, encryption and public blocking. Application IDs unchanged |
| 21–22 | Local IDs and empty state prefix | Migrate, observe lock, decline test change | Same IDs, state object, transient lock gone and clean plan |
| 23–24 | Original Name and ID | Edit one tag, refresh, repair | Show drift before repair, then same ID and restored Name |
| 25–26 | Rule address or unmanaged VPC | Move or import | Same AWS ID with new binding. Repeat VPC search after import lab cleanup |
| 27–30 | Module values, AWS counts and green tests | Add output and break assertion | Two subnets, failure then green tests, unchanged inventory |
| 31–33 | Git diff and job status | Run validation and review | Show job conclusion and unchanged cloud inventory |
| 34–36 | Browser heading, server and network IDs | Replace and roll back | Re-read URL each time. Show release 1 → 2 → 1, replaced server and stable network |
| 37 | Live inventory, volumes and state history | Teardown in dependency order | Empty course inventory, disk gone, S3 search empty and unrelated items untouched |
| 38 | Completed review worksheet | Recap project | Display verified results and next challenge |

### Example narration for L16

Before applying, let’s check the EC2 console. With our course tag selected, how many servers can you see? Now look at the plan. Which resource will Terraform add? After the apply, refresh the same filtered list. Compare the count with our starting point. A running instance is one check. Next, let's see whether the browser can reach the application.

Use progressive reveals for the network path and state migration. Keep titles and earlier elements stationary. Use Readov teal #0E7490, midnight navy #0B1726, cyan #22D3EE, amber #F59E0B, light neutrals, Helvetica Neue or Arial and Menlo. Reserve green for verified success and red for errors. Verify landscape and portrait transitions, audio timing, captions and source accuracy. Use text labels unless artwork permissions are documented.

## Verification record

[23 December 2026 live AWS rehearsal, fixes and cleanup evidence](AWS-REHEARSAL.md). Before recording, verify the console shots, learner sign-in flow, billing display and captions. Repeat the exercises in lecture order. Keep account identifiers and raw state out of footage.
