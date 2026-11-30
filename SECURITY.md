# Security

LootChecker is an interface addon that only **reads** loot chat messages (and the client's loot history, if present) to find out what each player rolled. It does not use the network, does not send chat or addon messages to other players (the optional chat warning is only visible to you), and only stores its options in `LootCheckerDB`.

Only download the addon from this repository's [Releases](../../releases) page. Every Release includes a `.sha256` file to check that the zip has not been modified.

If you find a security problem, report it privately via **Security → Report a vulnerability** in this repository instead of opening a public issue.
