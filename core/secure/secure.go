// Package secure seals profile payloads before they reach persistent storage.
package secure

type Sealer interface {
	Seal([]byte) ([]byte, error)
	Open([]byte) ([]byte, error)
	Available() bool
}
