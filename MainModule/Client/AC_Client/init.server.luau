-- OspryOS Anticheat Client --

--[[
	OspryOS Anticheat - A simple and lightweight Anticheat System
    Copyright (C) 2026 Alexkist (https://github.com/Alexkist)

    This program is free software: you can redistribute it and/or modify
    it under the terms of the GNU Affero General Public License as
    published by the Free Software Foundation, either version 3 of the
    License, or (at your option) any later version.

    This program is distributed in the hope that it will be useful,
    but WITHOUT ANY WARRANTY; without even the implied warranty of
    MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
    GNU Affero General Public License for more details.

    You should have received a copy of the GNU Affero General Public License
    along with this program.  If not, see <https://www.gnu.org/licenses/>.
]]

--// locals
--// Services
const RS = game:GetService("ReplicatedStorage")
const Players = game:GetService("Players")

--// ReplicatedStorage
const RemotesModule = RS:WaitForChild("OspryAC_Remotes")

--// Remotes
const Remotes = require(RemotesModule)

--// Client Table
local Client = {
	--// Essentials
	Plr = Players.LocalPlayer,
	Remotes = Remotes,

	--// Client Data
	Config = {
		NoclipDetection = false,
		BtoolsDetection = false,
		GuiDetection = false,
		DexDetection = false,

		DebugMode = false,
	},
	Data = {
		NoclipConfig = {},
		WhitelistedGuis = {},
	},
	Token = nil,

	--// Misc
	Deb = {
		Announcement = false,
		Warning = false,
	},
	Logs = {
		Reg = {},
		Debug = {},
	},
	Loaded = false,
}

--// Modules
Client.Detections = require(script:WaitForChild("Detections"))(Client)
Client.calls = require(script:WaitForChild("calls"))(Client)
task.spawn(function() Client.Gui = require(script:WaitForChild("Gui"))(Client) end) -- Made this Thread so it does not yield Detections and Calls :P

--// Loading Order for Modules
Client.ModuleLoad_Order = table.freeze({
	Client.Detections,
})

--// Prints
function Client:debug(...)
	table.insert(Client.Logs.Debug, select(2, pcall(table.concat, {"[Debug]: ", ...})))
	if not Client.Config.DebugMode then return end
	warn("[OspryAC Client] Debug:", ...)
end

--// Logging
function Client:log(Prefix : string, ...)
	table.insert(
		Client.Logs.Reg,
		select(2, pcall(table.concat, {`[{Prefix}]: ` or "", ...}))
	)
end
function Client:logwarn(Prefix : string, ...)
	table.insert(
		Client.Logs.Reg,
		select(2, pcall(table.concat, {`[{Prefix}] WARNING: ` or "WARNING: ", ...}))
	)
end



-- Client functions --

--// Sends a Punish request to the Server
function Client:Punish(Detection : string, Reason : string, ModMessage : string)
	Client.calls.Send_Punish(Detection, Reason, ModMessage)
end



-- Client Startup --

--// Hide Remotes
-- RemotesModule.Parent = nil -- Removed for now due to unexpected behavior.

--// Initialize
Client.calls.Init()
Client.calls.Send("Init_Client")