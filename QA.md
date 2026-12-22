# Instructor handoff · 2027 edition

Course template v1.2. Last verified 2026-12-22 on macOS 26.3 Apple Silicon, Terraform 1.15.2, hashicorp/local 2.9.1 and hashicorp/aws 6.75.0. Provider checksums collected for Darwin and Linux arm64/amd64 and Windows amd64.

Run `bash scripts/check.sh` from a trusted clean clone with Git and Terraform. It exercises committed HEAD in a fresh temporary directory and prints its location. It ignores uncommitted changes. Review code before running. It automatically applies and destroys only disposable local examples. Delete the printed temporary copy after inspection.

All 14 directories passed the expected checks with a local mirror of signed provider downloads. Verified formatting, initialization, validation, QA input rejection, saved plans, local apply, no-change plans, cleanup, drift repair and state move. The AWS and capstone starters intentionally failed assertions and their solutions passed. Additional drills verified replacement of the page, catalog change, worker-only repair, rollback, restoration and cleanup.

## Recording plan

Open each lesson with the ticket or a prediction. Demonstrate the exact README commands, pause on the relevant output and finish on the learner action. Read numbers aloud only after they appear. Use the supplied lab paths and show failures before fixes.

| Module | Reveal in narration order |
|---|---|
| 1 | Browser preview, HCL, plan, file, unchanged plan |
| 2 | Input, validation, computed name, JSON |
| 3 | Map, filtered keys, stable addresses, catalog |
| 4 | Configuration, state binding, changed file, repair and move |
| 5 | Caller, module, output, failed and corrected assertion |
| 6 | Commit, checks, approval, locked state and verification |
| 7 | Source network, rule, destination, test result |
| 8 | Ticket, plan totals, three files, incident, recovery and empty state |

Use progressive diagrams with stationary titles and canvas. Keep actual terminal output readable. Use Readov teal #0E7490, navy #0B1726, cyan #22D3EE, amber #F59E0B and light neutrals. Use Helvetica Neue or Arial and Menlo for code. Reserve red for errors and green for verified success. Use text labels unless official artwork rights and attribution are documented.

Before recording or publishing video, retest from a new learner machine, including direct downloads, Linux and WSL. Recheck provider versions and service costs. Review every manual step, captions, audio timing, terminal readability and landscape/portrait transitions. No videos have been produced. Live AWS, remote state, hosted CI and live import are outside the tested path. Record date, versions, results and remaining gaps here after each refresh.
