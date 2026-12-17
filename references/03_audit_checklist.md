# Audit Checklist

Run every item after transformation. The workflow only completes when all pass.

## 1. Sensitive-value residuals = 0

For every category in `01_sensitive_value_classes.md`, assert 0 occurrences of the original
value in the target. For codes embedded in names, use the **segment-aware** pattern
(`(?<=[_Z/])<code>(?=[_./*]|$)`); for plain values (URLs, host:port, logical system IDs) use
exact / case-insensitive match.

```powershell
# generic residual check (segment-aware, case-insensitive)
$pat = "(?<=[_Z/])" + [regex]::Escape($code) + "(?=[_./*]|$)"
$n = ([regex]::Matches($all, $pat, 'IgnoreCase')).Count   # must be 0
```

## 2. Filename / folder residuals = 0

No file or folder name may still contain an original sensitive value:
`MYNS_*`, `MYNS_*`, `Dev_MYNS`, `P_MOD*`, `*CODEA*`, etc.

## 3. Encoding = UTF-8, no BOM

For every text file, decode with `new UTF8Encoding($false, $true)` and confirm no exception
(strict decode) and no leading BOM bytes.

## 4. Source untouched

The marker recorded in step 1 must still exist and still contain the original value, e.g.
`Test-Path <source>\...\Dev_MYNS` is `True` and the file still matches `/MYNS/`, `P_MOD`, `CODEA`.

## 5. Directory structure mirrors source

The target has the same tree shape (minus renamed namespace folders) and the same file count
(all text mirrored; binaries recorded in `_SKIPPED_BINARY.txt`).

## 6. Semantic integrity

- Core classes: field mappings (`cop_exg_no <- matnr`, `header_qty <- bmeng`, scrap <- `avoau`
  / `ausch`), status checks (`AENST = '2'`), AIF queue constants (`ZDECMS`, `BOM`),
  `transfer_to_aif(...)` calls.
- Cross-class references intact (e.g. `*_OUT` references the `*_BIZ` singleton).
- CDS view references (`zs_b_*`) case-consistent; `FROM zs_b_*` matches definitions.
- No corrupting artifacts: no `ZZ`, no illegal double underscores, `MODn_MODn` is deliberate.

## 7. Manifest hygiene

`_DESENSITIZE_README.md` contains **no** echoed original sensitive value — describe rules
generically (`namespace prefix -> Z`) and only ever show the masked side.

## 8. Full-repo company-link sweep (optional but recommended)

After the main audit, do a broad sweep for anything else that could link to the company:
- all URLs (excluding standard/public domains),
- logical system IDs (`[A-Z0-9]{2,6}CLNT\d{3}`),
- client numbers (`CLNT|CLIENT|MANDT = \d{3}`),
- hostnames (excluding `.com/.org/...` and known public),
- certificates / fingerprints (`BEGIN CERTIFICATE`, `SHA-1`, `DSA`, `RSA`).

Classify each hit as sensitive (mask) or false-positive (L4 process numbers, ABAP line numbers,
CDS annotations `A.B`, SAP standard fields `AENR.AENST`, public API links) and re-run if any
real hit is found.
