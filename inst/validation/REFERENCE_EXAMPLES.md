# Standard OpenTOPAS examples used by validation

The validator reads the following actual distribution files from the directory
selected through OPENTOPAS_EXAMPLES_DIR or --examples-dir. Companion include
files must be present. The source repository root containing examples/ is also
accepted. Examples are not bundled, rewritten or replaced by synthetic inputs.

The expectations are based on the official example documentation consulted on
2026-11-29. The target is OpenTOPAS 4.3.1; latest-view URLs can change.

| Standard example | Checks |
| --- | --- |
| [Basic/AllParameterForms.txt](https://opentopas.readthedocs.io/en/latest/examples-docs/Basic/AllParameterForms.html) | Booleans, integer vectors, dimensional literals and unit-converting aliases |
| [Basic/BatchJob1.txt](https://opentopas.readthedocs.io/en/latest/examples-docs/Basic/BatchJob1.html) | Companion includes, seed override and symbolic output-name reference |
| [Basic/Emittance_Gaussian.txt](https://opentopas.readthedocs.io/en/latest/examples-docs/Basic/Emittance_Gaussian.html) | Emittance source, BiGaussian distribution and positive beam energy |
| [Patient/PatientInIEC_2.txt](https://opentopas.readthedocs.io/en/latest/examples-docs/Patient/PatientInIEC_2.html) | Include chain and retained gantry/couch rotation declarations |
| [Patient/PatientInIEC_2_time_feature.txt](https://opentopas.readthedocs.io/en/latest/examples-docs/Patient/PatientInIEC_2_time_feature.html) | Linear time-feature function, runtime rotation reference and sequential timeline count |
| [PhaseSpace/WriteASCII.txt](https://opentopas.readthedocs.io/en/latest/examples-docs/PhaseSpace/WriteASCII.html) | PHSP quantity, ASCII format and ID output options |
| [Scoring/DepthDose.txt](https://opentopas.readthedocs.io/en/latest/examples-docs/Scoring/DepthDose.html) | Phantom type, depth bins, rotation and optional static phantom mesh |
| [Scoring/EnergyDivisions.txt](https://opentopas.readthedocs.io/en/latest/examples-docs/Scoring/EnergyDivisions.html) | Surface track-count quantity and energy-bin definitions |
| [Scoring/SparsifyAndSingleIndex.txt](https://opentopas.readthedocs.io/en/latest/examples-docs/Scoring/SparsifyAndSingleIndex.html) | Sparse versus sparse/single-index scorer options |

The primary simulation/scorer objects are used for all cases. AllParameterForms
also supplies literal values for constructor checks. DepthDose supplies the
create/edit/write/read-back and dry-run checks, with its source left unchanged.
No uploaded simulation cases are used.

Optional output integration checks use DoseAtPhantom.csv from DepthDose and the
ASCIIOutput.header/.phsp pair from WriteASCII in OPENTOPAS_OUTPUT_DIR. They check
CSV/PHSP round trips, long CSV writing, RDS caching and available plots. These
must be outputs of the standard examples; no output fixture is bundled or invented.

Input inspection does not establish output-reader or transport correctness.
The test suite does not load patient images or launch transport. The package has
not been executed against these files here because R was unavailable.
