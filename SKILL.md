---
name: sap-masking
description: |
  Desensitize a SAP ABAP / AIF / WSDL / FS-DS knowledge base into a share-safe copy:
  scan for company-identifying sensitive values, mask them to generic placeholders, and audit
  that nothing internal remains. Use when users ask to desensitize, anonymize, mask, sanitize,
  redact, scrub, or produce a shareable copy of SAP code, AIF configuration, WSDL, or FS/DS
  documents (ABAP source, XML payloads, WSDL, markdown FS/DS docs, AIF config). Covers
  sensitive-value classification, placeholder mapping, content + filename + folder renaming,
  semantic integrity checks, and residual / encoding / source-untouched auditing.
  Triggers: "desensitize", "anonymize", "mask sensitive", "sanitize knowledge base", "redact",
  "scrub knowledge base", "脱敏", "脱敏知识库", "掩码敏感信息", "清洗敏感信息", "SAP知识库脱敏",
  "share-safe copy", "make a shareable copy".
  Do NOT use for: runtime data anonymization in SAP (a different domain), or generic non-SAP
  secrets management.
license: MIT
allowed-tools: [Read, Write, Edit, Glob, Grep, Shell]
metadata:
  version: "1.0.0"
  type: workflow
  valid_until: "evergreen"
---

# SAP ABAP Knowledge Base Desensitization

A **gated workflow** for an AI agent to turn a SAP knowledge repository (ABAP source, AIF
configuration, WSDL/XML, FS/DS documents) into a **share-safe copy**: scan for anything that can
link back to the company, mask it to a generic placeholder, and audit that nothing internal
remains — all without touching the source.

## Hard rules (non-negotiable)

1. **Source is read-only.** Every transform happens in a separate target directory; the source
   tree must remain byte-identical (verify at the end).
2. **Output is UTF-8, no BOM.** Keep the original encoding conventions.
3. **Mask only what is company-identifying; preserve the knowledge body.** Object-name
   semantics, field mappings, ABAP logic, business rules, public/standard references, and test
   placeholders are knowledge — keep them. Only environment / connection / business-partner /
   internal-namespace / internal-module / system-ID / internal-link identifiers are masked.
4. **Segment-aware replacement.** Only replace a code when it sits in a real code segment
   (bounded by `_`, `.`, `/`, `Z`, or string ends) so base64 image noise and ordinary text are
   never corrupted.
5. **The manifest never echoes a sensitive value.** `_DESENSITIZE_README.md` describes rules in
   generic terms (e.g. "namespace prefix -> `Z`") without showing the original strings.
6. **Every step ends with a checkable completion criterion; the last step is a full audit.**

## Steps

### 1. Establish scope
- Identify the **source directory** (read-only) and the **target directory** (the desensitized copy).
- Confirm the source is not modified by any later step (snapshot a marker, e.g. a path that must
  still exist and still contain a known original value).
- **Done when:** both directories are fixed and the source marker is recorded.

### 2. Scan and classify sensitive values
Enumerate all text files (`.abap`, `.md`, `.wsdl`, `.xml`, `.txt`, `.json`, `.csv` — and any
other text the repo uses) and scan for every category in
[`references/01_sensitive_value_classes.md`](references/01_sensitive_value_classes.md).
For each category, record the distinct values and the file/folder distribution.

- **Anti-false-positive:** strip long base64 runs (`[A-Za-z0-9+/=]{80,}`) before scanning text,
  and treat these as noise (they are embedded images, not code).
- **Done when:** every category has a value + distribution list; the noise is separated out.

### 3. Build the mapping
For each distinct sensitive value, assign a generic placeholder following
[`references/02_mapping_strategy.md`](references/02_mapping_strategy.md). Use the **same
placeholder for every occurrence of the same original value** so the object graph stays
consistent (same value in different files must become the same placeholder).

- **Done when:** the mapping is one-to-one and covers every scanned value; the placeholder set
  is stable (e.g. `<RFC_DEST>`, `<KUNNR>`, `Z`, `P_GEN`, `MOD1..MODn`, `<BUS_SYS_ID>`,
  `<intranet-url>`).

### 4. Transform
#### 4a. Content replacement
- Read each text file as UTF-8 (no BOM), apply each mapping **case-insensitively** with a
  **segment-aware** regex (see Hard rule 4), write back as UTF-8 (no BOM).
- Skip binary files (`.docx`, `.xlsx`, images) and record them in `_SKIPPED_BINARY.txt`.
- **Done when:** every mapped value has **0** residual occurrences in the target text.

#### 4b. Filename / folder renaming
- Rename any file or folder whose **name** contains a mapped value (e.g. `MYNS_CL_*.abap` ->
  `ZCL_*.abap`, `P_MOD_*` -> `P_GEN_*`, `Dev_MYNS` -> `Dev_Z`) using the same mapping.
- **Done when:** no file/folder name still contains an original sensitive value.

### 5. Semantic integrity check
- Spot-check the core classes/structures: field mappings, status checks, AIF queue constants,
  cross-class references, `SenderBusinessSystemID` tags.
- Confirm CDS view references (`zs_b_*`) appear in the same casing everywhere and `FROM`
  references match definitions.
- Confirm no destructive artifacts were introduced (`ZZ`, `MODn_MODn` is acceptable but
  deliberate; no illegal double underscores).
- **Done when:** logic/mappings/references are intact and no corrupting artifact exists.

### 6. Audit (full)
Run every item in [`references/03_audit_checklist.md`](references/03_audit_checklist.md):
- Sensitive-value residuals = **0** (all categories, segment-aware).
- UTF-8 (no BOM) valid for every text file.
- Source tree **untouched** (marker path still exists with original value).
- Directory structure mirrors the source; manifest contains **no** echoed sensitive value.
- **Done when:** every check passes; any failure is fixed before proceeding.

### 7. Manifest
Write `_DESENSITIZE_README.md` (rules table + namespace/mapping note + statistics) and
`_SKIPPED_BINARY.txt` (binary skip list) into the target directory.

- **Done when:** the manifest records every rule and count, and contains **no** original
  sensitive value (Hard rule 5).

## Pitfalls (each caused a real issue once)

- **base64 image noise** looks like codes/URLs/IPs — strip `[A-Za-z0-9+/=]{80,}` before scanning.
- **ABAP line numbers** (1000–1500) look like ports — they are `LINE n` / label positions.
- **L4 process / chapter numbers** (`10.3.1.5`, `13.9.1.253`, `4.3.2.2`) look like IPs — they
  are document section IDs, not addresses.
- **CDS views are referenced lowercase** (`zs_b_mast`) though defined uppercase — always use
  case-insensitive matching when checking consistency.
- **XML namespace-prefixed tags** (`<n0:SenderBusinessSystemID>`) — the closing tag also has the
  prefix; a regex must allow `(?:[^:>]*:)?` around the element name.
- **The manifest itself echoes values** if you describe the rule using the original string —
  describe it generically instead.
- **`MODn_MODn` double-code adjacency** (`CODEB_CODEA` -> `MOD2_MOD1`) — structurally faithful but
  visually redundant; keep it (preserves structure) or fold it deliberately.

## References

- [`references/01_sensitive_value_classes.md`](references/01_sensitive_value_classes.md) —
  the classification catalog.
- [`references/02_mapping_strategy.md`](references/02_mapping_strategy.md) — placeholder rules
  and the worked example mapping.
- [`references/03_audit_checklist.md`](references/03_audit_checklist.md) — the audit gate.
- [`scripts/desensitize.ps1`](scripts/desensitize.ps1) — a deterministic Windows PowerShell
  implementation of steps 2–4 (scan + map + transform) driven by a JSON mapping.
- [`scripts/audit.ps1`](scripts/audit.ps1) — a deterministic auditor for step 6.
- [`assets/mapping.example.json`](assets/mapping.example.json) — a worked example mapping
  (content + filename + folder rules) you can copy and edit per repository.
