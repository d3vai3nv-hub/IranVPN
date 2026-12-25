package store

import (
	"iranvpn.local/core/domain"
	"os"
	"path/filepath"
	"testing"
)

func TestAtomicRoundTripAndCorruptStatePreserved(t *testing.T) {
	p := filepath.Join(t.TempDir(), "state.json")
	s := Store{p}
	state, e := s.Load()
	if e != nil || state.SchemaVersion != domain.SchemaVersion {
		t.Fatal("new state did not initialize")
	}
	state.Settings.Mode = domain.Proxy
	if e = s.Save(state); e != nil {
		t.Fatal("atomic save failed")
	}
	loaded, e := s.Load()
	if e != nil || loaded.Settings.Mode != domain.Proxy {
		t.Fatal("saved setting did not survive restart")
	}
	broken := []byte("{broken")
	if e = os.WriteFile(p, broken, 0600); e != nil {
		t.Fatal(e)
	}
	if _, e = s.Load(); e == nil {
		t.Fatal("corrupt state was accepted")
	}
	b, _ := os.ReadFile(p)
	if string(b) != string(broken) {
		t.Fatal("corrupt state was overwritten")
	}
}
func TestFutureSchemaIsRejected(t *testing.T) {
	p := filepath.Join(t.TempDir(), "state.json")
	if e := os.WriteFile(p, []byte(`{"schema_version":999}`), 0600); e != nil {
		t.Fatal(e)
	}
	if _, e := (Store{p}).Load(); e == nil {
		t.Fatal("unknown future state was accepted")
	}
}
