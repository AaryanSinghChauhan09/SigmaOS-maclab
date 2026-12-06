//go:build linux

package workflow

import (
	"testing"

	"github.com/AaryanSinghChauhan09/SigmaOS-maclab/internal/testhome"
)

// No test here reads or writes the home of whoever runs the tests.
func TestMain(m *testing.M) {
	testhome.Main(m)
}
