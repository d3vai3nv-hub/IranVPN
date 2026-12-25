// Package routing evaluates ordered rules. It does not install OS routes.
package routing

import (
	"errors"
	"iranvpn.local/core/domain"
	"net/netip"
	"regexp"
	"strings"
)

type Action = domain.RouteAction

const (
	Proxy  Action = "proxy"
	Direct Action = "direct"
	Block  Action = "block"
)

type Rule struct {
	ID               string   `json:"id"`
	Enabled          bool     `json:"enabled"`
	Action           Action   `json:"action"`
	Domains          []string `json:"domains,omitempty"`
	Suffixes         []string `json:"suffixes,omitempty"`
	Keywords         []string `json:"keywords,omitempty"`
	Regexes          []string `json:"regexes,omitempty"`
	DestinationCIDRs []string `json:"destination_cidrs,omitempty"`
	SourceCIDRs      []string `json:"source_cidrs,omitempty"`
	Processes        []string `json:"processes,omitempty"`
	ProcessPaths     []string `json:"process_paths,omitempty"`
	DestinationPorts []uint16 `json:"destination_ports,omitempty"`
	SourcePorts      []uint16 `json:"source_ports,omitempty"`
	Networks         []string `json:"networks,omitempty"`
	Protocols        []string `json:"protocols,omitempty"`
}
type Flow struct {
	Domain, Process, ProcessPath, Network, Protocol string
	DestinationIP, SourceIP                         netip.Addr
	DestinationPort, SourcePort                     uint16
}
type Decision struct {
	Action Action `json:"action"`
	RuleID string `json:"rule_id"`
}

func (r Rule) Validate(mode domain.Mode) error {
	if r.ID == "" {
		return errors.New("rule identifier is required")
	}
	if r.Action != Proxy && r.Action != Direct && r.Action != Block {
		return errors.New("invalid rule action")
	}
	if (len(r.Processes) > 0 || len(r.ProcessPaths) > 0) && mode != domain.VPN {
		return errors.New("process rules require VPN mode")
	}
	for _, pattern := range r.Regexes {
		if _, e := regexp.Compile(pattern); e != nil {
			return errors.New("invalid domain regular expression")
		}
	}
	for _, cidr := range append(append([]string{}, r.DestinationCIDRs...), r.SourceCIDRs...) {
		if _, e := netip.ParsePrefix(cidr); e != nil {
			return errors.New("invalid CIDR")
		}
	}
	for _, n := range r.Networks {
		if n != "tcp" && n != "udp" {
			return errors.New("invalid transport network")
		}
	}
	for _, p := range append(append([]uint16{}, r.SourcePorts...), r.DestinationPorts...) {
		if p == 0 {
			return errors.New("port cannot be zero")
		}
	}
	return nil
}
func oneOf(values []string, value string, fold bool) bool {
	for _, v := range values {
		if v == value || fold && strings.EqualFold(v, value) {
			return true
		}
	}
	return false
}
func portMatch(values []uint16, value uint16) bool {
	if len(values) == 0 {
		return true
	}
	for _, v := range values {
		if v == value {
			return true
		}
	}
	return false
}
func ipMatch(values []string, ip netip.Addr) bool {
	for _, v := range values {
		if p, e := netip.ParsePrefix(v); e == nil && p.Contains(ip.Unmap()) {
			return true
		}
	}
	return false
}
func (r Rule) matches(f Flow) bool {
	destinationSet := len(r.Domains)+len(r.Suffixes)+len(r.Keywords)+len(r.Regexes)+len(r.DestinationCIDRs) > 0
	host := strings.ToLower(strings.TrimSuffix(f.Domain, "."))
	destMatch := oneOf(r.Domains, host, true) || ipMatch(r.DestinationCIDRs, f.DestinationIP)
	for _, s := range r.Suffixes {
		s = strings.Trim(strings.ToLower(s), ".")
		if s != "" && (host == s || strings.HasSuffix(host, "."+s)) {
			destMatch = true
		}
	}
	for _, s := range r.Keywords {
		if s != "" && strings.Contains(host, strings.ToLower(s)) {
			destMatch = true
		}
	}
	for _, s := range r.Regexes {
		if rx, e := regexp.Compile(s); e == nil && rx.MatchString(host) {
			destMatch = true
		}
	}
	if destinationSet && !destMatch {
		return false
	}
	if len(r.SourceCIDRs) > 0 && !ipMatch(r.SourceCIDRs, f.SourceIP) {
		return false
	}
	if len(r.Processes) > 0 && !oneOf(r.Processes, f.Process, true) {
		return false
	}
	if len(r.ProcessPaths) > 0 && !oneOf(r.ProcessPaths, f.ProcessPath, true) {
		return false
	}
	if len(r.Networks) > 0 && !oneOf(r.Networks, strings.ToLower(f.Network), false) {
		return false
	}
	if len(r.Protocols) > 0 && !oneOf(r.Protocols, strings.ToLower(f.Protocol), false) {
		return false
	}
	return portMatch(r.DestinationPorts, f.DestinationPort) && portMatch(r.SourcePorts, f.SourcePort)
}
func Evaluate(rules []Rule, f Flow, mode domain.Mode) (Decision, error) {
	for _, r := range rules {
		if !r.Enabled {
			continue
		}
		if e := r.Validate(mode); e != nil {
			return Decision{}, e
		}
		if r.matches(f) {
			return Decision{r.Action, r.ID}, nil
		}
	}
	return Decision{Action: Proxy}, nil
}
