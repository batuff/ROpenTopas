# Next development directions

The implemented API is grouped into simulations, scorers and graphical output.
Future work should extend those same families rather than add case-specific APIs.

| Family | Further work |
| --- | --- |
| Simulations | Preserve and edit include graphs without flattening; evaluate additional grammar safely; time-feature inspection and run tables; asynchronous execution and job collections |
| Scorers | Binary/Limited PHSP; ROOT and DICOM; chunked reads; numeric history metadata; output/run discovery and typed statistics; more grid geometries |
| Graphics | General coordinate transforms, patient/CT overlays, scorer comparisons, and additional scorer-aware visualizations |
| Cross-language parity | Implement POpenTOPAS with the same object fields, file semantics and standard-example integration checks |

Workflow examples are design context only. Validation uses actual standard
OpenTOPAS examples and, optionally, their generated output files.
