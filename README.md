# Decision 614 Forecasting

Use the **ChatGPT desktop app** on Mac or Windows. Sign in to your Duke workspace. You can install the course plugin without a GitHub account.

**Windows pilot.** Use an up-to-date Windows 11 computer that supports [MXC](https://learn.chatgpt.com/docs/windows/windows-sandbox). If ChatGPT asks you to finish Windows setup, check **Ask for approval** again afterward. Leave Windows security settings and PowerShell policy alone.

## Install once

Open **Plugins**. If prompted, choose **Connect plugins → Browse all plugins**. Select **Add → Add a marketplace**.

| Field | Enter |
| --- | --- |
| Source | `jordanmeyer/forecast-student-plugin` |
| Git ref | `v11.6.1-rc.2` |
| Sparse paths | Leave blank |

If you see one field, use `jordanmeyer/forecast-student-plugin@v11.6.1-rc.2`. Choose **Add marketplace**, open **Decision 614 Forecasting** by **Jordan Meyer** and select **Connect**.

## Before Class 01

1. Create an empty `Decision614` folder directly inside your home folder. On Mac, use **Finder → Go → Home**. On Windows, enter `%USERPROFILE%` in File Explorer.
2. Open the **ChatGPT** menu in the upper left and choose **Codex**. Start a new chat on **This computer**. Choose only `Decision614` as the project. Check for **Ask for approval**. A folder linked to a cloud chat is insufficient.
3. Type `$course-setup`, select **Forecasting: Course Setup** and send `Set up my Forecasting project.` Once the folder and test file appear, add a word to `outside.txt` and save it. Leave it beside `Forecasting`. Open **only** `Decision614/Forecasting` as a new project on **This computer**.
4. Check for **duke_forecasting**. If missing, quit ChatGPT completely, reopen it and check the Forecasting project again. Stop if still missing. Keep Full Access off. In a fresh chat, send `$course-setup Check my permissions and course tools.` The first check should report that access to `example.com` was blocked.
5. If you need R, open the verified installer yourself. On Windows, check that the publisher is **Martyn Plummer**. Decline requests to access the test file, change permissions or reach `example.com`. Stop if a permission check fails or is inconclusive.
6. Review the result and submit just `setup/setup-check.zip` yourself on Canvas. Follow the Class 00 handout if you get stuck.

The project uses the Build with AI permission settings with R and course data sources. Windows uses MXC and permits connections in both directions on the same computer, and the proxy allows approved hostnames to resolve to private addresses. Avoid running unrelated local services during coursework.

## During the course

Class 00 needs only the plugin. For later classes, copy the `course` folder from the separately supplied class materials into `Decision614/Forecasting` once. Keep your work in that same project. Start each new chat with the relevant [course skill](plugins/forecasting/README.md).
