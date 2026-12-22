# Testing and errors

## If something goes wrong

<!-- screenshot 39: errors-window.png -->

Any error is saved with what the add-on was doing just before. The first time, a small box pops up near the top of your screen:

- **Show errors** opens the list
- **OK** closes the box

You can open the list any time from **Escape > Options > AddOns > Add-on errors > Show errors**.

To send it to someone, click in the text, press **Ctrl+A**, then **Ctrl+C**, and paste it.

| Button | What it does |
|---|---|
| **Clear all** | Empties the list. It asks you to click again to be sure. |
| **Close** | Closes the window. |

The same list covers the author's other add-ons: Tendwell, Stashwise, Handiwork, See You Soon and Chat Scribe.

## The add-on checkup

<!-- screenshot 40: checkup.png -->

**Officers > Tests > Run all**, or `/checkup`. It tries each feature of Last Watch, Tendwell and Stashwise, one at a time, for a couple of minutes. It pauses in combat and never posts in chat, invites, mails or moves items.

| Button | What it does |
|---|---|
| **Test all** / **Stop** | Starts it or stops it. |
| **Save for Claude** | Reloads the game so the report is written to your saved files. The add-on is built with Claude, and this is the report it works from. |
| **Last saved report** | Shows the one from last time. |

## The test checklist

<!-- screenshot 41: test-checklist.png -->

**Officers > Tests > Test checklist**, or `/lw tests`. Every feature, how to try it, and where it stands:

- **Seen working:** the add-on saw it do its job
- **Works** or **Broken:** you clicked it
- **Error:** it failed
- **Retest:** a newer version changed it since it was tested
- **Not tested**

| Button | What it does |
|---|---|
| **Works** / **Broken** | Your verdict. Broken also saves the last few things the add-on did. |
| **Showing: everything** | Click to go through everything, still to test, broken, and working. |
| **Report for Claude** | Opens the debug report, with this list at the bottom. |

## The debug report

<!-- screenshot 42: debug-report.png -->

`/lw debugreport`. Errors, recent activity and which game features add-ons can use.

| Button | What it does |
|---|---|
| **Run checks again** | Checks the game features again. |
| **Clear** | Empties the errors and activity. It doesn't ask first. |
| **Test all** | Opens the checkup and starts it. |
