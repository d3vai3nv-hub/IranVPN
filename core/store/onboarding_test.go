package store

import (
	"encoding/json"
	"iranvpn.local/core/domain"
	"os"
	"path/filepath"
	"reflect"
	"testing"
)

func TestFirstRunMigrationDistinguishesFreshLegacyAndExplicitFalse(t *testing.T) {
	disk := Store{Path: filepath.Join(t.TempDir(), "state.json")}
	fresh, err := disk.Load()
	if err != nil || fresh.Settings.OnboardingComplete {
		t.Fatal("fresh install must require setup")
	}
	if err = disk.Save(fresh); err != nil {
		t.Fatal(err)
	}
	loaded, err := disk.Load()
	if err != nil || loaded.Settings.OnboardingComplete {
		t.Fatal("explicit false was lost")
	}
	raw, _ := os.ReadFile(disk.Path)
	var object map[string]any
	if json.Unmarshal(raw, &object) != nil {
		t.Fatal("invalid fixture")
	}
	delete(object["settings"].(map[string]any), "onboarding_complete")
	legacy, _ := json.Marshal(object)
	if os.WriteFile(disk.Path, legacy, 0600) != nil {
		t.Fatal("fixture write failed")
	}
	loaded, err = disk.Load()
	if err != nil || !loaded.Settings.OnboardingComplete {
		t.Fatal("existing install should skip first run")
	}
	after, _ := os.ReadFile(disk.Path)
	if string(after) != string(legacy) {
		t.Fatal("migration rewrote state on read")
	}
	if disk.Save(loaded) != nil {
		t.Fatal("save failed")
	}
	loaded, err = disk.Load()
	if err != nil || !loaded.Settings.OnboardingComplete {
		t.Fatal("completion did not persist")
	}
}

func TestExplicitFirstRunStateAndExistingSettingsSurviveMigration(t *testing.T) {
	disk := Store{Path: filepath.Join(t.TempDir(), "state.json")}
	state := domain.NewState()
	state.Settings.ProxySort = "delay"
	state.Settings.ReduceAnimations = true
	state.Settings.Language = "en"
	state.Settings.Region = "other"
	raw, _ := json.Marshal(state)
	var object map[string]any
	_ = json.Unmarshal(raw, &object)
	settings := object["settings"].(map[string]any)
	delete(settings, "onboarding_complete")
	settings["ONBOARDING_COMPLETE"] = false
	raw, _ = json.Marshal(object)
	if os.WriteFile(disk.Path, raw, 0600) != nil {
		t.Fatal("fixture write failed")
	}
	loaded, err := disk.Load()
	if err != nil || !reflect.DeepEqual(state, loaded) {
		t.Fatal("explicit state or preferences changed")
	}
}

func TestLegacySetupMigrationPreservesProfilesAndRouting(t *testing.T) {
	disk := Store{Path: filepath.Join(t.TempDir(), "state.json")}
	state := domain.NewState()
	state.Settings.MixedPort = 23456
	state.Profiles = []domain.Profile{{ID: "fixture", SealedPayload: []byte("synthetic-sealed-fixture"), Count: 1}}
	state.ActiveProfile = "fixture"
	state.Rules = []domain.RouteRule{{ID: "rule", Enabled: true, Action: "direct", Domains: []string{"example.invalid"}}}
	raw, _ := json.Marshal(state)
	var object map[string]any
	_ = json.Unmarshal(raw, &object)
	delete(object["settings"].(map[string]any), "onboarding_complete")
	raw, _ = json.Marshal(object)
	if os.WriteFile(disk.Path, raw, 0600) != nil {
		t.Fatal("fixture write failed")
	}
	loaded, err := disk.Load()
	state.Settings.OnboardingComplete = true
	if err != nil || !reflect.DeepEqual(state, loaded) {
		t.Fatal("legacy profile/rule/settings changed")
	}
	after, _ := os.ReadFile(disk.Path)
	if string(after) != string(raw) {
		t.Fatal("load changed sealed bytes")
	}
}
