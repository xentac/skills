# Focus, WebSockets, clicks, and iframes

Details under the Scripting Abuse rule for scripts that run on Torn's pages.
Read `rules-and-compliance.md` first.

Source: an [unofficial rules guide](https://rezidentvx.github.io/torn-rules/rules/Scripting%20Abuse.html)
that cites staff forum posts and mails. The guide itself is not a staff
ruling, so check its citations before relying on a point that decides a
design.

- **WebSocket data is page data.** Reading the socket, or the DOM changes it
  causes, falls under the scraping rules, not the API rules.
- **Scraping is about purpose.** It means extracting page data to send it to
  another system or page, call attention to a page, or raise an alert.
  Changing how the viewed page looks is generally not scraping.
- **Actively viewed means focused.** The page is in the foreground, visible,
  and being used by the player. A page left open on a second monitor doesn't
  count. Check `document.hasFocus()` before each read or write.
- **This is stricter than checklist item 3** in `rules-and-compliance.md`,
  which reports a tool developer's view that silently reading an unfocused
  page is acceptable. Design to the stricter reading.
- **One player action per non-API request**, page loads included. A click or
  a keypress counts; holding a key doesn't count as more. A script may fill
  in a form if the player submits it.
- **Same page only.** Send a non-API request only from a page where it would
  naturally occur.
- **One input may do different things.** The guide says a script may interpret
  an input however it likes, such as spamming the same key to perform various
  actions. The one-action-per-request rule still applies.
- **iframes are allowed** if the player triggers each load, like any other
  page load. The attack page (`/page.php?sid=attack&user2ID=<id>`) does load
  in an iframe on the faction page (seen by a player in Dec 2026).
- **Not covered:** moving Torn's own buttons under a still cursor. The guide
  doesn't mention it, so treat it as a gray area and ask staff.

## What the socket sends

From a few recordings of faction pages in Dec 2026, so don't assume that this
list is complete.

- The socket is `ws-centrifugo.torn.com/connection/websocket`, and the page
  can hold several connections at once. Empty `{}` messages arrive regularly
  and carry nothing.
- An update sits at
  `push.pub.data.message.namespaces.<namespace>.actions.<action>`, with the
  channel name in `push.channel`.
- Channels named `faction-users-<number>` carry the `users` namespace:
  - `updateStatus`: `userId` and `status` (`text`, `color`, `okay`,
    `updateAt`, `area`). For someone in hospital, `updateAt` is when they get
    out, in Unix seconds: it matched the API's end time for two players. For
    someone traveling it is always about a minute ahead, so it isn't their
    landing time. It is when the page will next ask about them.
  - `updateIcons`: `userId` and `icons`, the whole icon tray as HTML. The
    hospital icon is `icon15`. Its title says who or what put them there and
    has the seconds left in `data-time`, with the quotes written as `&#039;`.
    The number after each icon's `___` differs in every message. Many of
    these messages repeat unchanged icons, often in quick runs for players who
    are online.
- A channel with a long hex name appears to be the player's own. It carried
  `sidebar.updateChain` and `attack-effects.hit`. Treat the name as private.

## What the war page requests by itself

From about 23 minutes of viewing several ranked war pages in Dec 2026.
A script must not make or repeat these requests.

- `/faction_wars.php?step=getwarusers`, once on load: every member of both
  factions, with `status` as in `updateStatus`, `score`, `level`,
  `lastaction`, and `onlineStatus`. So the hospital end times are on the page
  from the start.
- `/faction_wars.php?step=getwardata`, every 6 seconds: everyone's
  `onlineStatus`, and on some answers the war score and
  `okayMemberAmount` for each side. It has no status for each member, so it
  can't correct a wrong one.
- `/page.php?sid=factionsRankedWarProcessBarRefresh`: `status` and `icons` for
  the players named in `userIds[]`. The page sends it when a player's
  `updateAt` is reached, so once a minute for each traveler. It also does so
  when a hospital stay runs out: in all 20 cases seen, the answer came 0.3 to
  0.7 seconds after the end time and turned the row to Okay, with no socket
  message. Leaving hospital early did arrive as a socket `updateStatus`.
- `/page.php?sid=factionsUsers&step=okayAmount`, every 10 seconds: how many
  members of each faction are okay.

The `timestamp` in a `getwardata` answer is Torn's time in whole seconds. It is
always a little behind, so the highest `timestamp` minus arrival time gives a
time that Torn's clock has certainly passed.

For Torn's time in a script, use `window.getCurrentTimestamp()`: milliseconds
since 1970 by Torn's clock. By default the page moves it on one second at a time
and corrects it every two minutes from a single request, so it can be up to a
second behind. It may be missing while the page loads.
