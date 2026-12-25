//go:build windows

package secure

import (
	"errors"
	"fmt"
	"runtime"
	"sync"
	"syscall"
	"unsafe"
)

type blob struct {
	Size uint32
	Data *byte
}

var crypt32 = syscall.NewLazyDLL("crypt32.dll")
var kernel32 = syscall.NewLazyDLL("kernel32.dll")
var protect = crypt32.NewProc("CryptProtectData")
var unprotect = crypt32.NewProc("CryptUnprotectData")
var localFree = kernel32.NewProc("LocalFree")

type DPAPI struct{}

func New() Sealer { return DPAPI{} }

var available struct {
	once sync.Once
	ok   bool
}

func (DPAPI) Available() bool {
	available.once.Do(func() {
		sample := []byte("IranVPN secure storage capability check")
		sealed, err := transform(sample, true)
		if err != nil {
			return
		}
		opened, err := transform(sealed, false)
		available.ok = err == nil && string(opened) == string(sample)
	})
	return available.ok
}
func transform(input []byte, seal bool) ([]byte, error) {
	if len(input) == 0 {
		return nil, errors.New("empty protected payload")
	}
	in := blob{uint32(len(input)), &input[0]}
	var out blob
	proc := unprotect
	if seal {
		proc = protect
	}
	// Current-user protection; never use CRYPTPROTECT_LOCAL_MACHINE.
	// CRYPTPROTECT_UI_FORBIDDEN prevents unexpected credential dialogs.
	ok, _, callErr := proc.Call(uintptr(unsafe.Pointer(&in)), 0, 0, 0, 0, 1, uintptr(unsafe.Pointer(&out)))
	runtime.KeepAlive(input)
	if ok == 0 {
		return nil, fmt.Errorf("Windows profile protection failed (code %d)", callErr)
	}
	defer localFree.Call(uintptr(unsafe.Pointer(out.Data)))
	if out.Data == nil || out.Size == 0 {
		return nil, errors.New("Windows returned an empty protected payload")
	}
	return append([]byte{}, unsafe.Slice(out.Data, int(out.Size))...), nil
}
func (DPAPI) Seal(b []byte) ([]byte, error) { return transform(b, true) }
func (DPAPI) Open(b []byte) ([]byte, error) { return transform(b, false) }
