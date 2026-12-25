package routing

import (
	"encoding/json"
	"iranvpn.local/core/domain"
	"reflect"
	"strings"
	"testing"
)

func TestRoutingBundleRoundTripAndLegacyClipboard(t *testing.T) {
	rules := []domain.RouteRule{{ID: "one", Enabled: true, Action: Direct, Domains: []string{"example.invalid"}, DestinationPorts: []uint16{443}}, {ID: "two", Action: Block, SourceCIDRs: []string{"192.0.2.0/24"}}}
	raw, err := EncodeBundle(rules)
	if err != nil {
		t.Fatal(err)
	}
	for _, payload := range []string{raw, func() string { b, _ := json.Marshal(rules); return string(b) }()} {
		got, err := DecodeBundle(payload)
		if err != nil || !reflect.DeepEqual(got, rules) {
			t.Fatal("rules/order/enabled did not round trip")
		}
	}
	raw, err = EncodeBundle(nil)
	got, e := DecodeBundle(raw)
	if err != nil || e != nil || got == nil || len(got) != 0 {
		t.Fatal("empty bundle did not round trip")
	}
}
func TestRoutingBundleRejectsAmbiguousUnsupportedAndOversizedInput(t *testing.T) {
	for _, raw := range []string{
		"null", "{}", `{"schema_version":2,"rules":[]}`, `{"schema_version":1,"rules":null}`,
		`{"schema_version":1,"rules":[],"profiles":[]}`,
		`{"schema_version":1,"rules":[{"id":"a","action":"direct","password":"synthetic"}]}`,
		`[{"id":"a","action":"direct"},{"id":"a","action":"block"}]`,
		`[{"id":"a","action":"direct","action":"block"}]`,
		`{"schema_version":1,"schema_version":2,"rules":[]}`,
		`[] []`, strings.Repeat(" ", MaxTransferBytes+1),
		strings.Repeat("[", 34) + strings.Repeat("]", 34),
	} {
		if _, err := DecodeBundle(raw); err == nil {
			t.Fatal("unsafe or unsupported input accepted")
		}
	}
	rules := make([]domain.RouteRule, MaxRules+1)
	if _, err := EncodeBundle(rules); err == nil {
		t.Fatal("rule count limit bypassed")
	}
}

func TestRoutingExportAtByteLimitUsesCompactRoundTrip(t *testing.T) {
	rules := []domain.RouteRule{{ID: "limit", Action: Direct, Domains: []string{""}}}
	empty, _ := json.Marshal(Bundle{1, rules})
	rules[0].Domains[0] = strings.Repeat("x", MaxTransferBytes-len(empty))
	raw, err := EncodeBundle(rules)
	if err != nil || len(raw) != MaxTransferBytes {
		t.Fatal("valid near-limit rules could not export")
	}
	got, err := DecodeBundle(raw)
	if err != nil || !reflect.DeepEqual(got, rules) {
		t.Fatal("near-limit export did not round trip")
	}
}
