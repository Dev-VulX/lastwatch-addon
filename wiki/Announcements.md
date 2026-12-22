# Announcements

**Officers > Announcements.** Everything the add-on says for the guild: guild chat notes, the message of the day, calendar reminders, welcomes, shout-outs and recruiting ads.

<!-- screenshot 31: announcements-messages.png -->

**Only one officer's add-on posts at a time.** The top line says whose. If they log off, the next one takes over within a couple of minutes. Changes made here go to the other officers' add-ons right away.

## Messages

Each line is one message.

| Control | What it does |
|---|---|
| **Tick box** | On or off. New messages start off. |
| **Note / MOTD / Ad** | Click to change the kind. **Note** goes in guild chat, **MOTD** is the message of the day, **Ad** is a recruiting ad for public chat. |
| **The text** (text box) | Edit it and press Enter. Escape undoes it. MOTDs are cut at 128 letters, others at 250. |
| **^** and **v** | Move it up or down. |
| **x** | Deletes it. It doesn't ask first. |

| Button | What it does |
|---|---|
| **Add a note**, **Add a message of the day**, **Add a recruiting ad** | Adds a new line, switched off. |
| **Post a note now** | Posts the note that's waited longest, skipping the timers. |
| **Advertise now** | Starts an ad round: General, then Guild Recruitment 5 minutes later. |
| **Test: post every 5 seconds** / **Stop test** | Really posts your notes in guild chat every 5 seconds. Stops by itself after 2 minutes. |

## Switches

<!-- screenshot 32: announcements-switches.png -->

| Tick box | Starts | What it does |
|---|---|---|
| **Rotating notes in guild chat** | On | Posts your notes, spaced out by the timers. |
| **Send notes as a private pop-up** | Off | Add-on users see notes in a small box and nothing goes in guild chat. |
| **Rotate the message of the day** | On | Offers the next one when it's due. You click Set it, because the game needs a real click. |
| **Calendar reminders** | On | Guild events the day before, about three hours before, and half an hour before. |
| **Welcome new members in guild chat** | On | One friendly line once they're online. Several people joining together get one line. |
| **Also whisper new members** | On | The Discord and website links, a minute after the welcome. |
| **Shout-outs** | On | Level 60, first and second epics, every slot epic, guild anniversaries. |
| **Recruiting ads** | On | Shows you the ad boxes. |

## Timers

<!-- screenshot 33: announcements-timers.png -->

Type a number and press Enter. Out-of-range numbers are pulled back in.

| Timer | Starts at | Range |
|---|---|---|
| Notes at least this many minutes apart | 60 | 15 to 1440 |
| Announcements at least this many minutes after any other post | 5 | 1 to 120 |
| Someone has seen a note enough after this many times | 5 | 1 to 50 |
| When everyone online has seen it enough, wait this many hours | 24 | 1 to 168 |
| Give someone who just logged in this many minutes first | 3 | 0 to 60 |
| Change the message of the day every this many hours | 4 | 1 to 168 |
| Rest between recruiting ad rounds (minutes) | 30 | 15 to 480 |

**How notes decide when to go out:** the add-on keeps track of who was online for each note. The more people online who haven't seen it enough, the sooner it goes out, but never sooner than the first timer. If everyone has seen it plenty, it waits the long time instead.

Welcomes and shout-outs don't wait for the timers. They wait a minute and a half to gather anyone else, then go out as one line.

## Posting order

Who posts first when several officers are on. Anyone not listed follows by guild rank. Only the guild leader can change it.

| Control | What it does |
|---|---|
| **Name** (text box) | The person. |
| **Characters** (text box) | All their characters, separated by commas. |
| **^**, **v**, **x** | Move up, move down, remove. |
| **Add a person** | Adds a line. |
| **Paste from the website** (text box) and **Apply** | Replaces the whole order with a code from Officers' Quarters on lastwatch.gg. |

## Recruiting ads

Forever only lets add-ons post in public chat from a real click, so a box asks each time. It comes up:

- **When you enter a new zone**, for that zone's General chat
- **On a timer**, General and then Guild Recruitment 5 minutes later

It leaves out zones more than 5 levels above our highest member, zones any officer advertised in during the last 30 minutes (or whatever the last timer says), and anywhere you're in a fight. Nothing goes in Trade chat. The box itself is explained in [Pop-ups](Pop-Ups#recruiting-ad).
