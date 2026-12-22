# Release review worksheet

Copy this form for each change. Record summaries only. Keep state and plan files private.

- Ticket, environment, Git revision and owner —
- Desired result and expected resource addresses —
- Checks run and evidence of both a failure and a pass —
- Adds, updates, replacements and deletions, with reasons —
- State location, lock owner and approval authority —
- Approve or stop, and why —
- Recovery steps, verification and cleanup result —

## Example decision for L25

Stop if the revision changed after planning. Rebuild the plan for the reviewed commit. For the clean three-service demo, expect three local files, zero updates and zero deletes. A shared deployment needs an authorized runner and a lock for the target state. Restore the previous reviewed configuration and inspect the recovery plan before applying. Verify service contents and a zero-change plan. A code rollback alone cannot recover deleted production data.
