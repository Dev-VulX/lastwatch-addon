# Raid

**What it does:** keeps track of raid nights and decides who gets the loot.

**Why it's here:** loot is what guilds fight about. So we wrote [the rules](https://lastwatch.gg/loot) down first, and the add-on just follows them. Nobody has to be the bad guy.

**How it helps you:** it's fair, everybody can see the numbers, and showing up always pays off.

<!-- screenshot 21: raid-tab.png -->

## How the points work

There are three numbers, and it's simpler than it looks.

- **EP** is what you *earn*. You get it for being there: on time, for each boss, and for staying to the end.
- **GP** is what you've *spent*. It goes up when you win something.
- **Priority** is EP divided by GP. The higher it is, the sooner it's your turn.

So the more you help and the less you've won, the higher you go. After you win something you drop back a little, and somebody else gets a turn.

Every Tuesday, everybody's EP and GP drop by 10%. That way new raiders can catch up, and nobody sits on a mountain of old points.

## For everybody

| What you see | What it does | How it helps you |
|---|---|---|
| **Your points** | Your EP, GP and priority. | You know where you stand before you get your hopes up. |
| **I'll be late tonight** | Lets the officers know. | Telling us keeps you from losing points. You only miss the ones for being on time. |
| **Standings** | Everybody's points, highest first. You're in green. | Nothing is hidden. |

### Bidding

When something good drops, this box comes up. You have 20 seconds.

<!-- screenshot 22: bid-popup.png -->

| Button | Click it when... |
|---|---|
| **MS** | You want it for the way you normally play. |
| **MS OH** | Same, but you'd wear it in your off hand. It costs less. |
| **OS** | You'd use it for your second way of playing. It costs a quarter, but people who need it for their main one come first. |
| **ALT** | You want it for another character. It's free, but you're last in line. |
| **Pass** | You don't want it. |

The button types it in raid chat for you. You can also just type `MS` or `OS` yourself.

## Running a raid (officers)

It starts by itself when an officer who's leading or assisting walks into the raid. If it doesn't, start it by hand.

| What you see | What it does | How it helps |
|---|---|---|
| **Start raid** / **End raid** | Start begins keeping track. End gives out the last points and saves the night. | You don't write anything down. Just don't forget to end it, or nobody gets their points for staying. |
| **Progression night** | Gives 100 EP for every full hour on a boss we've never beaten. | A night of wiping still pays. |

### Loot

<!-- screenshot 23: raid-loot.png -->

| What you see | What it does | How it helps |
|---|---|---|
| **The item buttons** | The good stuff on the boss you just opened. Click one. | No typing. |
| **The item box** | Or click in here and shift-click any item. | For things you already picked up. |
| **First call** | Who gets it first, like healers for healing gear. It makes a guess from the item. | Usually right. Change it if it's not. |
| **Open bids (20 seconds)** | Tells the raid, and starts the clock. The price is next to it. | Everybody gets the same chance. |
| **Add a bid for...** and **MS**, **MS OH**, **OS**, **ALT** | Puts in a bid for somebody. | The game sometimes hides chat in a fight. If somebody says "I bid!", you can add it. |
| **Close bids now** | Ends it early. | When everybody has answered already. |
| **Award to ...** | Gives it to the winner and takes the points. It already worked out who won. | You don't do any math. |
| **Someone else...** | Lets you pick another person. | For when people rolled for it, or to fix a mistake. |
| **GP** | The price. You can change it first. | For things that don't have a set price. |
| **Cancel** | Forgets it. Nobody pays. | You clicked the wrong thing. |

You still hand over the item yourself. The add-on only keeps the points.

**What if two people are tied?** It looks at these in order: higher priority, more EP, fewer items tonight, more raids lately, then who's been in the guild longest. Tank gear goes to the main tank before anybody else. You'll never have to decide.

### Raiders tonight

<!-- screenshot 24: raid-raiders.png -->

| What you see | What it does | How it helps |
|---|---|---|
| **The first drop-down** | Their job tonight. Tanks and healers earn 20% more. | Set this early so they get their extra. |
| **The second drop-down** | **Here**, **Late, told us**, or **Late, no notice**. It fills itself in when somebody shows up late. | Change it if they told you another way. |
| **Swap** / **Undo** | Marks somebody who sat out so another person could come in. | They keep all their points. Being nice shouldn't cost you. |
| **Add someone on standby...** | Somebody who's ready in case we need them. | They earn the same as everybody else. |
| **Mark a no-show...** | Signed up, didn't come, didn't say. | They lose 50 EP when the raid ends. |

### Adjust points

For fixing things by hand. Click a name in the standings to start.

<!-- screenshot 51: raid-standings.png -->

| What you see | What it does | How it helps |
|---|---|---|
| **Pick someone...** | Who it's for. | You can click their name in the list instead. |
| **EP** and **GP** | How much. Put a minus in front to take away. | |
| **Reason** | Why. You have to fill it in. | In a month nobody will remember. This will. |
| **Apply** | Makes the change, with your name on it. | Everybody can trust it. |
| **+50 EP attunement help** | A quick thank-you for helping somebody get into Onyxia. | One click for the one you'll use most. |

Under that you'll see the last 15 changes and the last 10 raids.

## The numbers

**What you earn**

| For | EP |
|---|---|
| Being in the group by 5:50 PM on the raid leader's clock | 50 |
| Each boss in Barrow Deeps | 75 |
| Each boss in Hyjal Summit | 45 |
| Onyxia | 200 |
| Each boss anywhere else | 75 |
| Staying to the end | 50 |
| Being late without telling us | -50, and no points for being on time |
| Not showing up without telling us | -50 |

**What things cost (main spec)**

| Item | GP |
|---|---|
| Two-hand weapon, or a hunter's bow, gun or crossbow | 150 |
| Head, chest, legs, trinket | 120 |
| One-hand weapon | 100 |
| Shoulders, hands, waist, feet | 90 |
| Off hand, shield, or a one-hand weapon bid as MS OH | 70 |
| Neck, ring, cloak, wrist, wand, relic, thrown, or a bow, gun or crossbow for anybody else | 60 |
| Bag | 30 |
| Anything legendary | 300 |

Everybody starts at 100 GP and never goes below it. Second spec pays a quarter, rounded up. Other characters pay nothing.

**People helping us from outside the guild** don't earn points. They can roll for what nobody else bid on.
