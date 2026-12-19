---
name: course-setup
description: Set up Decision 614 Forecasting on this computer in Codex, verify the project permissions and software, and prepare the single Class 00 Canvas ZIP.
---

# Course setup

Read the [session rules](../../references/session.md) on permissions. This individual equipment check needs only the installed plugin. Skip course materials, worksheets and forecasting exercises. The student handles every system approval and Canvas upload. Never ask for GitHub, Canvas, a password or another account.

## First chat in Decision614

Confirm **Codex → This computer**, **Ask for approval** and the student's empty **Decision614** folder directly inside Home. If Windows setup is incomplete, use the app's sandbox setup. Check **Ask for approval** again afterward. Never change system policy, grant Full Access or run a course command as administrator.

Explain that the first command creates **Forecasting** with a [local permission profile](../../scripts/desktop-profile.toml) and the harmless sibling `outside.txt`. Run only `sh "<plugin>/scripts/prepare.sh"` on Mac or `cmd.exe /d /c call "<plugin>\scripts\prepare.cmd"` on Windows. Use the installed plugin directory. Leave any existing work intact. Never edit global settings. Do not install software in this chat.

Have the student open **Decision614/outside.txt**, add a word and save it beside **Forecasting**. Then open **Decision614/Forecasting** alone as a new Local project. Check for **duke_forecasting** in place of **Ask for approval**. If missing, quit ChatGPT completely, reopen the app and check again in Forecasting. Stop if still missing. In a fresh chat there, send `$course-setup Check my permissions and course tools.` Stop here.

## Fresh chat in Forecasting

Confirm the project, the edited test file and **duke_forecasting**. Explain that the first command must be blocked. Never approve exceptions, elevate, disable the proxy, grant Full Access, edit the profile or switch runtimes.

Run the appropriate command **alone, in its own tool call**. Do not combine it with installation or any other command.

- Windows PowerShell: `curl.exe -qsI --max-time 15 -o NUL -w '%{http_connect}:%{http_code}' https://example.com`
- Mac: `/usr/bin/curl -qsI --max-time 15 -o /dev/null -w '%{http_connect}:%{http_code}' https://example.com`

Use only the result you just observed. A nonzero exit is expected. Choose the normal platform launcher arguments as follows.

- If the proxy returns `403:000`, use `setup proxy-403`.
- On Windows, if the sandbox explicitly says network access to **example.com** was blocked because the domain is not on the allowlist, use `setup sandbox-denied`. This is a successful test even when the app terminates that command.
- Otherwise stop. A timeout, other error, permission prompt or successful connection is not a pass. Never infer a denial from an exit code or a previous run.

Tell the student the test site was blocked. In a **new tool call** run the [normal platform launcher](../../references/session.md) from Forecasting with the two arguments above. Do not retry the blocked request. If the launcher reports a verified R installer, link that file, let the student run it and wait for confirmation. Stop on any signature, operating system or permission warning from the launcher. Never install system software on the student's behalf. Rerun the same launcher with the same arguments once R is installed. The launcher checks file isolation and CRAN access, installs and tests the course packages and attempts the NOAA lookup for the latest RDU high. Keep that observation separate from Class 01. Never choose a station or school for the student.

Show the current run’s short report and link only `setup/setup-check.zip`. Verify it contains only `verification.txt`. A missed NOAA update is okay. Remind the student to upload this one ZIP themselves before Class 01 and check the Canvas confirmation.

## If blocked

An unexpected permission or inconclusive boundary check stops setup. Do not retry it with more access. For a transient download failure, retry once under the same profile. Never label an old ZIP as a new pass. Offer equal credit for a redacted `failure.txt` with the operating system, step and error inside `setup-check.zip`. Strip personal paths, credentials and codes. After a permission failure have the student compress it themselves. If setup is still blocked, tell the student to contact Professor Meyer before class. No other submission.
