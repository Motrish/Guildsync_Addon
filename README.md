# Guildsync Addon v0.1.0

Copy the Guildsync folder into Interface/AddOns. Enable the addon (including outdated addons if needed). Open the native guild calendar and wait for its data, then run /gs sync. This exports and reloads the UI so WoW writes WTF/Account/<account>/SavedVariables/Guildsync.lua.

Commands: /gs export, /gs sync, /gs debug. The debug command prints the first event's API fields. The addon also attempts export on logout.

This is an initial implementation: the Forever client API response shape and TOC interface number must be verified in-game. Participant rosters are not yet exported. Event dates are game-calendar local times, not UTC.

Server: https://github.com/Motrish/Guildsync_Server
Uploader: https://github.com/Motrish/Guildsync_Sync
