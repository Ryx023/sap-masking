# Mapping Strategy

## Principles

1. **One original value -> one placeholder, globally.** Every occurrence of the same value (in
   any file, content or filename) becomes the same placeholder, so the object graph stays
   consistent.
2. **The placeholder encodes the *role*, not the secret.** Use readable placeholders
   (`<RFC_DEST>`, `<BUS_SYS_ID>`) rather than opaque hashes, so a reader still understands what
   kind of thing was hidden.
3. **Mask the smallest unit that is identifying.** For a namespace prefix, mask only the prefix
   (`/MYNS/` -> `Z`); for a module code, mask only that segment (`P_MOD` -> `P_GEN`); never mask
   the whole object name.
4. **Segment-aware.** A code is only replaced when it sits in a real segment: preceded by `_`,
   `/`, `Z`, or start, and followed by `_`, `.`, `/`, `*`, or end. This protects base64 noise
   and plain prose.
5. **Distinct codes -> distinct placeholders** (`MOD1..MODn`), so two different internal codes
   never collapse into one name.
6. **The manifest describes the rule generically** — it may say "namespace prefix -> `Z`" but
   must not echo the original string.

## Worked example mapping (source repo this skill was distilled from)

| Original (internal) | Masked as | Notes |
|---|---|---|
| SM59 / RFC destination | `<RFC_DEST>` | hides real SM59 target |
| endpoint env host prefix | `<ecms-env-host>` | resource path `/v1/...` preserved |
| test endpoint host:port | `<HOST>:<PORT>` | hides test host + port |
| customer number | `<KUNNR>` | business partner |
| sales org | `<VKORG>` | business partner |
| `/MYNS/` namespace prefix | `Z` | `ZCL_...`, `ZP_...`, `ZS_...` |
| `P_MOD` module segment | `P_GEN` | `ZCL_P_MOD_...` -> `ZCL_P_GEN_...` |
| `CODEA` project code | `MOD1` | `ZCODEA_PBOM` -> `ZMOD1_PBOM` |
| `CODEB` variant code | `MOD2` | |
| `CODEC` variant code | `MOD3` | |
| `CODED` module code | `MOD4` | |
| `CODEE` module code | `MOD5` | |
| `CODEF` module code | `MOD6` | |
| `CODEH` namespace segment (URL) | `MOD7` | only `/CODEH/bom`, `/CODEH/*` |
| company knowledge-base URL | `<intranet-url>` | entire internal URL |
| `SenderBusinessSystemID` value | `<BUS_SYS_ID>` | `XXCLNTxxx` -> `<BUS_SYS_ID>` |

### Filename / folder mapping follows the same table

- `MYNS_CL_P_MOD_ECMS_PRODBOM_BIZ.abap` -> `ZCL_P_GEN_ECMS_PRODBOM_BIZ.abap`
- `MYNS_P_MOD_SEND_TO_MULE.abap` -> `ZP_GEN_SEND_TO_MULE.abap`
- `Dev_MYNS/` -> `Dev_Z/`

## Placeholder naming convention

- **Angle-bracket role placeholders** for identity/topology: `<RFC_DEST>`, `<ecms-env-host>`,
  `<HOST>:<PORT>`, `<KUNNR>`, `<VKORG>`, `<BUS_SYS_ID>`, `<intranet-url>`.
- **Structural tokens** for names: `Z` (namespace), `P_GEN` (module segment), `MOD1..MODn`
  (distinct codes). These keep object names valid ABAP identifiers.
- Never introduce a placeholder that could collide with an existing name; scan the target for
  collisions before applying.
