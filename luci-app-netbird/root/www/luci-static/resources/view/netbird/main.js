'use strict';
'require view';
'require form';
'require fs';
'require ui';
'require uci';
'require poll';

var HELPER = '/usr/libexec/netbird-luci';
var queue = Promise.resolve();

function call(action) {
	return fs.exec(HELPER, [ action ]).then(function(res) {
		if (res.code !== 0)
			throw new Error((res.stderr || res.stdout || _('Exit code %d').format(res.code)).trim());
		return res.stdout || '';
	});
}

function getState() {
	return Promise.all([
		L.resolveDefault(call('info'), '{}'),
		L.resolveDefault(call('log'), '')
	]).then(function(r) {
		var info;
		try { info = JSON.parse(r[0]); } catch (e) { info = {}; }
		return { info: info, log: r[1] };
	});
}

function row(label, value) {
	return E('tr', { 'class': 'tr' }, [
		E('td', { 'class': 'td left', 'width': '33%' }, [ label ]),
		E('td', { 'class': 'td left' }, [ value ])
	]);
}

function link(state) {
	return state && state.connected
		? _('Connected')
		: _('Disconnected') + (state && state.error ? ' (' + state.error + ')' : '');
}

function renderPeers(peers) {
	var details = (peers && peers.details) || [];
	if (!details.length)
		return E('em', {}, [ _('No peers') ]);

	return E('table', { 'class': 'table' }, [
		E('tr', { 'class': 'tr table-titles' }, [
			E('th', { 'class': 'th' }, [ _('Peer') ]),
			E('th', { 'class': 'th' }, [ _('IP address') ]),
			E('th', { 'class': 'th' }, [ _('Status') ]),
			E('th', { 'class': 'th' }, [ _('Connection') ]),
			E('th', { 'class': 'th' }, [ _('Received / Sent') ])
		])
	].concat(details.map(function(p) {
		return E('tr', { 'class': 'tr' }, [
			E('td', { 'class': 'td' }, [ p.fqdn || '-' ]),
			E('td', { 'class': 'td' }, [ p.netbirdIp || '-' ]),
			E('td', { 'class': 'td' }, [ p.status || '-' ]),
			E('td', { 'class': 'td' }, [ p.connectionType || '-' ]),
			E('td', { 'class': 'td' }, [ '%1024mB / %1024mB'.format(p.transferReceived || 0, p.transferSent || 0) ])
		]);
	})));
}

function renderStatus(state) {
	var info = state.info, st = info.status || {}, out = [], url;

	out.push(E('table', { 'class': 'table' }, [
		row(_('Service'), (info.running ? _('Running') : _('Stopped')) + ', ' +
			(info.enabled ? _('starts at boot') : _('does not start at boot'))),
		row(_('Status'), info.connecting ? _('Connecting') : (st.daemonStatus || '-')),
		row(_('Version'), st.daemonVersion || '-'),
		row(_('NetBird IP'), st.netbirdIp || '-'),
		row(_('Name'), st.fqdn || '-'),
		row(_('Management'), info.status ? link(st.management) : '-'),
		row(_('Signal'), info.status ? link(st.signal) : '-'),
		row(_('WireGuard'), st.netbirdIp ? (st.usesKernelInterface ? _('Kernel') : _('Userspace')) : '-')
	]));

	/* "netbird up" prints the SSO login address. */
	url = info.connecting ? (state.log.match(/https?:\/\/\S+/g) || []).filter(function(u) {
		return /user_code|device|activate|login|auth/i.test(u);
	})[0] : null;
	if (url)
		out.push(E('div', { 'class': 'alert-message notice' }, [
			_('Open this address to log in:'), ' ',
			E('a', { 'href': url, 'target': '_blank', 'rel': 'noreferrer noopener' }, [ url ])
		]));

	if (st.peers)
		out.push(E('h3', {}, [ _('Peers') + ' (%d/%d)'.format(st.peers.connected || 0, st.peers.total || 0) ]),
			renderPeers(st.peers));

	if (state.log.trim())
		out.push(E('h3', {}, [ _('Last connection log') ]),
			E('pre', { 'style': 'white-space:pre-wrap;max-height:15em;overflow:auto' }, [ state.log ]));

	return out;
}

return view.extend({
	load: function() {
		return Promise.all([ getState(), uci.load('netbird') ]);
	},

	refresh: function() {
		return getState().then(function(state) {
			var node = document.getElementById('netbird-status');
			if (node)
				L.dom.content(node, renderStatus(state));
		});
	},

	button: function(label, style, action, message) {
		var self = this;
		return E('button', {
			'class': 'btn cbi-button cbi-button-' + style,
			'click': ui.createHandlerFn(this, function() {
				if (message && !confirm(message))
					return;
				/* Run one action at a time, in the order of the clicks. */
				queue = queue.then(function() {
					return call(action);
				}).catch(function(e) {
					ui.addNotification(null, E('p', {}, [ e.message ]), 'error');
				}).then(function() { return self.refresh(); });
				return queue;
			})
		}, [ label ]);
	},

	render: function(data) {
		var m, s, o, self = this;

		m = new form.Map('netbird', _('NetBird'),
			_('NetBird connects this router to a private WireGuard-based mesh network.'));

		s = m.section(form.NamedSection, 'main', 'netbird', _('Settings'),
			_('Save and apply the settings. Then select Connect to use them.'));
		s.addremove = false;
		s.tab('general', _('General'));
		s.tab('advanced', _('Advanced'));

		o = s.taboption('general', form.Value, 'management_url', _('Management URL'));
		o.placeholder = 'https://api.netbird.io:443';
		o.validate = function(section_id, value) {
			return !value || /^https?:\/\/[^\s\/]+/.test(value) || _('Enter an http:// or https:// address');
		};

		o = s.taboption('general', form.Value, 'setup_key', _('Setup key'),
			_('Leave empty to log in with a browser.'));
		o.password = true;

		o = s.taboption('general', form.Value, 'hostname', _('Hostname'),
			_('Leave empty to use the router hostname.'));
		o.datatype = 'hostname';

		o = s.taboption('advanced', form.Value, 'interface_name', _('Interface name'));
		o.placeholder = 'wt0';
		o.validate = function(section_id, value) {
			return !value || /^[A-Za-z0-9_.-]{1,15}$/.test(value) || _('Enter a valid interface name');
		};

		o = s.taboption('advanced', form.Value, 'wireguard_port', _('WireGuard port'));
		o.datatype = 'port';
		o.placeholder = '51820';

		[
			[ 'disable_dns', _('Disable DNS'), _('Do not let NetBird change the DNS settings.') ],
			[ 'disable_client_routes', _('Disable client routes'), _('Do not use routes that other peers offer.') ],
			[ 'disable_server_routes', _('Disable server routes'), _('Do not route traffic for other peers.') ],
			[ 'disable_firewall', _('Disable firewall rules'), _('Do not let NetBird add firewall rules.') ],
			[ 'block_lan_access', _('Block LAN access'), _('Do not let peers reach the LAN through this router.') ],
			[ 'block_inbound', _('Block inbound connections'), _('Do not accept connections from peers.') ],
			[ 'allow_server_ssh', _('Allow NetBird SSH'), _('Run the NetBird SSH server on this router.') ]
		].forEach(function(f) {
			o = s.taboption('advanced', form.Flag, f[0], f[1], f[2]);
			o.default = '0';
			o.rmempty = false;
		});

		poll.add(function() { return self.refresh(); }, 5);

		return m.render().then(function(node) {
			node.insertBefore(E('div', { 'class': 'cbi-section' }, [
				E('h3', {}, [ _('Status') ]),
				E('div', { 'id': 'netbird-status' }, renderStatus(data[0])),
				E('div', { 'style': 'margin-top:1em' }, [
					self.button(_('Connect'), 'apply', 'connect'), ' ',
					self.button(_('Disconnect'), 'reset', 'disconnect'), ' ',
					self.button(_('Log out'), 'negative', 'logout',
						_('Remove this router from the NetBird network?')), ' ',
					self.button(_('Enable service'), 'apply', 'service_start'), ' ',
					self.button(_('Disable service'), 'negative', 'service_stop')
				])
			]), node.querySelector('.cbi-section'));
			return node;
		});
	}
});
