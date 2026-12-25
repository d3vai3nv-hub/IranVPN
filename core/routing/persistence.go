package routing

import (
	"errors"
	"iranvpn.local/core/domain"
)

var errDuplicate = errors.New("duplicate rule identifier")

func FromDomain(r domain.RouteRule) Rule { return Rule(r) }
func ToDomain(r Rule) domain.RouteRule   { return domain.RouteRule(r) }
func ValidateAll(rules []domain.RouteRule, mode domain.Mode) error {
	seen := map[string]bool{}
	for _, r := range rules {
		if seen[r.ID] {
			return errDuplicate
		}
		seen[r.ID] = true
		if e := FromDomain(r).Validate(mode); e != nil {
			return e
		}
	}
	return nil
}
