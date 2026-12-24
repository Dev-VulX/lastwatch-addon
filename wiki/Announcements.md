# Announcements

**Officers > Announcements.** Everything the add-on says for the guild: guild chat notes, the message of the day, calendar reminders, welcomes, shout-outs and recruiting ads.

<!-- screenshot 31: announcements-messages.png -->

**Only one officer's add-on posts at a time.** It's the highest guild rank online, and the top line says who. If they log off, the next one takes over within a couple of minutes. Changes made here go to the other officers' add-ons right away.

## Messages

Each line is one message. A new install comes with a few ready-made ones. They're ticked, but nothing posts until you turn it on under [Switches](#switches).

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

## Officer notes

<!-- screenshot 44: announcements-officer-notes.png -->

Reminders for officers. They post in **officer chat**, never guild chat, and only officers' add-ons have them. Any officer can change them.

| Control | What it does |
|---|---|
| **Add officer note** | Adds what you typed to every officer's list, switched on. Up to 250 letters. |
| **Tick box** | On or off. |
| **The text** (text box) | Edit it and press Enter. |
| **Post now** | Says it in officer chat right away. |
| **x**, then **Sure?** | Deletes it for every officer. |

Ticked notes post by themselves when at least one other officer is online: one an hour at most, and the same one once a day at most. When everyone online has seen it enough times, that drops to once a week.

## Switches

<!-- screenshot 32: announcements-switches.png -->

| Tick box | Starts | What it does |
|---|---|---|
| **Rotating notes in guild chat** | Off | Posts your notes, spaced out by the timers. |
| **Send notes as a private pop-up** | Off | Add-on users see notes in a small box and nothing goes in guild chat. |
| **Rotate the message of the day** | Off | Offers the next one when it's due. You click Set it, because the game needs a real click. |
| **Calendar reminders** | Off | Guild events from the in-game calendar: the afternoon before, within three hours of the start, and in the last half hour. It never mentions your personal events. |
| **Welcome new members in guild chat** | Off | One friendly line once they're online. Several people joining together get one line. |
| **Also whisper new members** | Off | The Discord and website links, a minute after the welcome. |
| **Shout-outs** | Off | Level 60, first and second epics, every slot epic, guild anniversaries, thanks for donations to an officer or the guild bank. |

These start off on a new install, and officers share them: if one officer switches notes on, they're on for the guild. A new officer's add-on picks up the current settings from another officer. Updating the add-on never changes your notes, messages or switches.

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

<!-- screenshot 53: announcements-posting-order.png -->

A list of every officer, highest guild rank first, with who's posting now. There's nothing to set up: the highest rank online with the add-on posts, and the next one takes over when they log off. Two people with the same rank go alphabetically. To change who posts, change ranks in the guild.

## Recruiting ads

Forever only lets add-ons post in public chat from a real click, so a box asks each time. It comes up:

- **When you enter a new zone**, for that zone's General chat
- **On a timer**, General and then Guild Recruitment 5 minutes later

It leaves out zones more than 5 levels above our highest member, zones any officer advertised in during the last 30 minutes (or whatever the last timer says), and anywhere you're in a fight. Nothing goes in Trade chat. The box itself is explained in [Pop-ups](Pop-Ups#recruiting-ad).

**Only when we need people.**

<!-- screenshot 52: announcements-ads.png -->

Under **Officers > Announcements > Recruiting ads**:

| Setting | Starts at | What it does |
|---|---|---|
| **Show me the ad box** | Off | Your own choice. It doesn't change anything for the other officers. |
| **People is enough** | 80 | Once the guild has this many people, no ad box comes up. When it drops below, the box comes back. 0 means always advertise. |

The line under it shows the count right now. Alts don't count, and neither does the bank character. The add-on knows someone's alts from their own add-on, so an alt of somebody who doesn't use it still counts as a person. **Advertise now** still works at any number.
