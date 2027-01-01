-- English strings: the base catalog. Other locales would override keys and fall back to these.
local _, ns = ...

local L = setmetatable({}, {
    -- A missing key shows the key itself rather than erroring.
    __index = function(_, key) return key end,
})
ns.L = L

L.TITLE = "Revenge"
L.PREFIX = "|cffff8c6eRevenge|r"

-- Tooltip
L.YOU = "You"
L.YOU_LOWER = "you"            -- in "Wanted by you" and "Gorvak has killed you, Mira"
L.MORE = "+%d more"
L.NAME_LEVEL = "%s (%s)"       -- a player and their level: "Gorvak Ashmane (60)"
L.LEVEL_HIDDEN = "??"          -- as the game shows an enemy's level when it's far above yours
L.WANTED_BY = "Wanted by %s"
L.LIST_AND = ", "
L.AGO_MINUTES = "%dm ago"
L.AGO_HOURS = "%dh ago"
L.AGO_DAYS = "%dd ago"
L.UNKNOWN_ZONE = "Unknown zone"

-- Dishonorable kills: by someone 10 or more levels above their victim
L.DISHONORABLE_KILL = "Dishonorable kill"                -- on one kill
L.DISHONORABLE_KILLS_ONE = "1 dishonorable kill"         -- a tooltip's own line
L.DISHONORABLE_KILLS_MANY = "%d dishonorable kills"
L.DISHONORABLE_COUNT = "%d dishonorable"                 -- after "(3) You, Mira, Tavish"

-- Settings
L.SETTING_EXPIRY = "Show kills for"
L.SETTING_EXPIRY_TOOLTIP = "How long a kill stays on tooltips, nameplates, alerts and the map. Wanted players never expire."
L.DAYS_ONE = "1 day"
L.DAYS_MANY = "%d days"
L.SETTING_MODIFIER = "Tooltip details while holding"
L.SETTING_MODIFIER_TOOLTIP = "Hold this key while hovering a recorded enemy to list each recent kill."
L.MODIFIER_SHIFT = "Shift"
L.MODIFIER_CTRL = "Ctrl"
L.MODIFIER_ALT = "Alt"
L.MODIFIER_OFF = "Off (never)"
L.SETTINGS_UNAVAILABLE = "The game's settings panel isn't available, so Revenge's options can't be shown. Your saved settings are kept."
L.CANNOT_OPEN_IN_COMBAT = "Can't open settings during combat."
L.SECTION_KILLS = "Kills"
L.SECTION_SHARING = "Sharing"
L.SETTING_SHARE_GUILD = "Share with my guild"
L.SETTING_SHARE_GUILD_TOOLTIP = "Guildmates who run Revenge see your recent deaths, the players you've marked Wanted, and when you get revenge on a recent killer. You see theirs either way."
L.SETTING_SHARE_FRIENDS = "Share with in-game friends"
L.SETTING_SHARE_FRIENDS_TOOLTIP = "In-game friends who run Revenge see your recent deaths, the players you've marked Wanted, and when you get revenge on a recent killer. You see theirs either way."
L.SETTING_SHARE_BNET = "Share with Battle.net friends"
L.SETTING_SHARE_BNET_TOOLTIP = "Battle.net friends playing WoW: Forever who run Revenge see your recent deaths, the players you've marked Wanted, and when you get revenge on a recent killer. You see theirs either way."
L.SETTING_NAMEPLATES = "Skull beside recent killers' nameplates"
L.SETTING_NAMEPLATES_TOOLTIP = "A small skull beside the nameplate of anyone with a recent kill on you, a friend or a guildmate, or Wanted. The nameplate itself is left alone."
L.SETTING_MAP_PINS = "Show kills on the world map"
L.SETTING_MAP_PINS_TOOLTIP = "A skull where each recent death happened: yours, friends' and guildmates'. Hover for who and when; right-click to dismiss a kill."
L.SETTING_DISHONORABLE = "Mark dishonorable kills"
L.SETTING_DISHONORABLE_TOOLTIP = "A kill is dishonorable when the killer was 10 or more levels above the victim. Whoever did that gets a red skull and crossbones in place of the usual skull, and the number of those kills on tooltips, in alerts and in the list."
L.SECTION_ALERTS = "Alerts"
L.SETTING_ALERT_NEARBY = "When a recent killer comes into view"
L.SETTING_ALERT_NEARBY_TOOLTIP = "When a recent killer or a Wanted player shows up on a nameplate, as your target or under the mouse. At most once every 5 minutes per player, and the players who just killed you wait until you're alive again."
L.SETTING_ALERT_KILLED = "When an enemy kills a friend or guildmate"
L.SETTING_ALERT_KILLED_TOOLTIP = "As soon as their death is shared, wherever it happened in the open world. Once per death."
L.SETTING_ALERT_REVENGE = "When someone gets revenge on a recent killer"
L.SETTING_ALERT_REVENGE_TOOLTIP = "When you, a friend or a guildmate running Revenge kills an enemy who recently killed one of you, with who that enemy has killed. Whoever lands the killing blow in the open world gets the credit. Once per player and enemy, until that enemy kills one of you again."
L.SETTING_ALERT_POPUP = "Show alerts as a small popup (silent, fades quickly)"
L.SETTING_ALERT_POPUP_TOOLTIP = "Near the top of the screen, with no sound or screen effects. It fades after about 4 seconds, or at once when clicked."
L.SETTING_ALERT_CHAT = "Show alerts in chat"
L.SETTING_ALERT_CHAT_TOOLTIP = "A line in your chat window. Your own deaths to enemy players show here only: one line naming them all, with no popup or sound."
L.SETTING_ALERT_SOUND = "Sound when a killer comes into view"
L.SETTING_ALERT_SOUND_TOOLTIP = "A short sound with the chat line for a killer nearby."

L.SECTION_OTHERS = "Other addons"
L.SETTING_OTHERS = "Use data from other addons"
L.SETTING_OTHERS_TOOLTIP = "Deaths and wanted players that guildmates and friends share through other PvP addons count here too, and so does your own copy of those addons' lists. Switching this off hides at once what only they reported; their support stops loading after /reload."
L.SETTING_OTHER_REVENGEBOOK_TOOLTIP = "Guildmates' deaths and wanted players from Revenge Book's guild messages, and the books in your own Revenge Book."
L.SETTING_OTHER_GRUDGEKEEPER_TOOLTIP = "Guildmates' deaths and kill orders from Grudgekeeper's guild messages. An open kill order shows as wanted by whoever posted it."
L.SETTING_OTHER_HEADHUNTER_TOOLTIP = "Deaths that guildmates and friends in your group report through HeadHunter, and HeadHunter's own records while it's loaded."
L.SETTING_OTHER_KILLONSIGHT_TOOLTIP = "The players on your Kill on Sight list, as wanted by whoever added them."
L.OTHERS_HEADER = "Data from other addons:"
L.OTHERS_OFF = "Not in use: \"Use data from other addons\" is off."
L.OTHERS_MODULE_WAITING = "Starting shortly."
L.OTHERS_MODULE_OFF = "Not loaded this session. It loads when you switch it on, or after /reload."
L.OTHERS_MODULE_MISSING = "Not installed: the RevengeTracker_OtherAddons folder is missing. Reinstall Revenge to get it."
L.OTHERS_MODULE_DISABLED = "Turned off in the game's AddOns list (Revenge: other addons)."
L.OTHERS_MODULE_FAILED = "Couldn't load. Revenge works the same without it."
L.OTHERS_LISTENING = "%s: listening"
L.OTHERS_READING = "%s: reading its saved data"
L.OTHERS_PAUSED = "%s: paused: the other addon may have changed. It tries again next session."
L.OTHERS_ADAPTER_OFF = "%s: switched off"
L.OTHERS_ABSENT = "%s: not loaded"
L.OTHERS_WATCHING = "%s: using its list"
L.OTHERS_REPORTS = " · %d this session"
L.OTHERS_NOW_ON = "Using data from other addons."
L.OTHERS_NOW_OFF = "Not using data from other addons. What only they reported is hidden now, and their support won't load after /reload."
L.VIA = "via %s"

L.SECTION_TROUBLESHOOTING = "Troubleshooting"
L.SETTING_LOG = "Keep a diagnostic log"
L.SETTING_LOG_TOOLTIP = "Saves a short line for each death, share, alert, nameplate skull, map pin and other addon's report, so a problem can be looked at later. Nothing is shown in chat or sent to anyone. Keeps the newest 2,000 lines."
L.LOG_ON = "Diagnostic log on: Revenge saves a short line for each event, to look at later. Nothing is shown or sent."
L.LOG_OFF = "Diagnostic log off. The lines saved so far stay until /revenge log clear."
L.LOG_CLEARED = "Diagnostic log cleared."
L.LOG_STATUS = "Diagnostic log: %s, %d lines saved."
L.LOG_STATE_ON = "on"
L.LOG_STATE_OFF = "off"

-- Recent killers list (settings)
L.LIST_HEADER = "Recent killers"
L.LIST_TITLE = "Recent killers (%d)"
L.LIST_EMPTY = "No recent killers. Kills older than %s drop off by themselves."
L.ADD_LABEL = "Add by name"
L.ADD_PLACEHOLDER = "First Last"
L.ADD_BUTTON = "Add"
L.REMOVE_BUTTON = "Remove"
L.REMOVED = "Removed %s."
L.WHO_LEVEL_CLASS = "Level %s %s"
L.WHO_LEVEL = "Level %s"
L.WHO_UNSEEN = "Not seen yet"
L.ADD_EMPTY = "Type a player's name first."
L.ADD_INVALID = "That isn't a player name: use letters and spaces only."
L.ADD_NEED_FULL = "Type the player's first and last name."
L.ADD_SELF = "That's you."
L.ADD_SAME_FACTION = "%s is on your own faction."
L.ADD_ALREADY = "%s is already wanted by you."
L.ADD_DONE = "%s is now wanted by you."
L.ADD_FAILED = "Couldn't add that player. Try again in a moment."

-- Alerts
L.ALERT_NEARBY = "%s is nearby"                          -- popup title
L.ALERT_NEARBY_CHAT = "%s is nearby: %s."
L.ALERT_KILLED = "%s was killed by %s"                    -- popup title; the zone goes below
L.ALERT_KILLED_CHAT = "%s was killed by %s."
L.ALERT_KILLED_CHAT_ZONE = "%s was killed by %s in %s."
L.ALERT_YOU_KILLED_CHAT = "You were killed by %s."         -- your own death: chat only
L.ALERT_YOU_KILLED_CHAT_ZONE = "You were killed by %s in %s."
L.ALERT_REVENGE = "%s got revenge on %s!"                 -- popup title: who killed whom ("You got revenge on ...")
L.ALERT_REVENGE_DETAIL = "%s has killed %s"               -- below it: "Gorvak has killed you, Mira, +1 more"
L.ALERT_REVENGE_CHAT = "%s got revenge on %s! %s."        -- the last is ALERT_REVENGE_DETAIL
L.ALERT_TEST = " (test)"
L.ALERT_MAP_LINK = "Show on map"                         -- the link after the killed chat line
L.ALERT_MAP_TITLE = "Where %s died"                      -- TomTom's name for the waypoint

-- Map pins
L.PIN_KILLED_BY = "Killed by %s"
L.PIN_DISMISS_HINT = "Right-click to dismiss"
L.PIN_DISMISS = "Dismiss kill"
L.PIN_CANCEL = "Cancel"

-- Slash command
L.HELP_HEADER = "Revenge commands:"
L.HELP_OPEN = "/revenge - open the settings"
L.HELP_ADD = "/revenge add First Last - mark a player Wanted by you"
L.HELP_TEST = "/revenge test - record a test kill on you by your current target (a player)"
L.HELP_TEST_SHARE = "/revenge test share - the same, and send it to guildmates running Revenge, to try sharing"
L.HELP_TEST_CLEAR = "/revenge test clear - remove all test kills, including ones guildmates sent, and the demo"
L.HELP_DEMO = "/revenge demo - stage every screenshot on your target (a player), here only: their kills on you and two made-up players, a Wanted mark, a death alert, a revenge alert and map skulls"
L.HELP_DEMO_CLEAR = "/revenge demo clear - remove the demo"
L.HELP_OTHERS = "/revenge others [on|off] - what other addons' data Revenge is using, or switch it on or off"
L.HELP_LOG = "/revenge log [on|off|clear] - keep a diagnostic log to look at later, or show whether it's on"
L.HELP_DEBUG = "/revenge debug - turn the debug log in chat on or off"
L.TEST_NEED_PLAYER = "Target a player first."
L.TEST_ADDED = "Added a test kill on you by %s."
L.TEST_ADDED_SHARED = "Added a test kill on you by %s, and sent it to guildmates running Revenge."
L.TEST_ADDED_NOT_SHARED = "Added a test kill on you by %s, but didn't send it: you're not in a guild, or guild sharing is off."
L.TEST_CLEARED = "Removed %d test kills."
L.DEMO_NEED_PLAYER = "Target another player first."
L.DEMO_STAGED = "Demo staged on %s, for screenshots. Nothing is shared. /revenge demo clear removes it."
L.DEMO_NO_POSITION = "Your position can't be read here, so the map has no demo skulls."
L.DEMO_FAILED = "Couldn't stage the demo. Try again in a moment."
L.DEMO_CLEARED = "Removed the demo."
L.DEMO_NONE = "There's no demo to remove."
L.DEBUG_ON = "Debug log on."
L.DEBUG_OFF = "Debug log off."
