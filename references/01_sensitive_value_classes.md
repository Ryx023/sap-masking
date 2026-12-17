# Sensitive Value Classification Catalog

Everything that can link a SAP knowledge base back to the company. Categories are ordered by
how often they hide in real repos. The last column is the worked example from the source repo
that this skill was distilled from.

## A. Environment / connection / business-partner (identity of the landscape)

| Category | What it looks like | Example |
|---|---|---|
| SM59 / RFC destination name | logical destination for an outbound call | `MY_RFC_DEST` |
| Endpoint environment host prefix | host prefix of a MuleSoft / HTTP endpoint | `my-ecms-env-host` |
| Test endpoint host:port | `host:port` in WSDL soap:address | `myhost:8080` |
| Business partner customer number | customer key in pricing / partner config | `C0001` |
| Sales organization | sales org in pricing / partner config | `V0001` |

These are **masked to named placeholders** (`<RFC_DEST>`, `<ecms-env-host>`, `<HOST>:<PORT>`,
`<KUNNR>`, `<VKORG>`) so the topology is hidden but the *role* stays readable.

## B. Internal development namespace prefix

| Category | What it looks like | Example |
|---|---|---|
| Internal namespace prefix | `/xxx/` prefix on ABAP objects (classes, structures, FM, CDS views) | `/MYNS/CL_P_MOD_ECMS_PRODBOM_BIZ` |

The prefix itself is company-identifying (<Company> Global). Masked to a generic `Z` prefix:
`/MYNS/CL_...` -> `ZCL_...`, `/MYNS/P_...` -> `ZP_...`, `/MYNS/S_...` -> `ZS_...`. The object-name
body (semantics) is preserved.

## C. Internal module / project codes inside object names

| Category | What it looks like | Example |
|---|---|---|
| Module segment | `P_xxx` segment inside an object name | `P_MOD` (in `ZCL_P_MOD_ECMS_PRODBOM_BIZ`) |
| Project / variant code | short uppercase code inside a name | `CODEA` (`ZCODEA_PBOM`), `CODEB`, `CODEC`, `CODED`, `CODEE`, `CODEF` |
| Namespace segment in a URL | internal segment inside a custom namespace URL | `CODEH` (`http://www.example.com/CODEH/bom`) |

Masked to generic placeholders that keep the object graph distinguishable: module segment ->
`P_GEN`; each distinct code -> an independent `MODn` (`CODEA`->`MOD1`, `CODEB`->`MOD2`, ...,
`CODEH`->`MOD7`).

## D. Company-identifying references / identifiers

| Category | What it looks like | Example |
|---|---|---|
| Internal knowledge-base link | URL containing the company domain | `<intranet-url>` |
| SAP logical system ID | `SenderBusinessSystemID` value | `SYSACLNT100`, `SYSBCLNT100` |

Masked to `<intranet-url>` and `<BUS_SYS_ID>` respectively. Standard / public references
(`schemas.xmlsoap.org`, `www.w3.org`, `sap.com/xi/...`, `help.sap.com`, SAP API docs) are
**not** sensitive and are preserved.

## E. Deliberately preserved (knowledge body — do NOT mask)

- **Object-name semantics**: class / FM / structure / CDS-view names after the namespace prefix
  (e.g. `ZCL_..._PRODBOM_BIZ`, `ZP_..._BOM_OUT_S`, `ZS_B_MAST`).
- **Field mappings & ABAP logic**: `cop_exg_no <- matnr`, `header_qty <- bmeng`, ECN status
  checks, `transfer_to_aif(...)` calls.
- **AIF configuration**: queue namespace / name (`ZDECMS`, `BOM`), logical port
  (`ZECMSBOMOUT`).
- **Public / standard references**: XML schema URLs, SAP API documentation links.
- **Business constants** the owner confirms are non-secret: plant, site (e.g. `P0001`, `SITE1`).
- **Test placeholders**: `MAT-1`, `ECN-1`, `COMP-1`, `LOGIC-1`.
- **Process / chapter numbers**: `10.3.1.5`, `13.9.1.253`, `4.3.2.2` (L4 flow IDs, not IPs).
- **Company brand name in prose** (e.g. "alignment with <Company> S/4HANA architecture") — public
  brand, descriptive only, not an identifier.
