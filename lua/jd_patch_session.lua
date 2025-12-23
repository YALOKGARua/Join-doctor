local JD = _G.JoinDoctor or {}
_G.JoinDoctor = JD

if not _G.BaseNetworkSession then
	return
end

if JD._patched_session then
	return
end
JD._patched_session = true

if JD.load_settings then
	JD:load_settings()
end
if JD.apply_settings then
	JD:apply_settings()
end

local s = JD._settings or {}
if s.enabled and s.patch_timeouts then
	BaseNetworkSession.CONNECTION_TIMEOUT = s.conn_timeout or BaseNetworkSession.CONNECTION_TIMEOUT
	BaseNetworkSession.LOADING_CONNECTION_TIMEOUT = s.loading_timeout or BaseNetworkSession.LOADING_CONNECTION_TIMEOUT
end


