local ConfigService = require("api/ConfigService")
local fs = require("nixio.fs")
local json = require("luci.jsonc")

local RUN = "/var/run/netbird/"

local NetBird = ConfigService:new({
	delete = false,
	create = false,
	general_section = "main"
})

local Main = NetBird:section("netbird", "netbird")
Main:make_primary()

local function flag(name)
	local option = Main:option(name)
	function option:validate(value)
		return self.dt:is_bool(value)
	end
end

local function pattern(name, maxlength, check, message)
	local option = Main:option(name)
	option.maxlength = maxlength
	function option:validate(value)
		if value == "" or check(value) then
			return true
		end
		return false, message
	end
	return option
end

flag("enabled")

pattern("management_url", 256, function(v)
	return v:match("^https?://[%w%.%-%[%]:]+/?[%w%.%-_/]*$") ~= nil
end, "Enter an http:// or https:// address.")

pattern("setup_key", 128, function(v)
	return v:match("^[%w%-]+$") ~= nil
end, "A setup key has letters, digits and hyphens only.").sensitive = true

pattern("hostname", 63, function(v)
	return v:match("^%w[%w%-]*$") ~= nil
end, "A hostname has letters, digits and hyphens only.")

pattern("interface_name", 15, function(v)
	return v:match("^%a[%w_%-]*$") ~= nil
end, "Enter a valid interface name.")

pattern("wireguard_port", 5, function(v)
	local port = v:match("^%d+$") and tonumber(v)
	return port and port > 0 and port < 65536
end, "Enter a port from 1 to 65535.")

flag("disable_dns")
flag("disable_client_routes")
flag("disable_server_routes")
flag("disable_firewall")
flag("block_lan_access")
flag("block_inbound")
flag("allow_server_ssh")

local function link(part)
	part = part or {}
	return { connected = part.connected == true, error = part.error or "" }
end

-- GET /api/netbird/status
function NetBird:GET_TYPE_status()
	-- Ask netbird-status, which runs as root, for a new status.json.
	if fs.access(RUN .. "req") then
		fs.writefile(RUN .. "req/status", "1")
	end

	local log = fs.readfile(RUN .. "connect.log") or ""
	local state = (fs.readfile(RUN .. "state") or ""):match("%a+") or ""
	local data = { running = false, state = state, log = log:sub(-3000) }

	if fs.access("/var/run/netbird.sock") then
		local status = json.parse(fs.readfile(RUN .. "status.json") or "")
		if type(status) == "table" then
			data.running = true
			data.status = status.daemonStatus or ""
			data.version = status.daemonVersion or ""
			data.ip = status.netbirdIp or ""
			data.fqdn = status.fqdn or ""
			data.management = link(status.management)
			data.signal = link(status.signal)
			data.peers = {}
			for _, peer in ipairs((status.peers or {}).details or {}) do
				data.peers[#data.peers + 1] = {
					name = peer.fqdn or "",
					ip = peer.netbirdIp or "",
					status = peer.status or "",
					connection = peer.connectionType or "",
					received = peer.transferReceived or 0,
					sent = peer.transferSent or 0
				}
			end
		end
	end

	-- "netbird up" prints the browser login address.
	if state == "connecting" then
		for url in log:gmatch("https?://%S+") do
			if url:match("user_code") or url:match("device") or url:match("activate") or url:match("login") then
				data.login_url = url
				break
			end
		end
	end

	return self:ResponseOK(data)
end

-- POST /api/netbird/actions/logout
-- The service does the logout, because it needs root permissions.
function NetBird:LogoutAction()
	if not fs.access(RUN .. "req") or not fs.writefile(RUN .. "req/logout", "1") then
		self:add_critical_error(100, "Enable NetBird before the logout.", "logout")
		return self:ResponseError()
	end
	os.execute("ubus call rc init '{\"name\":\"netbird\",\"action\":\"restart\"}' >/dev/null 2>&1 &")
	return self:ResponseOK({ response = "Logout started" })
end

NetBird:action("logout", NetBird.LogoutAction)

return NetBird
