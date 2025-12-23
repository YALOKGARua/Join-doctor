local JD = _G.JoinDoctor or {}
_G.JoinDoctor = JD

if JD._patched_mm then
	return
end
JD._patched_mm = true

if JD.load_settings then
	JD:load_settings()
end
if JD.apply_settings then
	JD:apply_settings()
end

local function _backend()
	if _G.SystemInfo and SystemInfo.distribution then
		local d = SystemInfo:distribution()
		if d then
			return tostring(d)
		end
	end
	return "unknown"
end

local function _patch_join(cls, tag)
	if not cls or cls.__jd_patched then
		return
	end
	cls.__jd_patched = true
	local orig = cls.join_server
	if type(orig) ~= "function" then
		return
	end
	function cls:join_server(room_id, skip_showing_dialog, quickplay, is_invite, ...)
		if JD and JD.mark_join_start and JD:is_enabled() then
			JD:mark_join_start(room_id, is_invite, tag or _backend())
			if JD.set_stage then
				JD:set_stage("matchmaking_join_server", tostring(room_id))
			end
		end
		return orig(self, room_id, skip_showing_dialog, quickplay, is_invite, ...)
	end
end

_patch_join(_G.NetworkMatchMaking, "GENERIC")
_patch_join(_G.NetworkMatchMakingSTEAM, "STEAM")
_patch_join(_G.NetworkMatchMakingEPIC, "EPIC")

local function _patch_join_with_check(cls, tag)
	if not cls or cls.__jd_patched_with_check then
		return
	end
	if type(cls.join_server_with_check) ~= "function" then
		return
	end
	cls.__jd_patched_with_check = true
	local orig = cls.join_server_with_check
	function cls:join_server_with_check(room_id, is_invite, ...)
		if JD and JD.mark_join_start and JD:is_enabled() then
			JD:mark_join_start(room_id, is_invite, tag or _backend())
			if JD.set_stage then
				JD:set_stage("matchmaking_join_server_with_check", tostring(room_id))
			end
		end
		return orig(self, room_id, is_invite, ...)
	end
end

_patch_join_with_check(_G.NetworkMatchMaking, "GENERIC")
_patch_join_with_check(_G.NetworkMatchMakingSTEAM, "STEAM")
_patch_join_with_check(_G.NetworkMatchMakingEPIC, "EPIC")


