package agent

import (
	"github.com/AaryanSinghChauhan09/SigmaOS-maclab/internal/api"
	"github.com/AaryanSinghChauhan09/SigmaOS-maclab/internal/mesa"
)

var officialExportFiles = mesa.OfficialExportNames()

func validateOfficialExport(out, job, boot, kernel, manifest string, result *api.MesaOfficialResult) error {
	return mesa.ValidateOfficialExport(out, job, boot, kernel, manifest, result)
}
