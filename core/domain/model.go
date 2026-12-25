// Package domain defines the versioned IranVPN application contract.
package domain

import (
	"errors"
	"math"
	"net/url"
	"time"
)

const SchemaVersion = 1

type Mode string

const (
	Proxy       Mode = "proxy"
	SystemProxy Mode = "system_proxy"
	VPN         Mode = "vpn"
)

type Settings struct {
	OnboardingComplete  bool    `json:"onboarding_complete"`
	ReduceAnimations    bool    `json:"reduce_animations"`
	ProxySort           string  `json:"proxy_sort"`
	SchemaVersion       int     `json:"schema_version"`
	Mode                Mode    `json:"mode"`
	ModeChosen          bool    `json:"mode_chosen"` // false: the program picks the widest mode
	OwnOnly             bool    `json:"own_only"`    // connect through the ticked profile only, without the free configs
	Language            string  `json:"language"`
	Region              string  `json:"region"`
	RemoteDNS           string  `json:"remote_dns"`
	DirectDNS           string  `json:"direct_dns"`
	KeepTop             int     `json:"keep_top"`
	RaceWorkers         int     `json:"race_workers"`
	MinimumDwellSeconds int     `json:"minimum_dwell_seconds"`
	MinimumGainMS       int     `json:"minimum_gain_ms"`
	MinimumGainFraction float64 `json:"minimum_gain_fraction"`
	Appearance          string  `json:"appearance"`
	MixedPort           int     `json:"mixed_port"`
	TestURL             string  `json:"test_url"`
	TestIntervalSeconds int     `json:"test_interval_seconds"`
	IPv6                string  `json:"ipv6"`
	LogLevel            string  `json:"log_level"`
	BypassLAN           bool    `json:"bypass_lan"`
	URLTestToleranceMS  int     `json:"url_test_tolerance_ms"`
}

func DefaultSettings() Settings {
	return Settings{ProxySort: "original", SchemaVersion: SchemaVersion, Mode: Proxy, Language: "fa", Region: "ir",
		RemoteDNS: "https://cloudflare-dns.com/dns-query", DirectDNS: "system", KeepTop: 5,
		RaceWorkers: 8, MinimumDwellSeconds: 30, MinimumGainMS: 30, MinimumGainFraction: 0.2,
		Appearance: "system", MixedPort: 12334, TestURL: "https://www.gstatic.com/generate_204",
		TestIntervalSeconds: 600, IPv6: "prefer_ipv4", LogLevel: "warn", BypassLAN: true, URLTestToleranceMS: 50}
}

// Normalize migrates settings saved before the desktop options existed.
func (s Settings) Normalize() Settings {
	d := DefaultSettings()
	if s.ProxySort == "" {
		s.ProxySort = d.ProxySort
	}
	if s.Appearance == "" {
		s.Appearance = d.Appearance
	}
	if s.MixedPort == 0 {
		s.MixedPort = d.MixedPort
	}
	if s.TestURL == "" {
		s.TestURL = d.TestURL
	}
	if s.TestIntervalSeconds == 0 {
		s.TestIntervalSeconds = d.TestIntervalSeconds
	}
	if s.IPv6 == "" {
		s.IPv6 = d.IPv6
	}
	if s.LogLevel == "" {
		s.LogLevel = d.LogLevel
	}
	return s
}
func (s Settings) Validate() error {
	if !ValidProxySort(s.ProxySort) {
		return errors.New("invalid proxy sort order")
	}
	if s.Region != "ir" && s.Region != "cn" && s.Region != "other" {
		return errors.New("unsupported region")
	}
	if s.Appearance != "system" && s.Appearance != "light" && s.Appearance != "dark" {
		return errors.New("invalid appearance")
	}
	if s.MixedPort < 1024 || s.MixedPort > 65535 {
		return errors.New("local proxy port must be between 1024 and 65535")
	}
	if s.TestIntervalSeconds < 10 || s.TestIntervalSeconds > 86400 || s.URLTestToleranceMS < 0 || s.URLTestToleranceMS > 10000 {
		return errors.New("invalid delay test policy")
	}
	if s.IPv6 != "prefer_ipv4" && s.IPv6 != "prefer_ipv6" && s.IPv6 != "ipv4_only" && s.IPv6 != "ipv6_only" {
		return errors.New("invalid IP strategy")
	}
	if s.LogLevel != "error" && s.LogLevel != "warn" && s.LogLevel != "info" && s.LogLevel != "debug" {
		return errors.New("invalid log level")
	}
	if u, e := url.Parse(s.TestURL); e != nil || u.Scheme != "https" || u.Hostname() == "" || u.User != nil || u.Fragment != "" {
		return errors.New("connection test requires HTTPS")
	}
	if s.SchemaVersion != SchemaVersion {
		return errors.New("unsupported settings version")
	}
	if s.Mode != Proxy && s.Mode != SystemProxy && s.Mode != VPN {
		return errors.New("invalid service mode")
	}
	if s.Language != "fa" && s.Language != "en" {
		return errors.New("unsupported language")
	}
	if s.KeepTop < 1 || s.KeepTop > 1000 || s.RaceWorkers < 1 || s.RaceWorkers > 48 {
		return errors.New("invalid selection limits")
	}
	if s.MinimumDwellSeconds < 0 || s.MinimumGainMS < 0 || s.MinimumGainFraction < 0 || s.MinimumGainFraction > 1 || math.IsNaN(s.MinimumGainFraction) || math.IsInf(s.MinimumGainFraction, 0) {
		return errors.New("invalid switch policy")
	}
	for _, dns := range []string{s.RemoteDNS, s.DirectDNS} {
		if dns == "" {
			return errors.New("DNS address is required")
		}
		if dns == "system" {
			continue
		}
		u, e := url.Parse(dns)
		if e != nil || u.Scheme != "https" || u.Hostname() == "" || u.User != nil || u.Fragment != "" {
			return errors.New("DNS must be system or an HTTPS resolver")
		}
	}
	return nil
}

func ValidProxySort(value string) bool {
	switch value {
	case "original", "name", "country", "delay", "protocol", "selected":
		return true
	}
	return false
}

type Profile struct {
	ID            string            `json:"id"`
	Name          string            `json:"name"`
	Count         int               `json:"endpoint_count"`
	Protocols     []string          `json:"protocols"`
	CreatedAt     time.Time         `json:"created_at"`
	SealedPayload []byte            `json:"sealed_payload,omitempty"`
	SealedSource  []byte            `json:"sealed_source,omitempty"`
	UpdatedAt     time.Time         `json:"updated_at"`
	Subscription  *SubscriptionInfo `json:"subscription,omitempty"`
	// Edited means that servers of a subscription were changed by hand. The
	// next refresh replaces them.
	Edited bool `json:"edited,omitempty"`
}
type ProfileSummary struct {
	ID             string            `json:"id"`
	Name           string            `json:"name"`
	Count          int               `json:"endpoint_count"`
	Protocols      []string          `json:"protocols"`
	CreatedAt      time.Time         `json:"created_at"`
	UpdatedAt      time.Time         `json:"updated_at"`
	IsSubscription bool              `json:"is_subscription"`
	Subscription   *SubscriptionInfo `json:"subscription,omitempty"`
	Edited         bool              `json:"edited"`
}

func (p Profile) Summary() ProfileSummary {
	return ProfileSummary{ID: p.ID, Name: p.Name, Count: p.Count, Protocols: append([]string{}, p.Protocols...), CreatedAt: p.CreatedAt, UpdatedAt: p.UpdatedAt, IsSubscription: len(p.SealedSource) > 0, Subscription: p.Subscription, Edited: p.Edited}
}

type State struct {
	SchemaVersion int         `json:"schema_version"`
	Settings      Settings    `json:"settings"`
	Profiles      []Profile   `json:"profiles"`
	ActiveProfile string      `json:"active_profile"`
	Rules         []RouteRule `json:"rules"`
}

func NewState() State {
	return State{SchemaVersion: SchemaVersion, Settings: DefaultSettings(), Profiles: []Profile{}, Rules: []RouteRule{}}
}

type SubscriptionInfo struct {
	Upload    uint64     `json:"upload"`
	Download  uint64     `json:"download"`
	Total     uint64     `json:"total"`
	ExpiresAt *time.Time `json:"expires_at,omitempty"`
}
type RouteAction string
type RouteRule struct {
	ID               string      `json:"id"`
	Enabled          bool        `json:"enabled"`
	Action           RouteAction `json:"action"`
	Domains          []string    `json:"domains,omitempty"`
	Suffixes         []string    `json:"suffixes,omitempty"`
	Keywords         []string    `json:"keywords,omitempty"`
	Regexes          []string    `json:"regexes,omitempty"`
	DestinationCIDRs []string    `json:"destination_cidrs,omitempty"`
	SourceCIDRs      []string    `json:"source_cidrs,omitempty"`
	Processes        []string    `json:"processes,omitempty"`
	ProcessPaths     []string    `json:"process_paths,omitempty"`
	DestinationPorts []uint16    `json:"destination_ports,omitempty"`
	SourcePorts      []uint16    `json:"source_ports,omitempty"`
	Networks         []string    `json:"networks,omitempty"`
	Protocols        []string    `json:"protocols,omitempty"`
}
