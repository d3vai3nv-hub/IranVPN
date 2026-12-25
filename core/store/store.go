// Package store provides atomic versioned state persistence.
package store

import (
	"encoding/json"
	"errors"
	"io"
	"iranvpn.local/core/domain"
	"iranvpn.local/core/routing"
	"os"
	"path/filepath"
	"strings"
)

type Store struct{ Path string }

func (s Store) Load() (domain.State, error) {
	f, err := os.Open(s.Path)
	if errors.Is(err, os.ErrNotExist) {
		return domain.NewState(), nil
	}
	if err != nil {
		return domain.State{}, errors.New("cannot open state file")
	}
	defer f.Close()
	b, err := io.ReadAll(io.LimitReader(f, 8*1024*1024+1))
	if err != nil || len(b) > 8*1024*1024 {
		return domain.State{}, errors.New("state file is unreadable or too large")
	}
	var state domain.State
	if json.Unmarshal(b, &state) != nil {
		return domain.State{}, errors.New("state file is corrupt")
	}
	// Presence distinguishes legacy users from a newly saved incomplete setup.
	// Loading must not rewrite encrypted profiles or other saved preferences.
	var envelope struct {
		Settings map[string]json.RawMessage `json:"settings"`
	}
	if json.Unmarshal(b, &envelope) != nil {
		return domain.State{}, errors.New("state file is corrupt")
	}
	present := false
	for name := range envelope.Settings {
		if strings.EqualFold(name, "onboarding_complete") {
			present = true
			break
		}
	}
	if !present {
		state.Settings.OnboardingComplete = true
	}
	if state.SchemaVersion != domain.SchemaVersion {
		return domain.State{}, errors.New("unsupported state version")
	}
	state.Settings = state.Settings.Normalize()
	if err := state.Settings.Validate(); err != nil {
		return domain.State{}, err
	}
	if err := routing.ValidateAll(state.Rules, state.Settings.Mode); err != nil {
		return domain.State{}, errors.New("invalid stored routing rules")
	}
	seen := map[string]bool{}
	activeFound := state.ActiveProfile == ""
	for _, p := range state.Profiles {
		if p.ID == "" || seen[p.ID] || len(p.SealedPayload) == 0 {
			return domain.State{}, errors.New("invalid stored profile")
		}
		seen[p.ID] = true
		if p.ID == state.ActiveProfile {
			activeFound = true
		}
	}
	if !activeFound {
		return domain.State{}, errors.New("active profile does not exist")
	}
	return state, nil
}
func (s Store) Save(state domain.State) error {
	if state.SchemaVersion != domain.SchemaVersion {
		return errors.New("unsupported state version")
	}
	state.Settings = state.Settings.Normalize()
	if err := state.Settings.Validate(); err != nil {
		return err
	}
	b, err := json.MarshalIndent(state, "", "  ")
	if err != nil {
		return errors.New("cannot encode state")
	}
	if len(b) > 8*1024*1024 {
		return errors.New("state exceeds the storage size limit")
	}
	return WriteAtomic(s.Path, b)
}

// WriteAtomic replaces a private file completely or leaves it unchanged.
func WriteAtomic(path string, b []byte) error {
	dir := filepath.Dir(path)
	if err := os.MkdirAll(dir, 0700); err != nil {
		return errors.New("cannot create data directory")
	}
	f, err := os.CreateTemp(dir, "state-*.tmp")
	if err != nil {
		return errors.New("cannot create state transaction")
	}
	temp := f.Name()
	defer os.Remove(temp)
	defer f.Close()
	if err = f.Chmod(0600); err == nil {
		_, err = f.Write(b)
	}
	if err == nil {
		err = f.Sync()
	}
	if closeErr := f.Close(); err == nil {
		err = closeErr
	}
	if err == nil {
		err = os.Rename(temp, path)
	}
	if err != nil {
		return errors.New("cannot commit state transaction")
	}
	return nil
}
