# Testing and errors

Add-ons break sometimes. This one writes down what went wrong, so it can be fixed.

**How that helps you:** you never have to explain what happened. Just send us what it saved.

## If something goes wrong

A small box comes up near the top of your screen the first time. Your character is fine, and you can keep playing.

- **OK** closes the box.
- **Show errors** shows you what happened.

You can look any time: press **Escape**, then **Options**, **AddOns**, **Add-on errors**, **Show errors**.

<!-- screenshot 39: errors-window.png -->

**To send it to us:** click in the text, press **Ctrl+A** to select it all, press **Ctrl+C** to copy it, and paste it to us on Discord.

| Button | What it does | How it helps you |
|---|---|---|
| **Clear all** | Empties the list. It asks once more to be sure. | Start fresh after something's been fixed. |
| **Close** | Closes the window. | |

It also keeps an eye on our other add-ons, like Tendwell and Stashwise, so there's only one place to look.

## The add-on checkup

**What it does:** tries out everything in the add-on, one thing at a time, and tells you what works.

**Why it's here:** it finds problems before you do.

**How it helps:** after a new version, it takes a couple of minutes to know everything's all right. It won't say anything in chat, invite anybody, or touch your mail or bags. If you get in a fight, it waits.

Officers find it under **Officers > Tests > Run all**. Anybody can type `/checkup`.

<!-- screenshot 40: checkup.png -->

| Button | What it does | How it helps |
|---|---|---|
| **Test all** / **Stop** | Starts it, or stops it. | Stop any time. It does no harm. |
| **Save for Claude** | Reloads the game so the results are saved. | We build this add-on with Claude, an AI. This is the report it uses to fix things. |
| **Last saved report** | Shows the results from last time. | See if something got better or worse. |

## The test checklist

**What it does:** lists every feature, and whether anybody has seen it work.

**Why it's here:** so we don't forget to try something, or try the same thing twice.

Officers find it under **Officers > Tests > Test checklist**. Anybody can type `/lw tests`.

<!-- screenshot 41: test-checklist.png -->

What the words mean:

- **Seen working:** the add-on saw it work by itself. Nothing to do.
- **Works** or **Broken:** somebody tried it and said so.
- **Error:** it went wrong.
- **Retest:** we changed it, so somebody should try it again.
- **Not tested:** nobody has tried it yet.

| Button | What it does | How it helps |
|---|---|---|
| **Works** / **Broken** | Tells us what happened when you tried it. | Broken also saves what the add-on was just doing, which is a big clue. |
| **Showing: everything** | Click it to see only what still needs testing, what's broken, or what works. | A shorter list. |
| **Report for Claude** | Opens the debug report. | Everything we need is in one place. |

## The debug report

**What it does:** shows what the add-on has been up to. It isn't pretty, and it isn't meant to be.

**How it helps:** if we ask you for it, type `/lw debugreport` and copy it to us. You don't need to understand it.

<!-- screenshot 42: debug-report.png -->

| Button | What it does | How it helps |
|---|---|---|
| **Run checks again** | Takes a fresh look. | For after you've changed something. |
| **Clear** | Empties it. It doesn't ask first. | Makes it easy to see what happens next. |
| **Test all** | Opens the checkup and starts it. | A shortcut. |
