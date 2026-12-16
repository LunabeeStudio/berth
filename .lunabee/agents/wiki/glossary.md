# Glossary

One word per thing, same word everywhere: UI, code, tasks, PRs, wiki. For whole team — agents read it too.

## Rules

- **One thing, one term.** Thing listed → use its term. Never a word from its `Never` column.
- **Code** = its name in source. New type, file or variable for it → that name. Existing code named otherwise → not renamed unasked.
- **Means** = one line, ≤ 12 words. More → link a wiki page.
- **New thing** → add a row. Agents propose rows, write them only on a yes.
- Short list: what users see or team argues about. Not a dictionary.

## Concepts

Product objects and notions users see: entities, states, roles, plans.

| Term | Never | Code | Means |
|---|---|---|---|
<!-- | Inbox | Mailbox, Messages | `Inbox` | received mail, not archived, all accounts | -->
| Wi-Fi device | wireless device, network device | `isWifi`, `WifiAdb` | phone adb reaches over the network, serial `ip:port` or mDNS name |
| Cloud device | remote device, streamed device | `isCloud` | remote phone reserved with `android device remote`, serial `localhost:<port>` |
| iOS device | Apple device, iDevice | `IOSDevice` | iPhone or iPad berth sees through usbmuxd over USB |
