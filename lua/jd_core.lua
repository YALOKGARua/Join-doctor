if _G.JoinDoctor and _G.JoinDoctor.__alive then
	return
end

local JD = _G.JoinDoctor or {}
_G.JoinDoctor = JD

JD.__alive = true
JD.version = "0.1.0"

JD._settings = JD._settings or {}
local _defaults = {
	enabled = true,
	verbose = true,
	better_errors = true,
	countdown = true,
	join_timeout = 45,
	resend_interval = 2,
	auto_retry = false,
	max_retries = 2,
	retry_delay = 2,
	patch_timeouts = true,
	conn_timeout = 20,
	loading_timeout = 45
}
for k, v in pairs(_defaults) do
	if JD._settings[k] == nil then
		JD._settings[k] = v
	end
end

JD._join = JD._join or {
	active = false,
	start_wall_t = nil,
	session_first_t = nil,
	last_room_id = nil,
	last_is_invite = nil,
	last_backend = nil,
	tries = 0,
	last_res = nil,
	last_reason = nil,
	last_wall_t = 0,
	retry_scheduled = false
}

local function _now_wall()
	local tm = _G.TimerManager and TimerManager:wall()
	if tm and tm.time then
		return tm:time()
	end
	return os.clock()
end

local function _clamp(x, a, b)
	if x == nil then
		return a
	end
	if x < a then
		return a
	end
	if x > b then
		return b
	end
	return x
end

local function _toint(x)
	return type(x) == "number" and math.floor(x + 0.5) or tonumber(x)
end

function JD:_settings_path()
	local base = _G.SavePath or ""
	return base .. "join_doctor.json"
end

function JD:log(msg)
	if not self._settings.verbose then
		return
	end
	local line = "[JoinDoctor] " .. tostring(msg)
	if _G.log then
		log(line)
	elseif _G.BLT and BLT.Log and _G.LogLevel then
		BLT:Log(LogLevel.INFO, line)
	end
end

function JD:load_settings()
	local path = self:_settings_path()
	local f = io.open(path, "r")
	if not f then
		return
	end
	local raw = f:read("*all")
	f:close()
	local ok, data = pcall(json.decode, raw)
	if ok and type(data) == "table" then
		for k, v in pairs(data) do
			if self._settings[k] ~= nil then
				self._settings[k] = v
			end
		end
	end
end

function JD:save_settings()
	local path = self:_settings_path()
	local raw = json.encode(self._settings)
	local f = io.open(path, "w+")
	if not f then
		return
	end
	f:write(raw)
	f:close()
end

function JD:apply_settings()
	local s = self._settings
	s.join_timeout = _clamp(_toint(s.join_timeout) or 45, 15, 120)
	s.resend_interval = _clamp(_toint(s.resend_interval) or 2, 1, 5)
	s.max_retries = _clamp(_toint(s.max_retries) or 2, 0, 5)
	s.retry_delay = _clamp(_toint(s.retry_delay) or 2, 1, 15)
	s.conn_timeout = _clamp(_toint(s.conn_timeout) or 20, 8, 60)
	s.loading_timeout = _clamp(_toint(s.loading_timeout) or 45, 10, 120)

	if _G.BaseNetworkSession and s.patch_timeouts then
		BaseNetworkSession.CONNECTION_TIMEOUT = s.conn_timeout or BaseNetworkSession.CONNECTION_TIMEOUT
		BaseNetworkSession.LOADING_CONNECTION_TIMEOUT = s.loading_timeout or BaseNetworkSession.LOADING_CONNECTION_TIMEOUT
	end
end

function JD:is_enabled()
	return not not (self._settings and self._settings.enabled)
end

function JD:mark_join_start(room_id, is_invite, backend)
	if not self:is_enabled() then
		return
	end
	local j = self._join
	j.active = true
	j.start_wall_t = _now_wall()
	j.session_first_t = nil
	j.last_room_id = room_id
	j.last_is_invite = not not is_invite
	j.last_backend = backend
	j.last_res = nil
	j.last_reason = nil
	j.stage = "handshake"
	j.stage_note = nil
	j.tries = j.tries or 0
	j.retry_scheduled = false
	self:log(string.format("join start backend=%s room=%s invite=%s tries=%s", tostring(backend), tostring(room_id), tostring(is_invite), tostring(j.tries)))
end

function JD:mark_join_end(res, reason)
	local j = self._join
	j.last_res = res
	j.last_reason = reason
	j.last_wall_t = _now_wall()
	if res == "JOINED_LOBBY" or res == "JOINED_GAME" then
		j.active = false
		j.tries = 0
		j.retry_scheduled = false
	end
end

function JD:_format_diag()
	local j = self._join
	local now = _now_wall()
	local elapsed = (j.start_wall_t and now - j.start_wall_t) or 0
	local parts = {}
	parts[#parts + 1] = "res=" .. tostring(j.last_res or "-")
	parts[#parts + 1] = "reason=" .. tostring(j.last_reason or "-")
	parts[#parts + 1] = "stage=" .. tostring(j.stage or "-")
	if j.stage_note then
		parts[#parts + 1] = "note=" .. tostring(j.stage_note)
	end
	parts[#parts + 1] = "elapsed=" .. tostring(math.floor(elapsed + 0.5)) .. "s"
	parts[#parts + 1] = "backend=" .. tostring(j.last_backend or "-")
	parts[#parts + 1] = "room=" .. tostring(j.last_room_id or "-")
	parts[#parts + 1] = "tries=" .. tostring(j.tries or 0)
	parts[#parts + 1] = "timeout=" .. tostring(self._settings.join_timeout) .. "s"
	return table.concat(parts, " | ")
end

function JD:set_stage(stage, note)
	local j = self._join
	j.stage = stage
	j.stage_note = note
end

function JD:show_diag_dialog(title, body)
	if not (managers and managers.system_menu and managers.localization) then
		return
	end
	local dialog_data = {
		title = title or managers.localization:text("jd_diag_title"),
		text = tostring(body or "")
	}
	dialog_data.button_list = {
		{ text = managers.localization:text("jd_diag_ok") }
	}
	managers.system_menu:show(dialog_data)
end

function JD:_attempt_retry()
	if not self:is_enabled() then
		return
	end
	local s = self._settings
	if not s.auto_retry then
		return
	end
	local j = self._join
	if j.retry_scheduled then
		return
	end
	if (j.tries or 0) >= (s.max_retries or 0) then
		return
	end
	if not (j.last_room_id) then
		return
	end
	if not (_G.DelayedCalls and managers and managers.network and managers.network.matchmake) then
		return
	end
	j.retry_scheduled = true
	j.tries = (j.tries or 0) + 1
	local delay = s.retry_delay or 2
	self:log("retry scheduled in " .. tostring(delay) .. "s (try " .. tostring(j.tries) .. ")")
	DelayedCalls:Add("JoinDoctor.Retry", delay, function()
		local mm = managers.network.matchmake
		if not (mm and mm.join_server_with_check) then
			JD:log("retry aborted: no join_server_with_check")
			return
		end
		if managers.system_menu and managers.system_menu.force_close_all then pcall(managers.system_menu.force_close_all, managers.system_menu) end
		if mm.leave_game then pcall(mm.leave_game, mm) end
		if managers.network.voice_chat and managers.network.voice_chat.destroy_voice then pcall(managers.network.voice_chat.destroy_voice, managers.network.voice_chat) end
		if managers.network.queue_stop_network then pcall(managers.network.queue_stop_network, managers.network) end
		if managers.network.stop_network then pcall(managers.network.stop_network, managers.network, true) end
		if managers.network.start_network then pcall(managers.network.start_network, managers.network) end
		JD:mark_join_start(j.last_room_id, j.last_is_invite, j.last_backend)
		pcall(mm.join_server_with_check, mm, j.last_room_id, j.last_is_invite)
	end)
end

function JD:on_join_result(res)
	if not self:is_enabled() then
		return
	end
	res = tostring(res or "")
	if self._join and self._join.last_res == res and _now_wall() - (self._join.last_wall_t or 0) < 0.75 then
		return
	end
	local reason = nil
	if res == "FAILED_CONNECT" then
		reason = "no_reply_or_denied"
	elseif res == "TIMED_OUT" then
		reason = "timed_out"
	elseif res == "WRONG_VERSION" then
		reason = "wrong_version"
	elseif res == "MODS_DISALLOWED" then
		reason = "mods_disallowed"
	elseif res == "HOST_LOADING" then
		reason = "host_loading"
	elseif res == "SHUB_BLOCKED" then
		reason = "blocked"
	elseif res == "SHUB_NOT_FRIEND" then
		reason = "not_friend"
	elseif res == "GAME_FULL" then
		reason = "game_full"
	elseif res == "GAME_STARTED" then
		reason = "game_started"
	elseif res == "AUTH_FAILED" or res == "AUTH_HOST_FAILED" then
		reason = "auth_failed"
	end
	self:mark_join_end(res, reason)
	self:log("join result: " .. self:_format_diag())
	if res == "FAILED_CONNECT" or res == "TIMED_OUT" then
		self:_attempt_retry()
	end
end

function JD:update_menu(t, dt)
	if not (self:is_enabled() and self._settings.countdown) then
		return
	end
	if not (managers and managers.system_menu and managers.localization) then
		return
	end
	local dlg = managers.system_menu:get_dialog("waiting_for_server_response")
	if not dlg then
		return
	end
	local j = self._join
	if not j.active or not j.start_wall_t then
		return
	end
	local remaining = math.max(0, (self._settings.join_timeout or 45) - (_now_wall() - j.start_wall_t))
	local ttl = managers.localization:text("dialog_waiting_for_server_response_title")
	dlg:set_title(utf8.to_upper(ttl .. " (" .. tostring(math.floor(remaining + 0.5)) .. "s)"))
end

if not JD._boot_logged then
	JD._boot_logged = true
	JD:load_settings()
	JD:apply_settings()
	JD:log("loaded v" .. tostring(JD.version))
end

Hooks:Add("MenuUpdate", "JoinDoctor.MenuUpdate", function(t, dt)
	if _G.JoinDoctor and _G.JoinDoctor.update_menu then
		_G.JoinDoctor:update_menu(t, dt)
	end
end)


