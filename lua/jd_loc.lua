Hooks:Add("LocalizationManagerPostInit", "JoinDoctor.Localization", function(loc)
	loc:add_localized_strings({
		jd_options_title = "Join Doctor",
		jd_options_desc = "Diagnostics and stability tweaks for joining lobbies.",
		jd_diag_title = "Join Doctor",
		jd_diag_ok = "OK"
	})
end)