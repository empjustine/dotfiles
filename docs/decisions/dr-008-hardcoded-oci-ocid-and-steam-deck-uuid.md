---
id: dr-008
type: decision-log
status: active
title: "DR-008 — Hardcoded OCI user OCID and Steam Deck volume UUID in tracked files"
parent: index
decided: "2025-12-18"
---

# DR-008 — Hardcoded OCI user OCID and Steam Deck volume UUID in tracked files

**Status:** Accepted (risk accepted) · **Decided:** 2025-12-18.

- **Context:** `60_containers.sh` points at a specific OCI config file; `80_path.sh`
  appends a specific Steam Deck mount path.
- **Decision (mistake, risk accepted):** Both paths are hardcoded with personal identifiers:
  - `ocid1.user.oc1..aaaaaaaaf3sb2fio74htiy5qs367vrcwl5fpxkwlw46r6xuurffdxfhoygba`
  - `/run/media/deck/a95e1c63-2126-4d6c-b682-7dfbc2d1b631/…/bin`
- **Risk acceptance (2026-07):** The owner judges the OCID disclosure acceptable — an
  OCID alone cannot recover tenant data without Oracle "Insider" access or a
  government-grade judicial mandate, and both scenarios already imply broader PII
  exposure regardless of this file. The Steam Deck UUID is likewise a non-secret device
  identifier. Residual risk is accepted for a stable, explicit config path.
- **Consequences:** Not a *secret* (OCIDs/UUIDs are identifiers, not
  credentials), but it is **PII** that uniquely fingerprints the owner's Oracle
  tenancy and a specific physical device, and it is brittle (breaks on any other
  machine). It remains brittle, so generalizing is still *technically* nicer, but it is
  **no longer flagged as a must-fix**. If portability ever matters, derive instead of hardcode:
  `default_oci="$(ls -1 "$HOME"/.oci/config.d/ocid1.user.*.config 2>/dev/null | head -n1)"`,
  and glob the Deck path: `"/run/media/deck"/*/var/home/deck/projects/bin`.

## Amendments

- **2026-09.** The OCI config block (OCID hardcode) is currently
  **commented out** in `60_containers.sh`; only the Steam Deck path in
  `80_path.sh` remains active.

- **2026-11-28.** The block is gone. `60_containers.sh` was
  reduced to `60_kubeconfig.sh` (no identifiers), so the Steam Deck UUID in
  `80_path.sh` is the only one of the two left in tracked files.

