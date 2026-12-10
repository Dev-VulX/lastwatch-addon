# Last Watch add-on: plan

The guild's own add-on for World of Warcraft: Forever. One add-on for everyone in Last Watch.
It's recommended, not required: nothing in the guild needs it, but it powers the website's
profiles, stats and crafting list. Downloads come from this repository's releases, and the
**Download** button on lastwatch.gg/addon/ always points at the newest one.

## Ground rules

- Add-ons can't go online. Everything reaches the website through an officer's export.
- Shares only with Last Watch members. Never reads chat or whispers.
- Light on performance. Nothing that slows the game down.
- Forever restricts some add-on features inside dungeons and raids. Test everything there.

## For every member

- **Profile data:** level, equipped gear and professions for the website's character sheet.
- **Recipes known:** read when the profession window is opened, for the Crafters page.
- **Stats** (counted from the day it's installed):
  - Kills: killing blows on players, honorable kills, mobs by type, critters
  - Deaths: to players, mobs, falling, drowning, lava
  - Distance traveled in miles: on foot, mounted, flight paths, boats. Teleports and hearthstones are ignored.
    May not count inside dungeons and raids.
  - PvP: honorable kills (lifetime, from the game), duels won and lost
  - Also: time played, quests completed, gold looted, potions drunk, fish caught, flight paths taken,
    hearthstone uses, jumps, times resurrected, dungeon clears
- **Stat sync:** members' stats quietly sync to any officer online at the same time, so nobody uploads anything.
- **Raid standing:** see your own attendance and loot points in game.

## For officers

- **Guild export:** one export carries the roster, professions, recipes, gear and everyone's stats to the website.
- **Raid tracking:** attendance, join and leave times, who was present for each boss, and loot received.
- **Loot points (EP/GP):** keeps the guild's standings in one shared pool across all raids, with an in-game window.
  Follows the written loot rules: tanks and healers first, no rolling on ties, late without notice costs points.

## Guild announcements

- **Rotating message of the day:** sets the guild message of the day automatically, rotating through a list
  (raid night reminders, newest news, recruiting notes, requirements). Changes every few hours.
  Only works for ranks allowed to edit the message of the day.
- **Calendar reminders:** reads the in-game guild calendar and posts reminders in guild chat, for example
  "Raid tonight at 6 PM Eastern, invites at 5:45" a few hours ahead, and "Dungeon night tomorrow."
- **Rotating guild chat notes:** one note about once an hour at most: news, requirements, links to the website.
- **Officer window:** add, edit, reorder and switch off messages in game. Officers' add-ons share the list with each other.
- **Only one poster:** when several officers are online, their add-ons agree on one of them to post,
  so nothing appears twice. Who posts follows a set order:
  1. Dave (Terren Featherbrow, or any of his characters)
  2. Laura
  3. Ron (Mack Buzzard)
  4. Everyone else, by guild rank, highest first. Ties go alphabetically by name, so every add-on picks the same person.
- **Automatic hand-off:** the highest person in that order who is online takes over. If someone higher logs in,
  they take over right away. If the poster logs off, the next person in line picks it up with no gap and no repeats.
  The order is a setting in the officer window, listed by character so alts count for the right person.
- **Needs someone online:** posting only happens while an officer with the add-on is logged in.
- **Private pop-ups (option):** reminders can show privately to members who have the add-on instead of in guild chat.

## Releases

- Each finished version is published as a GitHub release with a zip file.
- The website's Download button links to the newest release, so it never needs updating by hand.
