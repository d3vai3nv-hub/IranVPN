package version

import (
	"os"
	"strings"
	"testing"
)

func TestSameVersionAsTheInterface(t *testing.T) {
	raw, err := os.ReadFile("../../app/pubspec.yaml")
	if err != nil {
		t.Skip("the interface is not here")
	}
	if !strings.Contains(string(raw), "\nversion: "+App+"+") {
		t.Fatalf("app/pubspec.yaml has another version than %s", App)
	}
}
