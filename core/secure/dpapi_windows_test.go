//go:build windows && integration

package secure

import (
	"bytes"
	"testing"
)

func TestDPAPIRoundTripAndTamperRejection(t *testing.T) {
	s := New()
	raw := []byte("synthetic private profile fixture")
	sealed, e := s.Seal(raw)
	if e != nil {
		t.Fatal(e)
	}
	if bytes.Contains(sealed, raw) {
		t.Fatal("profile remained plaintext")
	}
	opened, e := s.Open(sealed)
	if e != nil || !bytes.Equal(opened, raw) {
		t.Fatal("DPAPI did not restore the payload")
	}
	sealed[len(sealed)/2] ^= 0x40
	if _, e = s.Open(sealed); e == nil {
		t.Fatal("modified ciphertext was accepted")
	}
}
