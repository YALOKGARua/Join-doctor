local JD = _G.JoinDoctor or {}
_G.JoinDoctor = JD

if not (_G.MenuManager and managers and managers.localization and managers.system_menu) then
	return
end

if JD._patched_dialogs then
	return
end
JD._patched_dialogs = true

local function _diag()
	if JD and JD._format_diag then
		return JD:_format_diag()
	end
	return ""
end

local function _append(text)
	if not (JD and JD._settings and JD._settings.better_errors) then
		return text
	end
	return tostring(text or "") .. "\n\n" .. tostring(_diag())
end

local _orig_failed = MenuManager.show_failed_joining_dialog
function MenuManager:show_failed_joining_dialog()
	if JD and JD.is_enabled and JD:is_enabled() and JD._settings and JD._settings.better_errors then
		local dialog_data = {
			title = managers.localization:text("dialog_error_title"),
			text = _append(managers.localization:text("dialog_err_failed_joining_lobby"))
		}
		dialog_data.button_list = { { text = managers.localization:text("dialog_ok") } }
		managers.system_menu:show(dialog_data)
		return
	end
	return _orig_failed(self)
end

local _orig_to = MenuManager.show_request_timed_out_dialog
function MenuManager:show_request_timed_out_dialog()
	if JD and JD.is_enabled and JD:is_enabled() and JD._settings and JD._settings.better_errors then
		local dialog_data = {
			title = managers.localization:text("dialog_request_timed_out_title"),
			text = _append(managers.localization:text("dialog_request_timed_out_message"))
		}
		dialog_data.button_list = { { text = managers.localization:text("dialog_ok") } }
		managers.system_menu:show(dialog_data)
		return
	end
	return _orig_to(self)
end

local _orig_wait = MenuManager.show_waiting_for_server_response
function MenuManager:show_waiting_for_server_response(params)
	if JD and JD.is_enabled and JD:is_enabled() and JD._settings and (JD._settings.countdown or JD._settings.better_errors) then
		local timeout = tonumber(JD._settings.join_timeout) or 45
		local extra = ""
		if JD._settings.better_errors then
			extra = "\n\n" .. tostring(_diag())
		else
			extra = "\n\n" .. "Timeout: " .. tostring(timeout) .. "s"
		end
		local dialog_data = {
			title = managers.localization:text("dialog_waiting_for_server_response_title"),
			text = managers.localization:text("dialog_wait") .. extra,
			id = "waiting_for_server_response",
			indicator = true
		}
		local cancel_button = {
			text = managers.localization:text("dialog_cancel"),
			callback_func = params and params.cancel_func
		}
		dialog_data.button_list = { cancel_button }
		managers.system_menu:show(dialog_data)
		return
	end
	return _orig_wait(self, params)
end


