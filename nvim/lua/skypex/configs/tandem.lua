local tandem = require("tandem")
local utils = require("skypex.utils")
local colors = require("skypex.colors")

local M = {}

M.modes = {
	manual = {
		name = "manual",
		color = colors.quaternary,
		edit = "suggest",
		write = "suggest",
		delete = "suggest",
		bash = "ask",
		other = "ask",
	},
	auto_perms = {
		name = "auto perms",
		color = colors.green50,
		edit = "suggest",
		write = "suggest",
		delete = "suggest",
		bash = "allow",
		other = "allow",
	},
	auto = {
		name = "auto",
		color = colors.yellow50,
		edit = "allow",
		write = "allow",
		delete = "allow",
		bash = "allow",
		other = "allow",
	},
}

tandem.setup({
	mode_order = { "manual", "auto_perms", "auto" },
	modes = M.modes,
	provider = function()
		if utils.is_home_computer_linux() then
			return "codex"
		end

		return "claude"
	end,
	providers = {
		claude = {
			cmd = { "nix", "shell", "--impure", "nixpkgs#claude-code", "--command", "claude" },
			env = { NIXPKGS_ALLOW_UNFREE = "1" },
			args = {},
			-- Claude must never write to disk on its own; tandem's MCP tools replace
			-- these, and Read is replaced so Claude sees its own pending edits.
			disallowed_tools = { "Read", "Edit", "Write", "MultiEdit", "NotebookEdit" },
		},
		codex = {
			cmd = "codex",
			args = {},
			env = {},
			sandbox = "read-only",
			approval_policy = "on-request",
		},
	},
	chat = {
		width = 80,
		height = 40,
		input_height = 5,
		split = function()
			local aspect_ratio = utils.get_screen_aspect_ratio()
			local split = aspect_ratio > 1.0 and "right" or "below"
			return split
		end,
	},
	review = {
		inline_diff = true,
	},
	list = {
		height = 10,
	},
	peek = {
		follow = true,
	},
	on_permission = function(request) -- { id, tool, input, summary, description?, subagent }
		vim.notify("Claude waits: " .. request.summary, vim.log.levels.WARN)
	end,
	always_write = utils.table_append(require("tandem.config").defaults.always_write, {
		function()
			return vim.fn.getcwd() .. "/.crypt"
		end,
	}),
	diagnostics = {
		ignore = { "proof" },
	},
})

local map = utils.map

-- sessions and chat
map("nx", "<leader>ta", tandem.ask, "ask ai")
map("nx", "<leader>tc", function()
	tandem.chat.toggle({ focus = "input" })
end, "toggle chat dock")
map("nx", "<leader>tq", tandem.interrupt, "interrupt claude")
map("nx", "<leader>tY", tandem.permission.permit, "permit permission request")
map("nx", "<leader>tN", tandem.permission.deny, "deny permission request")
map("nx", "<leader>ts", tandem.session.resume, "resume session")
map("nx", "<leader>tS", tandem.session.new, "new session")
map("nx", "<leader>td", tandem.answer.dismiss, "dismiss inline answer")
map("nx", "<leader>tD", tandem.answer.clear, "dismiss all inline answers")
map("nx", "<leader>tQ", tandem.quickfix.replace, "replace quickfix list")

-- review mode and hunks
map("nx", "<leader>tr", tandem.review.toggle_global, "toggle review mode")
map("nx", "<leader>tm", tandem.mode.cycle, "cycle mode")
map("nx", "<leader>tf", tandem.hunk.toggle, "toggle old/new suggestion")
map("nx", "<leader>ty", tandem.hunk.approve, "approve suggestion")
map("nx", "<leader>tn", tandem.hunk.reject, "reject suggestion")
map("nx", "<leader>tp", tandem.hunk.peek, "peek at suggestion")
map("nx", "<leader>tl", tandem.list.toggle, "toggle change list")

-- buffers matching these are never chosen as the window to open suggestions in
local useless_filetypes = {
	"tandem-suggestions",
	"qf",
	"help",
	"oil",
	"neo-tree",
	"NvimTree",
	"TelescopePrompt",
	"lazy",
	"mason",
}

local useless_name_patterns = {
	"^tandem://",
	"^diffview://",
	"^kulala://",
}

local function is_useful_win(win)
	if not vim.api.nvim_win_is_valid(win) or vim.api.nvim_win_get_config(win).relative ~= "" then
		return false
	end

	local buf = vim.api.nvim_win_get_buf(win)

	if vim.tbl_contains(useless_filetypes, vim.bo[buf].filetype) then
		return false
	end

	local name = vim.api.nvim_buf_get_name(buf)

	for _, pattern in ipairs(useless_name_patterns) do
		if name:match(pattern) then
			return false
		end
	end

	return true
end

local last_useful_win = nil

vim.api.nvim_create_autocmd({ "BufEnter", "WinEnter", "FileType" }, {
	callback = function()
		local win = vim.api.nvim_get_current_win()

		if is_useful_win(win) then
			last_useful_win = win
		end
	end,
})

-- tandem opens suggestions in the current window, so move to a useful one first
local function focus_useful_win()
	local current = vim.api.nvim_get_current_win()

	if is_useful_win(current) then
		return
	end

	if last_useful_win and is_useful_win(last_useful_win) then
		vim.api.nvim_set_current_win(last_useful_win)
		return
	end

	for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
		if is_useful_win(win) then
			vim.api.nvim_set_current_win(win)
			return
		end
	end
end

map("nx", "æt", function()
	focus_useful_win()
	tandem.list.next()
	tandem.review.set_global(true)
	vim.api.nvim_command("normal! zz")
end, "goto next change")

map("nx", "åt", function()
	focus_useful_win()
	tandem.list.prev()
	tandem.review.set_global(true)
	vim.api.nvim_command("normal! zz")
end, "goto previous change")

vim.api.nvim_create_autocmd({ "FileType", "BufEnter" }, {
	pattern = "*",
	callback = function(ev)
		local buf = ev.buf
		local name = vim.api.nvim_buf_get_name(buf)

		if name ~= "tandem://chat" then
			return
		end

		map("n", "<c-s>", ":w<cr>", "write", nil, buf)
		map("n", "<c-q>", function()
			tandem.quickfix.replace({ nearest = true })
		end, "replace quickfix list with nearest proposal", nil, buf)

		map("n", "gd", function()
			local loc = tandem.chat.change_location()

			if not loc then
				return
			end

			focus_useful_win()
			tandem.change.focus(loc.index, loc.offset)
		end, nil, buf)

		map("n", "K", tandem.chat.open_bash, "inspect stdout of bash command", nil, buf)
		map("n", "L", tandem.bash.toggle_stdio, "switch between stdout and stderr", nil, buf)
	end,
})

vim.api.nvim_create_autocmd({ "FileType", "BufEnter" }, {
	pattern = "*",
	callback = function(ev)
		local buf = ev.buf
		local name = vim.api.nvim_buf_get_name(buf)

		if name ~= "tandem://input" then
			return
		end

		map("n", "<c-s>", ":w<cr>", "write", nil, buf)
		map("n", "<c-q>", tandem.quickfix.replace, "replace quickfix list", nil, buf)
	end,
})

vim.api.nvim_create_autocmd({ "FileType", "BufEnter" }, {
	pattern = "*",
	callback = function(ev)
		local buf = ev.buf

		local name = vim.api.nvim_buf_get_name(buf)

		if name ~= "tandem://suggestions" then
			return
		end

		map("n", "<CR>", tandem.list.jump, "jump to suggestion", nil, buf)
		map("n", "<leader>ty", tandem.list.approve_all, "approve all suggestions", nil, buf)
		map("n", "<leader>tn", tandem.list.reject_all, "reject all suggestions", nil, buf)
	end,
})

vim.api.nvim_create_autocmd({ "FileType", "BufEnter" }, {
	pattern = "*",
	callback = function(ev)
		local buf = ev.buf
		local name = vim.api.nvim_buf_get_name(buf)

		if name ~= "tandem://peek" then
			return
		end

		map("n", "q", function()
			vim.api.nvim_win_close(vim.api.nvim_get_current_win(), true)
		end, "close window", nil, buf)
	end,
})

local line ---@type integer?

map("n", "åq", function()
	vim.cmd("cprev")
	tandem.quickfix.hide_inline()
	tandem.quickfix.show_inline({ nearest = true })
	vim.cmd("normal! zz")
	line = vim.fn.line(".")
end, "previous qf list item with tandem preview")

map("n", "æq", function()
	vim.cmd("cnext")
	tandem.quickfix.hide_inline()
	tandem.quickfix.show_inline({ nearest = true })
	vim.cmd("normal! zz")
	line = vim.fn.line(".")
end, "next qf list item with tandem preview")

vim.api.nvim_create_autocmd("CursorMoved", {
	callback = function()
		if line and vim.fn.line(".") ~= line then
			tandem.quickfix.hide_inline()
			line = nil
		end
	end,
})

for _, v in ipairs({ "stdout", "stderr" }) do
	vim.api.nvim_create_autocmd({ "FileType", "BufEnter" }, {
		pattern = "*",
		callback = function(ev)
			local buf = ev.buf
			local name = vim.api.nvim_buf_get_name(buf)

			if name ~= "tandem://" .. v then
				return
			end

			map("n", "q", function()
				vim.api.nvim_win_close(vim.api.nvim_get_current_win(), true)
			end, "close window", nil, buf)

			map("n", "L", tandem.bash.toggle_stdio, "switch between stdout and stderr", nil, buf)
		end,
	})
end

vim.api.nvim_create_autocmd("User", {
	pattern = "TandemSuggestionsEmptied",
	callback = function()
		tandem.review.set(false)
	end,
})

return M
