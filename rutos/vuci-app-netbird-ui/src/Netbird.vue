<template>
  <tlt-card :title="$t('NetBird status')">
    <table style="width: 100%; text-align: left">
      <tbody>
        <tr v-for="row in rows" :key="row[0]">
          <th style="text-align: left; padding: 4px 12px 4px 0">{{ row[0] }}</th>
          <td style="padding: 4px 12px 4px 0">{{ row[1] }}</td>
        </tr>
      </tbody>
    </table>
    <p v-if="loginUrl" style="margin: 12px 0">
      {{ $t('Open this address to log in:') }}
      <a :href="loginUrl" target="_blank" rel="noopener noreferrer">{{ loginUrl }}</a>
    </p>
    <tlt-button v-if="state.running" :disabled="busy" @click="logout">{{ $t('Log out') }}</tlt-button>
  </tlt-card>

  <vuci-form v-slot="{ uciData }" config="netbird">
    <vuci-named-section
      v-slot="{ s }"
      name="general"
      data-key="netbird"
      :title="$t('NetBird settings')"
      :uci-data="uciData"
      :endpoints="[{ endpoint: 'netbird/config' }]"
    >
      <vuci-form-item-switch :uci-section="s" name="enabled" :label="$t('Enable')" />
      <vuci-form-item-input
        v-for="f in inputs"
        :key="f.name"
        :uci-section="s"
        v-bind="f"
      />
      <vuci-form-item-switch
        v-for="f in flags"
        :key="f.name"
        :uci-section="s"
        v-bind="f"
      />
    </vuci-named-section>
  </vuci-form>

  <tlt-card v-if="state.running" :title="$t('Peers')">
    <table v-if="peers.length" style="width: 100%; text-align: left">
      <thead>
        <tr>
          <th style="text-align: left; padding: 4px 12px 4px 0">{{ $t('Peer') }}</th>
          <th style="text-align: left; padding: 4px 12px 4px 0">{{ $t('IP address') }}</th>
          <th style="text-align: left; padding: 4px 12px 4px 0">{{ $t('Status') }}</th>
          <th style="text-align: left; padding: 4px 12px 4px 0">{{ $t('Connection') }}</th>
          <th style="text-align: left; padding: 4px 12px 4px 0">{{ $t('Received / Sent') }}</th>
        </tr>
      </thead>
      <tbody>
        <tr v-for="p in peers" :key="p.name + p.ip">
          <td style="padding: 4px 12px 4px 0">{{ p.name || '-' }}</td>
          <td style="padding: 4px 12px 4px 0">{{ p.ip || '-' }}</td>
          <td style="padding: 4px 12px 4px 0">{{ p.status || '-' }}</td>
          <td style="padding: 4px 12px 4px 0">{{ p.connection || '-' }}</td>
          <td style="padding: 4px 12px 4px 0">{{ size(p.received) }} / {{ size(p.sent) }}</td>
        </tr>
      </tbody>
    </table>
    <span v-else>{{ $t('No peers') }}</span>
  </tlt-card>

  <tlt-card v-if="state.log" :title="$t('Last connection log')">
    <pre style="white-space: pre-wrap; max-height: 15em; overflow: auto">{{ state.log }}</pre>
  </tlt-card>
</template>

<script>
export default {
  data() {
    const t = text => this.$t(text)
    return {
      state: {},
      busy: false,
      timer: null,
      inputs: [
        { name: 'management_url', label: t('Management URL'), placeholder: 'https://api.netbird.io:443', maxlength: 256 },
        { name: 'setup_key', label: t('Setup key'), help: t('Leave empty to log in with a browser.'), maxlength: 128, password: true },
        { name: 'hostname', label: t('Hostname'), help: t('Leave empty to use the router hostname.'), maxlength: 63 },
        { name: 'interface_name', label: t('Interface name'), placeholder: 'wt0', maxlength: 15 },
        { name: 'wireguard_port', label: t('WireGuard port'), placeholder: '51820', maxlength: 5 }
      ],
      flags: [
        { name: 'disable_dns', label: t('Disable DNS'), help: t('Do not let NetBird change the DNS settings.') },
        { name: 'disable_client_routes', label: t('Disable client routes'), help: t('Do not use routes that other peers offer.') },
        { name: 'disable_server_routes', label: t('Disable server routes'), help: t('Do not route traffic for other peers.') },
        { name: 'disable_firewall', label: t('Disable firewall rules'), help: t('Do not let NetBird add firewall rules.') },
        { name: 'block_lan_access', label: t('Block LAN access'), help: t('Do not let peers reach the LAN through this router.') },
        { name: 'block_inbound', label: t('Block inbound connections'), help: t('Do not accept connections from peers.') },
        { name: 'allow_server_ssh', label: t('Allow NetBird SSH'), help: t('Run the NetBird SSH server on this router.') }
      ]
    }
  },
  computed: {
    peers() {
      // Lua sends an empty list as an object.
      return Array.isArray(this.state.peers) ? this.state.peers : []
    },
    loginUrl() {
      return /^https?:\/\//.test(this.state.login_url || '') ? this.state.login_url : ''
    },
    statusText() {
      const s = this.state
      if (s.status !== 'Connected' && s.state === 'connecting') return this.$t('Connecting')
      return s.status || '-'
    },
    rows() {
      const s = this.state
      if (!s.running) {
        return [[this.$t('Service'), s.state ? this.$t('Starting') : this.$t('Stopped')]]
      }
      return [
        [this.$t('Service'), this.$t('Running')],
        [this.$t('Status'), this.statusText],
        [this.$t('Version'), s.version || '-'],
        [this.$t('NetBird IP'), s.ip || '-'],
        [this.$t('Name'), s.fqdn || '-'],
        [this.$t('Management'), this.link(s.management)],
        [this.$t('Signal'), this.link(s.signal)]
      ]
    }
  },
  mounted() {
    this.poll()
  },
  beforeUnmount() {
    clearTimeout(this.timer)
    this.timer = false
  },
  methods: {
    link(part) {
      if (part && part.connected) return this.$t('Connected')
      return this.$t('Disconnected') + (part && part.error ? ` (${part.error})` : '')
    },
    size(bytes) {
      const units = ['B', 'KiB', 'MiB', 'GiB', 'TiB']
      let value = Number(bytes) || 0
      let i = 0
      while (value >= 1024 && i < units.length - 1) {
        value /= 1024
        i++
      }
      return `${value.toFixed(i ? 1 : 0)} ${units[i]}`
    },
    async refresh() {
      try {
        const res = await this.$axios.get('/api/netbird/status')
        this.state = (res.data && res.data.data) || res.data || {}
      } catch {
        this.state = {}
      }
    },
    async poll() {
      await this.refresh()
      if (this.timer !== false) this.timer = setTimeout(this.poll, 5000)
    },
    async logout() {
      if (!window.confirm(this.$t('Remove this router from the NetBird network?'))) return
      this.busy = true
      try {
        await this.$axios.post('/api/netbird/actions/logout', { data: {} })
        this.$message.success(this.$t('Logout started'))
      } catch {
        this.$message.error(this.$t('Logout failed'))
      } finally {
        this.busy = false
      }
    }
  }
}
</script>
