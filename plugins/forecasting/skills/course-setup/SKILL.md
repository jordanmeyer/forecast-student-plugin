---
name: course-setup
description: Set up Decision 614 Forecasting on this computer in Codex, verify the project permissions and software, and prepare the single Class 00 Canvas ZIP.
---

# Course setup

Read the [session rules](../../references/session.md) on permissions. This individual equipment check needs only the installed plugin. Skip course materials, worksheets and forecasting exercises. The student handles every system approval and Canvas upload. Never ask for GitHub, Canvas, a password or another account.

## First chat in Decision614

Confirm **Codex → This computer**, **Ask for approval** and the student's empty **Decision614** folder directly inside Home. On Windows, the app needs its administrator-approved sandbox. If setup is incomplete, stop and have the student finish it with the app or campus IT. Never choose the fallback without administrator setup. Never change system policy, grant Full Access or run a course command as administrator.

Explain that the first command creates **Forecasting** with a [local permission profile](../../scripts/desktop-profile.toml) and the harmless sibling `outside.txt`. Run only `sh "<plugin>/scripts/prepare.sh"` on Mac or `& "<plugin>\scripts\prepare.cmd"` from the Windows app’s PowerShell prompt. Use the installed plugin directory. Leave any existing work intact. Never edit global settings. Do not install software in this chat.

Have the student add a word to the test file, save it and open **Decision614/Forecasting** alone as a new Local project. Ask them to check for **duke_forecasting** with approvals going to them. In a fresh chat there, send `$course-setup Check my permissions and course tools.` Stop here.

## Fresh chat in Forecasting

Confirm the project and that the student edited the test file and sees the expected permissions. Explain the two negative tests. Decline any request to reach `example.com` or access the outside file or settings. Never elevate the tests, disable the proxy, grant Full Access, edit the profile or switch runtimes to work around a denial.

Run the normal platform launcher with activity `setup` from Forecasting. If it reports a verified R installer, link that file, let the student run it and wait for confirmation. Stop on any signature, operating system or permission warning. Never install system software on the student's behalf. Rerun the same launcher once R is installed. The launcher installs the course packages, checks the models and stock helper, and attempts the NOAA lookup for the latest RDU high. Keep that observation separate from Class 01. Never choose a station or school for the student.

Show the current run’s short report and link only `setup/setup-check.zip`. Verify it contains only `verification.txt`. A missed NOAA update is okay. Remind the student to upload this one ZIP themselves before Class 01 and check the Canvas confirmation.

## If blocked

An unexpected permission or inconclusive boundary check stops setup. Do not retry it with more access. For a transient download failure, retry once under the same profile. Never label an old ZIP as a new pass. Offer equal credit for a redacted `failure.txt` with the operating system, step and error inside `setup-check.zip`. Strip personal paths, credentials and codes. After a permission failure have the student compress it themselves. If setup is still blocked, tell the student to contact Professor Meyer before class. No other submission.
