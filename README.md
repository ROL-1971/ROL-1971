- 👋 Hi, I’m @ROL-1971
- 👀 I’m interested in ...
- 🌱 I’m currently learning ...
- 💞️ I’m looking to collaborate on ...
- 📫 How to reach me ...

<!---
ROL-1971/ROL-1971 is a ✨ special ✨ repository because its `README.md` (this file) appears on your GitHub profile.
You can click the Preview link to take a look at your changes.
--->

## ZCL_MM_MATDOC_LOG – SLG1 log for I_MaterialDocumentTP

Writes REPORTED / FAILED of `MODIFY ENTITIES` and `COMMIT ENTITIES` on
`I_MaterialDocumentTP` to the application log.

Setup: create log object `ZMM_MATDOC` with subobject `GOODS_MVT` in SLG0
(or an Application Log Object in ADT for ABAP Cloud).

See `src/zmm_matdoc_log_usage.prog.abap` for how to call it.

## ZMM_CREATE_KARDEX_DIR – create an AL11 directory in background

Creates `/nfs/a248_sap/SI4/Kardex/Historique` (parameters `P_BASE` / `P_DIR`)
without SM69: `mkdir -p` is started via `OPEN DATASET ... FILTER`, then the
directory is verified by writing/deleting a test file.
Needs S_DATASET (activities 34, A7, 06). Run in dialog → schedules itself as a
background job; result in the SM37 job log.

## ZSD_PRINT_OUTBOUND_DELIVERY – VL71 output of deliveries in background

Schedules `RSNAST00` (application `V2`) as an immediate background job to
print the output (default `LD00`, medium print) of the outbound deliveries
in `S_VBELN`, optionally on printer `P_DEST`. Result in SM37 / SP01.
Check the RSNAST00 selection names in SE38 for your release.
