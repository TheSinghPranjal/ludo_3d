# Wi-Fi Play (local multiplayer)

2–4 phones on the same Wi-Fi, or connected to one phone's hotspot. No
internet, account or server needed. Online play over the internet is
intentionally not included for now.

## How players use it

1. Host: **Wi-Fi Play → HOST A ROOM**. The room screen shows this phone's
   address (e.g. `192.168.1.23`).
2. Guests: **Wi-Fi Play** → tap the room under *Rooms nearby*, or type the
   address under *Join by address* → **READY**.
3. Host picks rules (Classic / Indian) and whether empty seats get computer
   players, then **START MATCH**.
4. After the match everyone returns to the room; the host can start again.

## How it works

| Piece | File |
| --- | --- |
| Host: WebSocket server (`dart:io`, port 4040–4049), lobby, seats, relays results | `lib/features/multiplayer/lan/lan_host.dart` |
| Guest: connect, join, automatic reconnect with a secret token | `lib/features/multiplayer/lan/lan_client.dart` |
| Room discovery: UDP broadcast beacon on port 4041 | `lib/features/multiplayer/lan/lan_discovery.dart` |
| Message format, lobby model, address parsing | `lib/features/multiplayer/lan/lan_protocol.dart` |
| `MatchLink` contract, `validateAction` | `lib/features/game/application/match_link.dart` |
| Screens | `lib/features/multiplayer/presentation/lan_screen.dart`, `lan_lobby_screen.dart` |

* **The host is the authority.** Its `GameController` rolls every die and
  runs every move through the shared `RulesEngine`. It sends each result
  (`roll` / `move`, with the state version) to the guests *before*
  animating it.
* **Guests never roll.** Tapping the die sends a request; the host checks
  sender seat, turn, phase, version and move legality (`validateAction`),
  and drops duplicate action ids. A rejected request comes back with the
  authoritative state and the guest resyncs.
* Guests replay the host's results with the same rules engine, so every
  phone animates identical moves. If a guest ever sees an unexpected
  version it asks for a full `sync`.
* **Drop-outs:** a guest who loses connection keeps their seat. After 8 s a
  bot plays for them; the guest's app reconnects automatically for up to
  40 s and takes the seat back. Leaving the match from the menu hands the
  seat to the bot for the rest of the game.
* The host leaving the match returns everyone to the room; closing the room
  sends everyone back to the Wi-Fi Play screen.

## Platform notes

* **Android:** `INTERNET`, `ACCESS_NETWORK_STATE`, `ACCESS_WIFI_STATE` in the
  main manifest. A phone running a hotspot can host.
* **iOS:** `NSLocalNetworkUsageDescription` is set; iOS asks for *Local
  Network* permission the first time. If the first join fails while the
  prompt is open, tap JOIN again. Room *discovery* (UDP broadcast) needs
  Apple's multicast entitlement (`com.apple.developer.networking.multicast`,
  requested from Apple). Without it, iPhones join by typing the address,
  which always works.
* **macOS** (for testing): network client/server entitlements are enabled.

## Tested

`test/network/lan_match_test.dart` runs real WebSockets on 127.0.0.1:
lobby rules (ready gating, room full, late join refused), a full 4-seat
match with host + 2 guests + 1 bot where all devices finish with identical
state and the guests' dice equal the host's, a guest dropping mid-match
(bot covers, reconnect, resync, finish), and rejected out-of-turn/stale
requests. `test/widget/lan_screens_test.dart` covers the two screens at
phone width.

Not yet tried: two physical phones on a real Wi-Fi network / hotspot.
