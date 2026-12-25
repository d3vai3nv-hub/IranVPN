//go:build !windows

package secure

import "errors"

type unavailable struct{}

func New() Sealer                   { return unavailable{} }
func (unavailable) Available() bool { return false }
func (unavailable) Seal([]byte) ([]byte, error) {
	return nil, errors.New("secure profile storage is not implemented on this platform")
}
func (unavailable) Open([]byte) ([]byte, error) {
	return nil, errors.New("secure profile storage is not implemented on this platform")
}
