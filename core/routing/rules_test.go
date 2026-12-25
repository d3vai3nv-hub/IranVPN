package routing

import (
	"iranvpn.local/core/domain"
	"net/netip"
	"testing"
)

func TestOrderedRulesDestinationORAndPortAND(t *testing.T) {
	rules := []Rule{{ID: "custom", Enabled: true, Action: Block, Suffixes: []string{"example.invalid"}, DestinationCIDRs: []string{"203.0.113.0/24"}, DestinationPorts: []uint16{443}},
		{ID: "fallback", Enabled: true, Action: Direct}}
	cases := []struct {
		flow Flow
		want Action
	}{
		{Flow{Domain: "api.example.invalid", DestinationPort: 443}, Block},
		{Flow{Domain: "other.invalid", DestinationIP: netip.MustParseAddr("203.0.113.10"), DestinationPort: 443}, Block},
		{Flow{Domain: "badexample.invalid", DestinationPort: 443}, Direct},
		{Flow{Domain: "example.invalid", DestinationPort: 80}, Direct},
	}
	for _, c := range cases {
		d, e := Evaluate(rules, c.flow, domain.VPN)
		if e != nil || d.Action != c.want {
			t.Fatal("rule precedence or match grouping is wrong")
		}
	}
}
func TestProcessRulesRejectProxyMode(t *testing.T) {
	r := Rule{ID: "app", Enabled: true, Action: Direct, Processes: []string{"browser.exe"}}
	if _, e := Evaluate([]Rule{r}, Flow{Process: "browser.exe"}, domain.SystemProxy); e == nil {
		t.Fatal("process routing was silently accepted in proxy mode")
	}
	d, e := Evaluate([]Rule{r}, Flow{Process: "BROWSER.EXE"}, domain.VPN)
	if e != nil || d.Action != Direct {
		t.Fatal("Windows process comparison should ignore case")
	}
}
func TestInvalidRulesAndDefault(t *testing.T) {
	for _, r := range []Rule{{ID: "bad", Action: Block, Regexes: []string{"["}}, {ID: "bad", Action: Block, DestinationCIDRs: []string{"bad"}}, {ID: "bad", Action: Action("unknown")}} {
		if r.Validate(domain.VPN) == nil {
			t.Fatal("invalid rule was accepted")
		}
	}
	d, e := Evaluate(nil, Flow{}, domain.VPN)
	if e != nil || d.Action != Proxy {
		t.Fatal("unmatched flow must use proxy")
	}
}
