# Guildsync Addon v0.2.0

Copy the Guildsync folder into Interface/AddOns. Enable the addon (including outdated addons if needed). Open the native guild calendar and wait for its data, then run /gs sync. This exports and reloads the UI so WoW writes WTF/Account/<account>/SavedVariables/Guildsync.lua.

Commands: /gs export, /gs sync, /gs debug. The debug command prints the first event's API fields. The addon scans each event asynchronously on /gs sync or /gs export. Wait until it finishes; do not interact with the calendar during the scan. Logout saves the last completed scan.

This is an initial implementation: the Forever client API response shape and TOC interface number must be verified in-game. Participant rosters are exported when the client reports a complete invite list. Missing lists are marked incomplete. Event dates are game-calendar local times, not UTC.

Server: https://github.com/Motrish/Guildsync_Server
Uploader: https://github.com/Motrish/Guildsync_Sync
