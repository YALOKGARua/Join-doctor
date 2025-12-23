local JD = _G.JoinDoctor or {}
_G.JoinDoctor = JD

if not _G.NetworkManager then
	return
end

if JD._patched_nm then
	return
end
JD._patched_nm = true

if JD.load_settings then
	JD:load_settings()
end
if JD.apply_settings then
	JD:apply_settings()
end

local _orig = NetworkManager.join_game_at_host_rpc

function NetworkManager:join_game_at_host_rpc(host_rpc, is_invite, result_cb)
	if JD and JD.is_enabled and JD:is_enabled() then
		local host_id = host_rpc and host_rpc:ip_at_index(0) or "no_rpc"
		if JD.set_stage then
			JD:set_stage("join_game_at_host_rpc", host_id)
		end
		if JD.mark_join_start and JD._join and not JD._join.start_wall_t then
			JD:mark_join_start("host_rpc:" .. tostring(host_id), is_invite, "RPC")
			if JD.set_stage then
				JD:set_stage("join_game_at_host_rpc", host_id)
			end
		else
			if JD._join then
				JD._join.last_is_invite = JD._join.last_is_invite or not not is_invite
				JD._join.last_room_id = JD._join.last_room_id or ("host_rpc:" .. tostring(host_id))
				JD._join.last_backend = JD._join.last_backend or "RPC"
			end
		end
	end
	if JD and JD.is_enabled and JD:is_enabled() and type(result_cb) == "function" then
		local wrapped = function(...)
			local res = select(1, ...)
			if JD.on_join_result then
				pcall(JD.on_join_result, JD, res)
			end
			return result_cb(...)
		end
		return _orig(self, host_rpc, is_invite, wrapped)
	end
	return _orig(self, host_rpc, is_invite, result_cb)
end


