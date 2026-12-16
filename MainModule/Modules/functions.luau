-- OspryOS Anticheat functions --

--// locals
--// Services
local Players = game:GetService("Players")
local GroupService = game:GetService("GroupService")



--// Anticheat Framework
return function (OspryAC)
	--// OspryAC
	local Config = OspryAC.Config
	local Data = OspryAC.Data
	
	local Punishments = Config.Punishments
	local Behavior = Config.Behavior
	
	--// Exported functions
	return {
		--// Initiates the functions module
		Init = function()
			--// Connection for the Anticheat to initialize its Client features
			Players.PlayerAdded:Connect(function(Plr : Player)
				OspryAC:debug("Player joined,", Plr.Name)
				
				--// locals
				local PlayerGui = Plr:WaitForChild("PlayerGui")
				
				-- // Gui Data
				local GuiData = {
					--// KickAnnounce Gui Data
					KickAnnounce = {
						Enabled = Config.Behavior.AnnounceKicks,
						Gui = OspryAC.Client.Guis:WaitForChild("KickAnnounce"),
						Final = "__OspryAC_KickAnnounce",
					},

					--// WarningPopup Gui Data
					WarningPopup = {
						Enabled = true, -- You cannot toggle Warnings anymore, so this is how I solved it.
						Gui = OspryAC.Client.Guis:WaitForChild("WarningPopup"),
						Final = "__OsprAC_WarnGui",
					},
				}
				
				--// Clone Guis into PlayerGui
				for Gui, data in pairs(GuiData) do
					if not data.Enabled then continue end
					
					--// Clone to PlayerGui
					local Clone = data.Gui:Clone()
					Clone.Name = data.Final
					Clone.Parent = PlayerGui
					
					--// Complete
					OspryAC:debug(`Cloned "{Clone.Name}" into`, PlayerGui:GetFullName())
				end
				
				OspryAC:debug(`Waiting for the Client of {Plr.Name}...`)
				
				local Waiting = true
				local LoopRunning = true
				local avgping, minping, maxping = 0, 0, 0

				task.spawn(function()
					local entries = {}
					local UpdateRate = 1
					local Accumulated = UpdateRate

					--This while loop will not "block" the code execution
					while Waiting do
						if Accumulated >= UpdateRate then
							Accumulated -= UpdateRate
							--Update logic
							local Ping = Plr:GetNetworkPing()
							if Ping < 0 then continue end

							table.insert(entries, Ping)
						end

						Accumulated += task.wait()
					end

					avgping, minping, maxping = 0, math.huge, -math.huge

					for _, v in entries do
						if v < minping then minping = v end
						if v > maxping then maxping = v end
						avgping += v
					end
					
					if #entries > 0 then
						avgping /= #entries
					end

					LoopRunning = false
				end)

				--// Final Client check
				local Client_Loaded = OspryAC.calls.Is_ClientLoaded(Plr)
				Waiting = false --We set this to false before any returns so we dont waste resources

				if not Plr.Parent then return end

				if not Client_Loaded then
					while LoopRunning do task.wait() end --wait for ping values to not be nil

					local pingformat = "%.2f"

					--// Punish
					OspryAC.functions.Punish(
						"Load_Timeout", Plr,
						"Client has timed out while loading",
						`Network Ping:\n\tAvg: {pingformat:format(avgping)}\n\tMin: {pingformat:format(minping)}\n\tMax: {pingformat:format(maxping)}`
					)
				end
				
				--// Complete
				OspryAC:debug(`{Plr.Name}'s Client has {Client_Loaded and `loaded, initialization complete.` or `failed to load, initialization incomplete.`}`)
			end)
			
			--// Connection for the Anticheat to cleanup Player Data as soon as the Player leaves
			Players.PlayerRemoving:Connect(function(Plr : Player)
				OspryAC:debug("Player leaving,", Plr.Name)
				
				--// locals
				local Token = OspryAC.tokens.Get(Plr)
				local Called_Tokens = Data.System.Called_Tokens
				
				local hasCalledToken = table.find(
					Called_Tokens,
					Plr.UserId
				)
				
				--// Clear Data Tables
				Data.System.Client_Stats[Plr.UserId] = nil
				OspryAC.Server_Module.Leave_Cleanup(Plr)
				OspryAC.tokens.Delete(Plr)
				
				--// Clear Token if present
				if Token then
					--// Check if Strict Tokens is active, and clear User from Table
					if hasCalledToken then
						for i, v in pairs(Called_Tokens) do
							if v == Plr.UserId then
								table.remove(Called_Tokens, i)
								break
							end
						end
					end
				end
				OspryAC:debug(Data.System)
				
				--// Cleanup Complete
				OspryAC:debug(`Cleanup completetd, {Plr.Name}`)
			end)
			
			OspryAC:debug("functions initialized.")
		end,
		
		--// Checks all the Anticheat's Whitelists if a Player is on them
		CheckWhitelists = function(Plr : Player)
			--// locals
			local AdonisAPI = _G.Adonis
			-- local ArclightAPI = _G.Arclight -- Support for an Adonis fork, coming soon.
			
			local WhitelistConfig = Config.Whitelists
			
			--// Check _G.Adonis
			if WhitelistConfig.AdonisWhitelist and AdonisAPI then
				--// Check if _G.Adonis is reachable
				-- Should prevent the Script hard crashing if the _G API is disabled
				-- Also, why is this a thing?
				local success, result = pcall(function()
					return AdonisAPI.GetLevel(Plr)
				end)
				
				--// Check Response
				if not success then
					OspryAC:warn(`Failed to reach _G.Adonis!`)
					OspryAC:warn(`{result}`)
					
				else
					--// Check if Result is over Minimum Level
					if result >= WhitelistConfig.Min_Level then return true end
				end
				
			elseif WhitelistConfig.AdonisWhitelist and not AdonisAPI then
				OspryAC:warn(`_G.Adonis was not found, is Adonis running?`)
			end
			
			--// Check Player Whitelist
			if table.find(WhitelistConfig.Players, Plr.Name) or table.find(WhitelistConfig.Players, Plr.UserId) then
				return true
			end
			
			--// Check Group Rank in Whitelisted Groups
			for groupID, minRank in pairs(WhitelistConfig.Groups) do
				--// Get Roles
				local success, result = pcall(function()
					return GroupService:GetRolesInGroupAsync(Plr.UserId, groupID)
				end)
				print(result)
				
				--// Check response
				if success and result then
					if result.IsMember then
						--// Group Roles
						local Roles = result.Roles
						local Ranks = {}
						
						--// Search for Highest Rank
						for _, Role in  Roles do
							Ranks[Role.Rank] = Role.Name
						end
						OspryAC:debug(Ranks)
						
						--// Final result
						-- Pretty sure there is an easier way to do this, but this is temporary code anyways.
						-- As long as it works, I'll be happy -Alex
						local Highest = table.maxn(Ranks)
						
						--// Check rank
						if Highest >= minRank then return true end
					end
				else
					--// Log
					OspryAC:warn(`Failed to check Group Roles for {Plr.Name} in Group {groupID}`)
				end
			end
			
			--// User is not Whitelist, so this will return false.
			-- Also acts as a failsafe incase all checks fail.
			return false
		end,
		
		--// Announces if a User is kicked to all Players currently in-game
		AnnounceToClients = function(KickedPlr : Player, Reason : string)
			if not Config.Behavior.AnnounceKicks then return end
			
			--// Send to Clients
			OspryAC.calls.SendAll(
				"DisplayGui", "Announce",
				if Config.Behavior.ShowKickReason
					then Reason
					else "User has been kicked for Exploiting",
				KickedPlr
			)
		end,
		
		--// Notifies a Player about a Warning
		NotifyWarning = function(Plr : Player, Reason : string, displayOverride : boolean)
			if not Config.Behavior.Warnings then return end
			
			--// locals
			local showReason = displayOverride == true
			
			--// Send to Client
			OspryAC.calls.Send(
				Plr, "DisplayGui", "Warning",
				if showReason
					then Reason
					else "A Detection has been tripped."
			)
		end,
		
		
		
		--// Punishes a Player based on the Detection tripped
		Punish = function(Detection : string, Plr : Player, Reason : string, ModMessage : string)
			--// locals
			local isWhitelisted = OspryAC.functions.CheckWhitelists(Plr)
			local Punishment = typeof(Detection) == "string" and Punishments[Detection] or Punishments["Unknown"]
			local Type = Punishment:lower()
			
			local showReason = table.find(Config.Behavior.AlwaysShowReason, Detection) and true or Config.Behavior.ShowKickReason
			
			--// Debug stuff
			OspryAC:debug(
				`Got punish request for {Plr.Name}`
				..`\nDetection: {Detection}`
				..`\nReason shown to User: {showReason}`
				..`\nType: {Type}`
			)
			if isWhitelisted then
				OspryAC:debug(`{Plr.Name} is whitelisted, player will not be punished.`)
				return
			end
			
			--// Check Punishment Type
			if Type == "kick" then
				OspryAC.functions.Kick(Plr, Reason, ModMessage, showReason)
				
			elseif Type == "warn" then
				OspryAC.functions.Warn(Plr, Reason, ModMessage, showReason)
			
			elseif Type == "ban" then
				OspryAC.functions.Ban(Plr, Reason, ModMessage, showReason)
				
			elseif Type == "log" then
				OspryAC.HTTP.SendLog(
					{title = "Player", log = `{Plr.Name} ({Plr.UserId})`},
					{title = "Reason", log = Reason},
					{title = "Moderator Message", log = ModMessage}
				)
				
			else
				OspryAC:warn(`The Server recieved an invalid Punishment type while trying to process the Punishment of {Plr.Name}.`)
				OspryAC:warn(`Supported Types are, "kick", "warn", "ban" and "log".`)
			end
		end,
		
		--// Kicks a Player from the Game
		Kick = function(Plr : Player, Reason : string, ModMessage : string, DisplayReason : boolean)
			if not Plr then return end
			
			--// locals
			local isWhitelisted = OspryAC.functions.CheckWhitelists(Plr)
			local showReason = DisplayReason == true
			if isWhitelisted then return end
			
			--// Send to Webhook and Announce
			OspryAC.HTTP.SendKick(Plr, Reason, ModMessage)
			OspryAC.functions.AnnounceToClients(Plr, Reason)
			
			--// Check for DebugMode
			if Config.Development.DebugMode then
				-- Do I even need to explain this?
				OspryAC:debug(
					`Punishment results for kick:`
					.. `\n{Plr.Name}`
					.. `\n{Reason}`
					.. `\n{ModMessage}`
				)
				return
			end
			
			--// Get out.
			Plr:Kick(
				"[OspryOS Anticheat]"
				.."\nYou have been presumed to be Exploiting"
				..if showReason then `\n\n{Reason}` else ""
			)
		end,
		
		--// Bans a Player using Roblox's Ban API
		Ban = function(Plr : Player, Reason : string, ModMessage : string, DisplayReason : boolean)
			--// Attempt to Ban User
			local success, result = pcall(function()
				return Players:BanAsync({
					UserIds = {Plr.UserId},
					ApplyToUniverse = true,
					Duration = Behavior.Ban_Duration,
					DisplayReason = string.format(Behavior.Ban_Reason, if DisplayReason then Reason else ""),
					PrivateReason = `Banned by Anticheat, {ModMessage}`,
					ExcludeAltAccounts = Behavior.Exclude_Alts,
				})
			end)
			
			--// Check Response
			if not success then
				OspryAC:warn(`Failed to Ban {Plr.Name} ({Plr.UserId}), falling back...`)
				OspryAC:warn(result)
				
				--// Kick
				OspryAC.functions.Kick(Plr, Reason, `{ModMessage}, failed to Ban player: {result}`, DisplayReason)
				return
			end
			
			--// Send to Webhook
			OspryAC.HTTP.SendBan(Plr, Reason, ModMessage)
			OspryAC:debug(`Banned {Plr.Name} ({Plr.UserId}).`)
		end,
		
		--// Issues a Warning to a Player
		-- The "DisplayReason" boolean will Override Behavior.ShowKickReason for this a warning.
		Warn = function(Plr : Player, Reason : string, ModMessage : string, DisplayReason : boolean)
			if not Plr then return end
			
			--// locals
			local isWhitelisted = OspryAC.functions.CheckWhitelists(Plr)
			local currentWarns = Data.System.Warnings[Plr.UserId] or 0
			if isWhitelisted then return end
			
			--// Check if User has exceeded the Maximum Warnings set
			-- Back to lobby!
			if currentWarns >= Config.Behavior.Max_Warns then
				OspryAC.functions.Kick(
					Plr,
					"You have exceeded the Maximum Warnings set.",
					`Player has exceeded the Maximum Warnings set ({Config.Behavior.Max_Warns} Warnings)`,
					true
				)
				return
			end
			
			--// Add a Warning
			Data.System.Warnings[Plr.UserId] = currentWarns +1
			OspryAC:debug(`{Plr.Name}: {Data.System.Warnings[Plr.UserId]}/{Config.Behavior.Max_Warns}`)

			--// Send to Webhook and Notify
			OspryAC.HTTP.SendWarn(Plr, Reason, ModMessage)
			OspryAC.functions.NotifyWarning(Plr, Reason, DisplayReason)

			--// Prints
			OspryAC:debug(`{Plr.Name} has been issued a Warning.`)
		end,
	}
end