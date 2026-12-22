# Gulf of California — Satellite Sea Surface Salinity: Research Code

**Article accepted for publication in Regional Studies in Marine Science (December 2026); Elsevier article reference RSMA_105831.**

This is a staged, sanitized **publication candidate**, not a validated turnkey scientific pipeline. It contains the selected MATLAB and Python scripts associated with the accepted article: *Satellite sea surface salinity suggests a basin-scale hydrographic transition in the Gulf of California during the 2014–2016 climate anomalies*.

## Contents

- 17 MATLAB scripts, grouped under `matlab/` by validation, climatology, processing, temporal variability, sensitivity, oceanographic processes, and figures.
- 1 supplementary Python script under `python/` from the revision workflow.
- No observational datasets, original NetCDF files, figures, manuscripts, or credentials.

## Local-path configuration

A preliminary sanitation pass replaced machine-specific absolute paths with references rooted in the `SSS_GOC_DATA_ROOT` environment variable, for example:

```matlab
% Set this in MATLAB before running scripts, replacing the example path:
setenv('SSS_GOC_DATA_ROOT', '/path/to/local/study-data');
```

Input data products and required directory structures must be obtained or reconstructed separately. Some scripts need MATLAB toolboxes or the external `m_map` package. Scripts are not guaranteed to run independently or in arbitrary order. The substitutions have not been runtime-validated against the accepted article's original inputs. The original computational source is preserved separately in the private archive.

## Scientific scope and limitations

The code supports satellite–in situ matchups, independent-profile aggregation, bootstrap and agreement analysis, WOA18 climatological comparisons, coastal sensitivity, temporal diagnostics, ERA5 freshwater forcing, GLORYS12 resolved horizontal advection, and manuscript figure reconstruction. Not every method described in the manuscript can be independently reproduced using this code-only package without the associated data and processing inputs.

**Before public release:** verify each script and result against the accepted manuscript, review contributor permissions, decide the applicable software license, and confirm the repository's entire public history contains no private paths or information. Simply changing this existing repository to public would expose its earlier commits, which still contain machine-specific paths.

## Citation

Please cite the associated accepted paper. See `CITATION.cff`. The article DOI should be added when Elsevier assigns it.

## Inventory

`SOURCE_CODE_INVENTORY.csv` lists the paths staged for publication. Checksums for this staged GitHub copy must be generated and compared before creating a versioned public release.

## License

**No open-source license has been assigned.** Reuse and redistribution permissions must be agreed by the relevant rights holders before public release.
