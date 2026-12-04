*&---------------------------------------------------------------------*
*& Report ZSD_PRINT_OUTBOUND_DELIVERY
*&---------------------------------------------------------------------*
*& Prints the output (e.g. delivery note LD00) of outbound deliveries
*& in a background job - the same processing as transaction VL71.
*&
*& VL71 is a dialog front end for the output-processing report RSNAST00
*& (application V2 = shipping). This program schedules RSNAST00 as a
*& background job (immediate start) with the selection built from the
*& delivery numbers, output type and transmission medium entered here.
*& The result is in the SM37 job log, the print request in SP01.
*&
*& Prerequisites:
*&   - Output records (NAST) already exist for the deliveries
*&     (VL03N -> Extras -> Delivery output)
*&   - Authorizations: S_BTCH_JOB (schedule job), S_SPO_DEV (printer)
*&
*& Note: the selection parameter names of RSNAST00 differ slightly
*& between releases - check them in SE38 (Goto -> Variants / F1) if
*& the job does not pick up the deliveries.
*&---------------------------------------------------------------------*
REPORT zsd_print_outbound_delivery.

TABLES likp.

SELECT-OPTIONS s_vbeln FOR likp-vbeln OBLIGATORY.

PARAMETERS:
  p_kschl TYPE nast-kschl OBLIGATORY DEFAULT 'LD00',
  p_nacha TYPE nast-nacha OBLIGATORY DEFAULT '1',   " 1 = print
  p_dest  TYPE pri_params-pdest,                    " empty = printer from output record
  p_imm   AS CHECKBOX DEFAULT abap_true,            " print immediately
  p_rep   AS CHECKBOX DEFAULT abap_false.           " also reprocess already processed output


START-OF-SELECTION.
  PERFORM schedule_job.


*&---------------------------------------------------------------------*
*& Submit RSNAST00 as background job
*&---------------------------------------------------------------------*
FORM schedule_job.
  DATA lv_jobname  TYPE tbtcjob-jobname VALUE 'ZSD_PRINT_OUTBOUND_DELIVERY'.
  DATA lv_jobcount TYPE tbtcjob-jobcount.
  DATA lt_objky    TYPE RANGE OF nast-objky.
  DATA ls_objky    LIKE LINE OF lt_objky.
  DATA lt_kschl    TYPE RANGE OF nast-kschl.
  DATA lt_nacha    TYPE RANGE OF nast-nacha.
  DATA lt_kappl    TYPE RANGE OF nast-kappl.
  DATA lt_vstat    TYPE RANGE OF nast-vstat.
  DATA ls_params   TYPE pri_params.
  DATA lv_valid    TYPE c LENGTH 1.

  " all deliveries must exist
  SELECT vbeln FROM likp INTO TABLE @DATA(lt_found) WHERE vbeln IN @s_vbeln.
  IF lt_found IS INITIAL.
    MESSAGE 'No outbound delivery found for the selection' TYPE 'E'.
  ENDIF.

  " NAST-OBJKY holds the delivery number (10 digits)
  LOOP AT s_vbeln INTO DATA(ls_vbeln).
    ls_objky-sign   = ls_vbeln-sign.
    ls_objky-option = ls_vbeln-option.
    ls_objky-low    = ls_vbeln-low.
    ls_objky-high   = ls_vbeln-high.
    APPEND ls_objky TO lt_objky.
  ENDLOOP.

  lt_kappl = VALUE #( ( sign = 'I' option = 'EQ' low = 'V2' ) ).
  lt_kschl = VALUE #( ( sign = 'I' option = 'EQ' low = p_kschl ) ).
  lt_nacha = VALUE #( ( sign = 'I' option = 'EQ' low = p_nacha ) ).
  " processing status: 0 = not processed, 2 = error (+ 1 = processed if repeat)
  lt_vstat = VALUE #( ( sign = 'I' option = 'EQ' low = '0' )
                      ( sign = 'I' option = 'EQ' low = '2' ) ).
  IF p_rep = abap_true.
    APPEND VALUE #( sign = 'I' option = 'EQ' low = '1' ) TO lt_vstat.
  ENDIF.

  " print parameters for the spool request (printer override optional)
  CALL FUNCTION 'GET_PRINT_PARAMETERS'
    EXPORTING
      destination            = p_dest
      immediately            = p_imm
      no_dialog              = abap_true
      mode                   = 'BATCH'
    IMPORTING
      out_parameters         = ls_params
      valid                  = lv_valid
    EXCEPTIONS
      OTHERS                 = 1.
  IF sy-subrc <> 0 OR lv_valid = space.
    MESSAGE 'Print parameters invalid - check the printer (SPAD)' TYPE 'E'.
  ENDIF.

  CALL FUNCTION 'JOB_OPEN'
    EXPORTING
      jobname  = lv_jobname
    IMPORTING
      jobcount = lv_jobcount
    EXCEPTIONS
      OTHERS   = 1.
  IF sy-subrc <> 0.
    MESSAGE 'Background job could not be created (JOB_OPEN)' TYPE 'E'.
  ENDIF.

  SUBMIT rsnast00
    WITH s_kappl IN lt_kappl
    WITH s_objky IN lt_objky
    WITH s_kschl IN lt_kschl
    WITH s_nacha IN lt_nacha
    WITH s_vstat IN lt_vstat
    TO SAP-SPOOL
      SPOOL PARAMETERS ls_params
      WITHOUT SPOOL DYNPRO
    VIA JOB lv_jobname NUMBER lv_jobcount
    AND RETURN.
  IF sy-subrc <> 0.
    MESSAGE 'RSNAST00 could not be submitted' TYPE 'E'.
  ENDIF.

  CALL FUNCTION 'JOB_CLOSE'
    EXPORTING
      jobname   = lv_jobname
      jobcount  = lv_jobcount
      strtimmed = abap_true
    EXCEPTIONS
      OTHERS    = 1.
  IF sy-subrc <> 0.
    MESSAGE 'Background job could not be released (JOB_CLOSE)' TYPE 'E'.
  ENDIF.

  MESSAGE |Job { lv_jobname } / { lv_jobcount } started - see SM37 job log, SP01 spool| TYPE 'S'.
ENDFORM.
