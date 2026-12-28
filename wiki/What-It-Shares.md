# What it shares

You should know what other people can see about you. So here it is, in plain words.

**Why it shares anything:** that's how the add-on works. If it didn't tell guildies about your recipes, nobody could find you to make something.

## What guildies can see

**Everybody in the guild with the add-on** can see:

- Your level, race, gear, professions and recipes
- Your stats, and which characters are yours
- What you like to play
- Crafting orders, runs, bounties, contests, mentors and the Grudge List
- What's in the guild bank, who gave what, and the gold log
- Raid points
- Where you are on the map, while somebody in the guild has their map open. Never from a dungeon, raid or battleground. Turn it off under Guild life > Map
- Horde players you killed out in the world, and where
- Who you ran a dungeon with, and which raids you're saved to

**Only officers** can see the blacklist, the record of who joined, left and was removed, and the reminders that go in officer chat. If you invite somebody to the guild, your add-on quietly asks the officers' add-ons whether that name is on the list. It only finds out if the answer is yes.

**Only the Guild Leader and Captains** can see the notes about a person, join dates, how much people gave to an officer.

Your add-on only sends out *your* characters. Officers' add-ons pass things along, so people who are never on at the same time still see each other.

What ends up on the website is listed on [Website and uploading](Website-and-Uploading#what-goes-up).

## Does it read my chat?

**Not your whispers or your party chat.** Guild chat is different since version 1.29:

- **It looks at each line of guild chat to see if somebody's asking for a group,** so it can [ping](Party-Up#group-pings) the people who could go. Your add-on does that by itself, on your computer. If somebody just came out of a dungeon and missed a request, it passes that one line along to them.
- **When somebody asks for a group, an officer's add-on writes down who was on and what zone they were in.** Only officers see it. It helps us work out why people don't find groups.

There are four more small exceptions:

- **While loot is being bid on,** it looks in raid and party chat for the words `MS`, `MS OH`, `OS` and `ALT`, so your bid counts.
- **When somebody whispers an officer,** the officer's add-on looks at *who* it's from, never at what they said. That's for the blacklist.
- **When you type `/ginvite` and a name,** it looks at the name, for the same reason.
- **Right after an officer posts our ad,** it checks that the ad showed up.

It also reads the game's own messages, like "You gain 200 experience". That's how it counts your stats.

## Does it say things as me?

Only when you click something, or when you're the officer whose add-on is doing the posting.

| Where | What it might say |
|---|---|
| Guild chat | Your call for help, thank-yous for bounties, contest winners, and the guild's [announcements](Announcements) |
| Officer chat | The reminders officers turned on under [Officer notes](Announcements#officer-notes) |
| Whispers | "Want to group up?" when you click **Ask**, a hello to new members, and a heads-up to people with an old version |
| Raid or party chat | Your bids, and who won |
| Public chat | Our recruiting ad, one click at a time |

If your whispers open in little windows, the ones the add-on starts are closed again so they don't clutter your screen. When the person answers, you'll see it as usual.

**It never sends mail, gold or items.** It can fill in a letter for you, but you're the one who clicks Send.

## When something breaks

Nothing is sent unless you switch it on, under **Guild life > Settings**. With it on, if this add-on runs into an error, the error message, where in the code it happened, the version and your character's name go to the person who makes the add-on. That's all, and it goes slowly, each error once.
