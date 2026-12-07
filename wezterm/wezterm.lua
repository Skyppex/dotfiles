function string:starts_with(start)
	-- It does indeed work even though the linter complains
	---@diagnostic disable-next-line: param-type-mismatch
	return self:sub(1, #start) == start
end

local wezterm = require("wezterm")
local sessionizer = require("sessionizer")
wezterm.log_info("Loaded sessionizer")
local background = require("background")
local utils = require("utils")
local colors = require("colors")
local ssh = require("ssh")

local act = wezterm.action

local theme = {
	foreground = colors.primary,
	background = colors.background0,
	cursor_fg = colors.background0,
	cursor_bg = colors.secondary,
	cursor_border = colors.secondary,
	selection_fg = colors.primary,
	selection_bg = colors.background2,
	split = colors.primary,
	ansi = {
		colors.background0,
		colors.red50,
		colors.green50,
		colors.orange50,
		colors.blue50,
		colors.purple50,
		colors.cyan50,
		colors.tertiary,
	},
	brights = {
		colors.background2,
		colors.red50,
		colors.green50,
		colors.yellow50,
		colors.blue50,
		colors.purple50,
		colors.cyan50,
		colors.primary,
	},
	compose_cursor = colors.cyan50,
}

local config = {
	max_fps = 165,
	scrollback_lines = 50000,
	quick_select_alphabet = "hjklyuioasdfqwer",
	audible_bell = "Disabled",
	check_for_updates = false,
	colors = theme,
	enable_tab_bar = false,
	window_decorations = utils.is_linux() and "NONE" or "RESIZE",
	background = background,
	window_padding = {
		left = 2,
		right = 0,
		top = 2,
		bottom = 0,
	},
	inactive_pane_hsb = {
		hue = 1.0,
		saturation = 1.0,
		brightness = 1.0,
	},
	font_size = utils.is_home_laptop_linux() and 19.0 or 10.0,
	launch_menu = {},
	leader = { key = "a", mods = "CTRL" },
	disable_default_key_bindings = true,
	enable_kitty_keyboard = false,
	keys = {
		-- Send "CTRL-A" to the terminal when pressing CTRL-A, CTRL-A
		{ key = "a", mods = "LEADER|CTRL", action = act({ SendString = "\x01" }) },
		{
			key = "w",
			mods = "LEADER|CTRL",
			action = wezterm.action_callback(function(window, pane)
				window:perform_action(act.ActivateTabRelative(1), pane)
				local win = window:mux_window()
				local tabs = win:tabs()

				if #tabs == 1 then
					wezterm.log_info("Creating tab")
					local tab = tabs[1]

					wezterm.log_info("Tab title: " .. tab:get_title())
					wezterm.log_info("Window id : " .. win:window_id())
					wezterm.log_info("Window title : " .. win:get_title())
					wezterm.log_info("Window workspace : " .. win:get_workspace())

					local workspace = win:get_workspace()
					local is_ssh = utils.ends_with(workspace, "_ssh")

					if tab:get_title() == nil or tab:get_title() == "" then
						if is_ssh then
							tab:set_title("ssh")
						else
							tab:set_title("nu")
						end
					end

					wezterm.log_info("Tab " .. tab:get_title())

					local prog_label
					local prog_args
					local remote_cwd
					local cwd

					if tab:get_title() == "nu" then
						wezterm.log_info("creating nvim")
						prog_label = "nvim"
						cwd = pane:get_current_working_dir().file_path

						if utils.is_windows() then
							-- strip trailing + if it exists
							cwd = cwd:gsub("%+$", "")

							wezterm.log_info("wsl_cwd: " .. cwd)
							prog_args = { "wsl", "--shell-type", "login", "--cd", cwd, "nvim" }
						else
							prog_args = { "nvim" }
							cwd = pane:get_current_working_dir().file_path
						end
					elseif tab:get_title() == "ssh" then
						wezterm.log_info("creating nvim_ssh")
						local server = utils.strip_suffix(workspace, "_ssh")
						local local_cwd = pane:get_current_working_dir().file_path:gsub("%+$", "")

						prog_label = "nvim_ssh"
						prog_args = ssh.nvim_ssh_args(server, local_cwd)
						remote_cwd = local_cwd
					elseif tab:get_title() == "nvim_ssh" then
						wezterm.log_info("creating ssh")
						local server = utils.strip_suffix(workspace, "_ssh")
						local local_cwd = wezterm.GLOBAL.ssh_cwd_by_pane[tostring(pane:pane_id())]:gsub("%+$", "")

						prog_label = "ssh"
						prog_args = ssh.nu_ssh_args(server, local_cwd)
						remote_cwd = local_cwd
					else
						wezterm.log_info("creating nu")
						prog_label = "nu"
						cwd = pane:get_current_working_dir().file_path

						if utils.is_windows() then
							if wezterm.GLOBAL.wsl_cwd_by_pane then
								cwd = wezterm.GLOBAL.wsl_cwd_by_pane[tostring(pane:pane_id())]:gsub("%+$", "")
									or pane:get_current_working_dir().file_path
							else
								cwd = pane:get_current_working_dir().file_path
							end

							-- strip trailing + if it exists
							cwd = cwd:gsub("%+$", "")
							wezterm.log_info("cwd-fixed: " .. tostring(cwd))

							prog_args = { "wsl", "--shell-type", "login", "--cd", cwd, "nu" }
						else
							prog_args = { "nu" }
						end
					end

					wezterm.log_info("cwd: " .. tostring(cwd))

					if cwd then
						-- strip trailing + if it exists
						cwd = cwd:gsub("%+$", "")
						wezterm.log_info("cwd-fixed: " .. tostring(cwd))
					end

					if utils.is_windows() then
						window:perform_action(
							act.SpawnCommandInNewTab({
								label = prog_label,
								args = prog_args,
								cwd = cwd,
							}),
							pane
						)
					else
						window:perform_action(
							act.SpawnCommandInNewTab({
								label = prog_label,
								args = prog_args,
								cwd = cwd,
							}),
							pane
						)
					end

					local new_tab = win:tabs()[2]
					new_tab:set_title(prog_label)
					local new_pane_id = new_tab:active_pane():pane_id()
					wezterm.GLOBAL.ssh_cwd_by_pane = wezterm.GLOBAL.ssh_cwd_by_pane or {}
					wezterm.GLOBAL.ssh_cwd_by_pane[tostring(new_pane_id)] = remote_cwd
					wezterm.GLOBAL.wsl_cwd_by_pane = wezterm.GLOBAL.wsl_cwd_by_pane or {}
					wezterm.GLOBAL.wsl_cwd_by_pane[tostring(new_pane_id)] = cwd
				end
			end),
		},
		{ key = " ", mods = "CTRL", action = act({ SendString = "\x00" }) },
		{
			key = ",",
			mods = "CTRL",
			action = wezterm.action_callback(function(window, pane)
				local win = window:mux_window()
				local workspace = win:get_workspace()
				local is_ssh = utils.ends_with(workspace, "_ssh")

				if not is_ssh then
					if utils.is_windows() then
						local cwd

						if wezterm.GLOBAL.wsl_cwd_by_pane then
							cwd = wezterm.GLOBAL.wsl_cwd_by_pane[tostring(pane:pane_id())]
								or pane:get_current_working_dir().file_path
						else
							cwd = pane:get_current_working_dir().file_path
						end

						-- strip trailing + if it exists
						cwd = cwd:gsub("%+$", "")
						wezterm.log_info("cwd-fixed: " .. tostring(cwd))

						local args = { "wsl", "--shell-type", "login", "--cd", cwd, "nu" }

						window:perform_action(
							act.SplitVertical({
								domain = "CurrentPaneDomain",
								args = args,
							}),
							pane
						)
					else
						window:perform_action(
							act.SplitVertical({
								domain = "CurrentPaneDomain",
							}),
							pane
						)
					end
				else
					local server = utils.strip_suffix(workspace, "_ssh")

					window:perform_action(
						act.SplitVertical({
							domain = "CurrentPaneDomain",
							args = ssh.ssh_args(server),
						}),
						pane
					)
				end
			end),
		},
		{
			key = ".",
			mods = "CTRL",
			action = wezterm.action_callback(function(window, pane)
				local win = window:mux_window()
				local workspace = win:get_workspace()
				local is_ssh = utils.ends_with(workspace, "_ssh")

				if not is_ssh then
					if utils.is_windows() then
						local cwd

						if wezterm.GLOBAL.wsl_cwd_by_pane then
							cwd = wezterm.GLOBAL.wsl_cwd_by_pane[tostring(pane:pane_id())]
								or pane:get_current_working_dir().file_path
						else
							cwd = pane:get_current_working_dir().file_path
						end

						-- strip trailing + if it exists
						cwd = cwd:gsub("%+$", "")
						wezterm.log_info("cwd-fixed: " .. tostring(cwd))

						local args = { "wsl", "--shell-type", "login", "--cd", cwd, "nu" }

						window:perform_action(
							act.SplitHorizontal({
								domain = "CurrentPaneDomain",
								args = args,
							}),
							pane
						)
					else
						window:perform_action(
							act.SplitHorizontal({
								domain = "CurrentPaneDomain",
							}),
							pane
						)
					end
				else
					local server = utils.strip_suffix(workspace, "_ssh")

					window:perform_action(
						act.SplitHorizontal({
							domain = "CurrentPaneDomain",
							args = ssh.ssh_args(server),
						}),
						pane
					)
				end
			end),
		},
		{ key = "z", mods = "LEADER|CTRL", action = "TogglePaneZoomState" },
		{ key = "n", mods = "SHIFT|CTRL", action = act.ShowLauncher },
		-- Navigate wezterm panes
		{ key = "h", mods = "ALT", action = act.ActivatePaneDirection("Left") },
		{ key = "j", mods = "ALT", action = act.ActivatePaneDirection("Down") },
		{ key = "k", mods = "ALT", action = act.ActivatePaneDirection("Up") },
		{ key = "l", mods = "ALT", action = act.ActivatePaneDirection("Right") },
		-- Resize wezterm panes
		{ key = "h", mods = "SHIFT|ALT", action = act.AdjustPaneSize({ "Left", 3 }) },
		{ key = "j", mods = "SHIFT|ALT", action = act.AdjustPaneSize({ "Down", 3 }) },
		{ key = "k", mods = "SHIFT|ALT", action = act.AdjustPaneSize({ "Up", 3 }) },
		{ key = "l", mods = "SHIFT|ALT", action = act.AdjustPaneSize({ "Right", 3 }) },
		-- sending +-?_ to neovim
		{ key = "+", mods = "CTRL", action = act.SendString("\x1b[43;5u") }, -- C-+
		{ key = "-", mods = "CTRL", action = act.SendString("\x1b[45;5u") }, -- C--
		{ key = "?", mods = "CTRL", action = act.SendString("\x1b[63;5u") }, -- C-?
		{ key = "_", mods = "CTRL", action = act.SendString("\x1b[95;5u") }, -- C-_
		{
			key = "h",
			mods = "LEADER|CTRL",
			action = act.PaneSelect({
				mode = "SwapWithActive",
			}),
		},
		{ key = "L", mods = "SHIFT|CTRL", action = act.ShowDebugOverlay },
		{ key = "X", mods = "SHIFT|CTRL", action = act({ CloseCurrentTab = { confirm = true } }) },
		{ key = "x", mods = "CTRL", action = act({ CloseCurrentPane = { confirm = true } }) },
		{ key = "x", mods = "LEADER|CTRL", action = act({ SendString = "\x18" }) },
		{ key = "v", mods = "LEADER|CTRL", action = act.PasteFrom("Clipboard") },
		{ key = "c", mods = "LEADER|CTRL", action = act.CopyTo("Clipboard") },
		{ key = "c", mods = "CTRL", action = act.SendString("\x03") },
		{ key = "+", mods = "LEADER|CTRL", action = "IncreaseFontSize" },
		{ key = "-", mods = "LEADER|CTRL", action = "DecreaseFontSize" },
		{ key = "'", mods = "CTRL", action = "ResetFontSize" },
		{ key = "PageUp", mods = "SHIFT|ALT", action = act.ScrollByPage(-0.1) },
		{ key = "PageDown", mods = "SHIFT|ALT", action = act.ScrollByPage(0.1) },
		{ key = "PageUp", mods = "SHIFT", action = act.ScrollByLine(-1) },
		{ key = "PageDown", mods = "SHIFT", action = act.ScrollByLine(1) },
		{ key = "f", mods = "LEADER|CTRL", action = act.SendString("\x06") },
		{ key = "f", mods = "CTRL", action = wezterm.action_callback(sessionizer.toggle) },
		{ key = "g", mods = "CTRL", action = wezterm.action_callback(sessionizer.toggle_ssh) },
		{ key = "n", mods = "CTRL", action = wezterm.action_callback(sessionizer.new) },

		{ key = "i", mods = "LEADER|CTRL", action = act.ActivateCopyMode },
		{
			key = "k",
			mods = "LEADER|SHIFT",
			action = act.QuickSelectArgs({
				label = "open url",
				patterns = {
					"https?://\\S+",
					"github\\.com:.*\\.git",
					'".*/.*"',
					"opencode -s .*",
					"nix log .*",
				},
				action = wezterm.action_callback(function(window, pane)
					local selection = window:get_selection_text_for_pane(pane)

					if selection:starts_with("opencode -s ") or selection:starts_with("nix log ") then
						window:perform_action(act.SendString(selection .. "\n"), pane)
						return
					end

					if selection:starts_with("github.com") then
						selection = selection:gsub("github.com:", "")
						selection = selection:gsub(".git", "")
						selection = "https://github.com/" .. selection
					end

					wezterm.open_with(selection)
				end),
			}),
		},
		{
			key = "/",
			mods = "LEADER|SHIFT",
			action = act.Search({
				Regex = "",
			}),
		},
	},
	key_tables = {
		copy_mode = {
			{ key = "Tab", mods = "NONE", action = act.CopyMode("MoveForwardWord") },
			{
				key = "Tab",
				mods = "SHIFT",
				action = act.CopyMode("MoveBackwardWord"),
			},
			{
				key = "Enter",
				mods = "NONE",
				action = act.CopyMode("MoveToStartOfNextLine"),
			},
			{
				key = "Space",
				mods = "NONE",
				action = act.CopyMode({ SetSelectionMode = "Cell" }),
			},
			{
				key = "$",
				mods = "NONE",
				action = act.CopyMode("MoveToEndOfLineContent"),
			},
			{
				key = "$",
				mods = "SHIFT",
				action = act.CopyMode("MoveToEndOfLineContent"),
			},
			{ key = ",", mods = "NONE", action = act.CopyMode("JumpReverse") },
			{ key = "0", mods = "NONE", action = act.CopyMode("MoveToStartOfLine") },
			{ key = ";", mods = "NONE", action = act.CopyMode("JumpAgain") },
			{
				key = "F",
				mods = "NONE",
				action = act.CopyMode({ JumpBackward = { prev_char = false } }),
			},
			{
				key = "F",
				mods = "SHIFT",
				action = act.CopyMode({ JumpBackward = { prev_char = false } }),
			},
			{
				key = "G",
				mods = "NONE",
				action = act.CopyMode("MoveToScrollbackBottom"),
			},
			{
				key = "G",
				mods = "SHIFT",
				action = act.CopyMode("MoveToScrollbackBottom"),
			},
			{
				key = "M",
				mods = "NONE",
				action = act.CopyMode("MoveToViewportMiddle"),
			},
			{
				key = "M",
				mods = "SHIFT",
				action = act.CopyMode("MoveToViewportMiddle"),
			},
			{
				key = "O",
				mods = "NONE",
				action = act.CopyMode("MoveToSelectionOtherEndHoriz"),
			},
			{
				key = "O",
				mods = "SHIFT",
				action = act.CopyMode("MoveToSelectionOtherEndHoriz"),
			},
			{
				key = "T",
				mods = "NONE",
				action = act.CopyMode({ JumpBackward = { prev_char = true } }),
			},
			{
				key = "T",
				mods = "SHIFT",
				action = act.CopyMode({ JumpBackward = { prev_char = true } }),
			},
			{
				key = "V",
				mods = "NONE",
				action = act.CopyMode({ SetSelectionMode = "Line" }),
			},
			{
				key = "V",
				mods = "SHIFT",
				action = act.CopyMode({ SetSelectionMode = "Line" }),
			},
			{
				key = "^",
				mods = "NONE",
				action = act.CopyMode("MoveToStartOfLineContent"),
			},
			{
				key = "^",
				mods = "SHIFT",
				action = act.CopyMode("MoveToStartOfLineContent"),
			},
			{ key = "b", mods = "NONE", action = act.CopyMode("MoveBackwardWord") },
			{ key = "b", mods = "ALT", action = act.CopyMode("MoveBackwardWord") },
			{ key = "b", mods = "CTRL", action = act.CopyMode("PageUp") },
			{
				key = "c",
				mods = "CTRL",
				action = act.CopyMode("Close"),
			},
			{
				key = "d",
				mods = "CTRL",
				action = act.CopyMode({ MoveByPage = 0.5 }),
			},
			{
				key = "e",
				mods = "NONE",
				action = act.CopyMode("MoveForwardWordEnd"),
			},
			{
				key = "f",
				mods = "NONE",
				action = act.CopyMode({ JumpForward = { prev_char = false } }),
			},
			{ key = "f", mods = "ALT", action = act.CopyMode("MoveForwardWord") },
			{ key = "f", mods = "CTRL", action = act.CopyMode("PageDown") },
			{
				key = "g",
				mods = "NONE",
				action = act.CopyMode("MoveToScrollbackTop"),
			},
			{ key = "h", mods = "NONE", action = act.CopyMode("MoveLeft") },
			{ key = "j", mods = "NONE", action = act.CopyMode("MoveDown") },
			{ key = "k", mods = "NONE", action = act.CopyMode("MoveUp") },
			{ key = "l", mods = "NONE", action = act.CopyMode("MoveRight") },
			{
				key = "m",
				mods = "ALT",
				action = act.CopyMode("MoveToStartOfLineContent"),
			},
			{
				key = "o",
				mods = "NONE",
				action = act.CopyMode("MoveToSelectionOtherEnd"),
			},
			{
				key = "t",
				mods = "NONE",
				action = act.CopyMode({ JumpForward = { prev_char = true } }),
			},
			{
				key = "u",
				mods = "CTRL",
				action = act.CopyMode({ MoveByPage = -0.5 }),
			},
			{
				key = "v",
				mods = "NONE",
				action = act.CopyMode({ SetSelectionMode = "Cell" }),
			},
			{
				key = "v",
				mods = "CTRL",
				action = act.CopyMode({ SetSelectionMode = "Block" }),
			},
			{ key = "w", mods = "NONE", action = act.CopyMode("MoveForwardWord") },
			{
				key = "y",
				mods = "NONE",
				action = act.CopyTo("Clipboard"),
			},
		},
	},
	set_environment_variables = utils.merge_tables({
		DOTNET_ROOT = utils.get_home() .. "/.nix-profile/share/dotnet",
		PATH = utils.get_home() .. "/.dotnet/tools" .. ":" .. utils.get_home() .. "/dev/bin" .. ":" .. os.getenv(
			"PATH"
		) .. ":" .. utils.get_home() .. "/.local/bin",
	}, require("env")),
}

if wezterm.target_triple == "x86_64-pc-windows-msvc" then
	config.front_end = "OpenGL" -- OpenGL doesn't work quite well with RDP.

	wezterm.log_info("starting wsl")
	config.default_prog = { "wsl", "--shell-type", "login", "--cd", "~/.local/share/chezmoi", "nu" }
	table.insert(config.launch_menu, { label = "nu", args = { "wsl", "--shell-type", "login", "nu" } })
	table.insert(config.launch_menu, { label = "powershell", args = { "powershell.exe", "-NoLogo" } })

	-- Find installed visual studio version(s) and add their compilation
	-- environment command prompts to the menu
	for _, vsvers in ipairs(wezterm.glob("Microsoft Visual Studio/20*", "C:/Program Files (x86)")) do
		local year = vsvers:gsub("Microsoft Visual Studio/", "")
		table.insert(config.launch_menu, {
			label = "x64 Native Tools VS " .. year,
			args = {
				"cmd.exe",
				"/k",
				"C:/Program Files (x86)/" .. vsvers .. "/BuildTools/VC/Auxiliary/Build/vcvars64.bat",
			},
		})
	end
else
	config.default_prog = { "nu" }
	config.default_cwd = wezterm.home_dir .. "/.local/share/chezmoi"
	table.insert(config.launch_menu, { label = "nu", args = { "nu" } })
end

sessionizer.create_session_hook()

return config
