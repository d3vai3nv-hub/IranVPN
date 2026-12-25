package routing

import (
	"bytes"
	"encoding/json"
	"errors"
	"io"
	"iranvpn.local/core/domain"
	"strings"
)

const MaxTransferBytes = 256 * 1024
const MaxRules = 1000

var ErrTransfer = errors.New("invalid or unsupported routing bundle")

type Bundle struct {
	SchemaVersion int                `json:"schema_version"`
	Rules         []domain.RouteRule `json:"rules"`
}

// Only our versioned bundle or the earlier clipboard array is accepted.
// No profiles, executable configuration, OS preferences or URLs are fetched.
func DecodeBundle(raw string) ([]domain.RouteRule, error) {
	b := []byte(raw)
	if len(b) == 0 || len(b) > MaxTransferBytes || !uniqueJSON(b) {
		return nil, ErrTransfer
	}
	decoder := json.NewDecoder(bytes.NewReader(b))
	decoder.DisallowUnknownFields()
	var rules []domain.RouteRule
	if bytes.HasPrefix(bytes.TrimSpace(b), []byte("[")) {
		if decoder.Decode(&rules) != nil {
			return nil, ErrTransfer
		}
	} else {
		var bundle Bundle
		if decoder.Decode(&bundle) != nil || bundle.SchemaVersion != 1 || bundle.Rules == nil {
			return nil, ErrTransfer
		}
		rules = bundle.Rules
	}
	if rules == nil || len(rules) > MaxRules {
		return nil, ErrTransfer
	}
	var extra any
	if decoder.Decode(&extra) != io.EOF {
		return nil, ErrTransfer
	}
	// Validation of supported matchers depends on the active mode, at commit time.
	seen := map[string]bool{}
	for _, r := range rules {
		if r.ID == "" || seen[r.ID] {
			return nil, ErrTransfer
		}
		seen[r.ID] = true
	}
	return rules, nil
}

func EncodeBundle(rules []domain.RouteRule) (string, error) {
	if len(rules) > MaxRules {
		return "", ErrTransfer
	}
	if rules == nil {
		rules = []domain.RouteRule{}
	}
	b, err := json.MarshalIndent(Bundle{1, rules}, "", "  ")
	if err == nil && len(b) > MaxTransferBytes {
		b, err = json.Marshal(Bundle{1, rules})
	}
	if err != nil || len(b) > MaxTransferBytes {
		return "", ErrTransfer
	}
	return string(b), nil
}

// Bound nesting and reject duplicate object keys before typed decoding.
func uniqueJSON(b []byte) bool {
	d := json.NewDecoder(bytes.NewReader(b))
	nodes := 0
	var value func(int) bool
	value = func(depth int) bool {
		nodes++
		if depth > 32 || nodes > 50000 {
			return false
		}
		token, err := d.Token()
		if err != nil {
			return false
		}
		delimiter, ok := token.(json.Delim)
		if !ok {
			return true
		}
		switch delimiter {
		case '{':
			seen := map[string]bool{}
			for d.More() {
				k, e := d.Token()
				key, ok := k.(string)
				if e != nil || !ok || strings.ToLower(key) != key || seen[key] {
					return false
				}
				seen[key] = true
				if !value(depth + 1) {
					return false
				}
			}
			end, e := d.Token()
			return e == nil && end == json.Delim('}')
		case '[':
			for d.More() {
				if !value(depth + 1) {
					return false
				}
			}
			end, e := d.Token()
			return e == nil && end == json.Delim(']')
		default:
			return false
		}
	}
	if !value(0) {
		return false
	}
	_, err := d.Token()
	return err == io.EOF
}
