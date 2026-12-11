# Guildwatch Addon v0.3.0

Copy Guildsync into Interface/AddOns or install it using the Guildwatch Windows client. Enable the addon in WoW Forever.

Automatic scans run after login, every five minutes and after supported calendar change notifications. They defer while in combat or while the visible calendar is in use. The addon stores its latest completed snapshot in SavedVariables. WoW flushes that data only when logging out, exiting or manually reloading the UI. Ordinary zone or instance loading screens do not normally flush SavedVariables. No automatic reload is performed. Automatic scans are silent, including failed or incomplete scans. Explicit manual commands still show diagnostic messages.

Commands:
- /gs sync or /gs export: manually scan the calendar, then use /reload or log out to write the export.
- /gs auto on and /gs auto off: toggle background scanning.
- /gs debug: inspect the calendar API.

An incomplete or empty automatic scan retains the previous snapshot to avoid accidental data loss; an intentionally empty calendar currently requires a manual scan. The background scan behavior and actual Forever invite status values require in-game testing. The uploader uses https://guildsync.motrish.de.

Ginvite integration is handled separately by the desktop client; the addon does not depend on Ginvite.

Source: https://github.com/Motrish/Guildwatch_Sync and https://github.com/Motrish/Guildwatch_Server

## Rebranding
The visible addon name is Guildwatch. Commands `/guildwatch` and `/gw` are available in addition to the existing `/guildsync` and `/gs`. The Guildsync installation folder, TOC/Lua filenames, GuildsyncDB SavedVariables and ZIP asset remain unchanged to preserve installed data and compatibility with existing clients.
