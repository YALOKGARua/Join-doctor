local JD = _G.JoinDoctor or {}
_G.JoinDoctor = JD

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

local JD_MOD_PATH = ModPath

local function _bool(item)
	return item and item:value() == "on"
end

local function _num(item)
	local v = item and item:value()
	return type(v) == "number" and v or tonumber(v)
end

Hooks:Add("MenuManagerInitialize", "JoinDoctor.Menu.Init", function(menu_manager)
	if JD.load_settings then
		JD:load_settings()
	end
	if JD.apply_settings then
		JD:apply_settings()
	end

	MenuCallbackHandler.jd_toggle_enabled = function(this, item)
		JD._settings.enabled = _bool(item)
		JD:apply_settings()
	end
	MenuCallbackHandler.jd_toggle_verbose = function(this, item)
		JD._settings.verbose = _bool(item)
		JD:apply_settings()
	end
	MenuCallbackHandler.jd_toggle_better_errors = function(this, item)
		JD._settings.better_errors = _bool(item)
		JD:apply_settings()
	end
	MenuCallbackHandler.jd_toggle_countdown = function(this, item)
		JD._settings.countdown = _bool(item)
		JD:apply_settings()
	end
	MenuCallbackHandler.jd_set_join_timeout = function(this, item)
		JD._settings.join_timeout = _num(item) or JD._settings.join_timeout
		JD:apply_settings()
	end
	MenuCallbackHandler.jd_set_resend_interval = function(this, item)
		JD._settings.resend_interval = _num(item) or JD._settings.resend_interval
		JD:apply_settings()
	end
	MenuCallbackHandler.jd_toggle_auto_retry = function(this, item)
		JD._settings.auto_retry = _bool(item)
		JD:apply_settings()
	end
	MenuCallbackHandler.jd_set_max_retries = function(this, item)
		JD._settings.max_retries = _num(item) or JD._settings.max_retries
		JD:apply_settings()
	end
	MenuCallbackHandler.jd_set_retry_delay = function(this, item)
		JD._settings.retry_delay = _num(item) or JD._settings.retry_delay
		JD:apply_settings()
	end
	MenuCallbackHandler.jd_toggle_patch_timeouts = function(this, item)
		JD._settings.patch_timeouts = _bool(item)
		JD:apply_settings()
	end
	MenuCallbackHandler.jd_set_conn_timeout = function(this, item)
		JD._settings.conn_timeout = _num(item) or JD._settings.conn_timeout
		JD:apply_settings()
	end
	MenuCallbackHandler.jd_set_loading_timeout = function(this, item)
		JD._settings.loading_timeout = _num(item) or JD._settings.loading_timeout
		JD:apply_settings()
	end
	MenuCallbackHandler.jd_save = function(this)
		if JD.save_settings then
			JD:save_settings()
		end
	end

	MenuHelper:LoadFromJsonFile(JD_MOD_PATH .. "menu/options.json", JD, JD._settings)
end)


