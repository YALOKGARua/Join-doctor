local JD = _G.JoinDoctor or {}
_G.JoinDoctor = JD

if not (_G.ClientNetworkSession and _G.Hooks) then
	return
end

if JD._patched_client then
	return
end
JD._patched_client = true

if JD.load_settings then
	JD:load_settings()
end
if JD.apply_settings then
	JD:apply_settings()
end

local _orig = ClientNetworkSession._upd_request_join_resend

function ClientNetworkSession:_upd_request_join_resend(wall_time)
	if not self._last_join_request_t then
		return
	end

	local s = JD._settings or {}
	local timeout = ClientNetworkSession.JOIN_REQUEST_TIMEOUT
	if s.enabled and s.join_timeout then
		timeout = tonumber(s.join_timeout) or timeout
	end
	if s.enabled and s.resend_interval then
		ClientNetworkSession.HOST_REQUEST_JOIN_INTERVAL = tonumber(s.resend_interval) or ClientNetworkSession.HOST_REQUEST_JOIN_INTERVAL
	end

	if timeout < wall_time - self._first_join_request_t and self._server_peer and self._cb_find_game then
		self._last_join_request_t = nil
		local cb = self._cb_find_game
		self._cb_find_game = nil
		self:remove_peer(self._server_peer, 1)
		cb("TIMED_OUT")
		return
	end

	if ClientNetworkSession.HOST_REQUEST_JOIN_INTERVAL < wall_time - self._last_join_request_t then
		local account_type = self._local_peer:account_type_str()

		if JD and JD.is_enabled and JD:is_enabled() and JD.set_stage then
			local host_id = self._join_request_params and self._join_request_params.host_rpc and self._join_request_params.host_rpc:ip_at_index(0) or (self._server_peer and self._server_peer:user_id()) or "?"
			JD:set_stage("join_request_resend", tostring(host_id))
		end
		if JD and JD.is_enabled and JD:is_enabled() and JD.log and (JD._settings and JD._settings.verbose) then
			JD._join = JD._join or {}
			local last = JD._join._last_resend_log_t or 0
			if wall_time - last >= 5 then
				JD._join._last_resend_log_t = wall_time
				local elapsed = self._first_join_request_t and (wall_time - self._first_join_request_t) or -1
				JD:log(string.format("resend join/auth | elapsed=%.1fs | has_ticket=%s", elapsed, tostring(self._join_request_params and self._join_request_params.ticket ~= nil)))
			end
		end

		if self._join_request_params and self._join_request_params.ticket then
			self._join_request_params.host_rpc:auth_request_reply(self._join_request_params.ticket)
		elseif account_type == "EPIC" then
			self._join_request_params.host_rpc:request_join_epic(unpack(self._join_request_params.params))
		elseif account_type == "STEAM" then
			self._join_request_params.host_rpc:request_join_steam(unpack(self._join_request_params.params))
		end

		self._last_join_request_t = wall_time
	end
end

Hooks:PostHook(ClientNetworkSession, "on_auth_request_received", "JoinDoctor.Client.AuthReply", function(self, reply, auth_ticket, sender)
	if not (JD and JD.on_join_result and JD:is_enabled()) then
		return
	end
	if JD.set_stage then
		JD:set_stage("auth_reply", tostring(reply))
	end
	if reply == HostNetworkSession.JOIN_REPLY.FAILED_CONNECT then
		JD:on_join_result("FAILED_CONNECT")
	end
end)

Hooks:PostHook(ClientNetworkSession, "request_join_host", "JoinDoctor.Client.RequestJoinHost", function(self, host_rpc, is_invite, result_cb)
	if not (JD and JD.is_enabled and JD:is_enabled()) then
		return
	end

	local host_id = host_rpc and host_rpc:ip_at_index(0) or "no_rpc"

	local backend = "RPC"
	if managers and managers.network and managers.network.matchmake and managers.network.matchmake.game_owner_account_type_str then
		local ok, b = pcall(managers.network.matchmake.game_owner_account_type_str, managers.network.matchmake)
		if ok and b then
			backend = tostring(b)
		end
	end

	local first_t = self._first_join_request_t
	local j = JD._join or {}
	local new_attempt = (not j.active) or (j.session_first_t and first_t and math.abs(first_t - j.session_first_t) > 0.001) or (not j.session_first_t and first_t ~= nil and (j.last_room_id ~= ("host_rpc:" .. tostring(host_id))))

	if JD.mark_join_start and new_attempt then
		JD:mark_join_start("host_rpc:" .. tostring(host_id), is_invite, backend)
	end
	if JD._join then
		JD._join.session_first_t = first_t or JD._join.session_first_t
		JD._join.last_backend = JD._join.last_backend or backend
		JD._join.last_room_id = JD._join.last_room_id or ("host_rpc:" .. tostring(host_id))
	end
	if JD.set_stage then
		JD:set_stage("join_request_sent", host_id)
	end
end)

Hooks:PostHook(ClientNetworkSession, "on_join_request_reply", "JoinDoctor.Client.JoinReply", function(self, reply, my_peer_id, my_character, level_index, difficulty_index, one_down, state_index, server_character, user_id, mission, job_id_index, job_stage, alternative_job_stage, interupt_job_stage_level_index, xuid, sender)
	if JD and JD.is_enabled and JD:is_enabled() and JD.set_stage then
		JD:set_stage("join_reply", tostring(reply))
	end
end)


