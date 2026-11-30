*&---------------------------------------------------------------------*
*& Example: call Z_AL11_READ_FILE. Runs in dialog or as background job
*& (SM36 / SM37). In dialog it schedules itself as an immediate job.
*&---------------------------------------------------------------------*
REPORT zal11_read_file_usage.

PARAMETERS p_file TYPE string LOWER CASE OBLIGATORY
  DEFAULT '/nfs/a248_sap/SI4/Kardex/Historique/test.csv'.

START-OF-SELECTION.
  IF sy-batch = abap_false.
    DATA lv_jobname  TYPE tbtcjob-jobname VALUE 'ZAL11_READ_FILE'.
    DATA lv_jobcount TYPE tbtcjob-jobcount.
    CALL FUNCTION 'JOB_OPEN'
      EXPORTING  jobname  = lv_jobname
      IMPORTING  jobcount = lv_jobcount
      EXCEPTIONS OTHERS   = 1.
    IF sy-subrc = 0.
      SUBMIT zal11_read_file_usage WITH p_file = p_file
             VIA JOB lv_jobname NUMBER lv_jobcount AND RETURN.
      CALL FUNCTION 'JOB_CLOSE'
        EXPORTING  jobname = lv_jobname jobcount = lv_jobcount strtimmed = abap_true
        EXCEPTIONS OTHERS  = 1.
      MESSAGE |Job { lv_jobname } started - see SM37| TYPE 'S'.
    ENDIF.
    RETURN.
  ENDIF.

  DATA lt_lines TYPE string_table.
  DATA lv_msg   TYPE string.
  DATA lv_count TYPE i.

  CALL FUNCTION 'Z_AL11_READ_FILE'
    EXPORTING
      iv_filename    = p_file
      iv_skip_lines  = 1                 " skip header
    IMPORTING
      et_lines       = lt_lines
      ev_line_count  = lv_count
      ev_message     = lv_msg
    EXCEPTIONS
      no_filename        = 1
      logical_file_error = 2
      no_authority       = 3
      open_error         = 4
      read_error         = 5
      OTHERS             = 6.

  IF sy-subrc <> 0.
    " job log (SM37): message text + abort the job
    MESSAGE |Z_AL11_READ_FILE failed ({ sy-subrc }): { lv_msg }| TYPE 'E'.
  ENDIF.

  MESSAGE |{ lv_msg }| TYPE 'S'.
  LOOP AT lt_lines INTO DATA(lv_line).
    " ... process line ...
  ENDLOOP.


*&---------------------------------------------------------------------*
*& Example: list a directory, then read every file (run in background)
*&---------------------------------------------------------------------*
* DATA lt_files TYPE STANDARD TABLE OF eps2fili WITH EMPTY KEY.
* DATA lv_dir   TYPE string VALUE '/nfs/a248_sap/SI4/Kardex/Historique'.
*
* CALL FUNCTION 'Z_AL11_LIST_FILES'
*   EXPORTING  iv_directory = lv_dir
*              iv_mask      = '*.csv'
*   IMPORTING  ev_message   = lv_msg
*   TABLES     et_files     = lt_files
*   EXCEPTIONS no_directory = 1 no_authority = 2 list_error = 3 OTHERS = 4.
* IF sy-subrc <> 0.
*   MESSAGE |{ lv_msg }| TYPE 'E'.
* ENDIF.
*
* LOOP AT lt_files INTO DATA(ls_file).
*   CALL FUNCTION 'Z_AL11_READ_FILE'
*     EXPORTING  iv_filename = |{ lv_dir }/{ ls_file-name }|
*     IMPORTING  et_lines    = lt_lines
*     EXCEPTIONS OTHERS      = 1.
* ENDLOOP.
